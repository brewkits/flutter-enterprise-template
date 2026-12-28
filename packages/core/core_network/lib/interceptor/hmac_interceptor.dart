import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_domain/services/i_performance_service.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/interceptor/api_host.dart';
import 'package:core_network/interceptor/replayable_body.dart';
import 'package:core_network_api/request_signing.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/log_util.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_udid/flutter_udid.dart';
import 'package:get_it/get_it.dart';
import 'package:meta/meta.dart';
import 'package:uuid/uuid.dart';

/// Signs API requests.
///
/// Two schemes, chosen per request (doc/architecture/hmac_session_keys.md):
/// - **v2, session key:** when the backend issued a [SessionSigningKey] for
///   the current session. The key is not in the app binary and dies with
///   the session; the signature also covers the method and a nonce.
/// - **v1, app key:** `xApiKey + deviceId`, both client-held. Used before
///   login, when the backend issues no session key, when the key expired, and
///   for requests that set [useAppKeyExtra] (the token refresh, which must
///   work while the session key is being replaced).
///
/// Once the backend issues session keys to every client and refuses v1, set
/// [appKeySigning] to false (`AppExtensions(appKeySigning: false)`): the
/// requests that would have used v1 then go unsigned, so the key compiled
/// into the app is no longer used for anything. Login and refresh are then
/// protected by TLS (and pinning) and their own credentials.
class HmacInterceptor extends Interceptor {
  HmacInterceptor({
    IPerformanceService? performanceService,
    TokenCache? tokenCache,
    Future<SessionSigningKey?> Function()? signingKeyLoader,
    DateTime Function()? clock,
    Dio Function()? dioFactory,
  }) : _perf = performanceService,
       _tokenCache = tokenCache,
       _signingKeyLoader = signingKeyLoader,
       _clock = clock ?? DateTime.now,
       _dioFactory = dioFactory;

  final IPerformanceService? _perf;
  final TokenCache? _tokenCache;
  final Future<SessionSigningKey?> Function()? _signingKeyLoader;
  final DateTime Function() _clock;

  /// The client this interceptor is part of, to send a request again after a
  /// clock correction. Without it such a request fails, as any other.
  final Dio Function()? _dioFactory;

  /// The correction a request was signed with, in milliseconds.
  static const _signedOffsetExtra = 'hmac_offset_ms';
  static const _clockCorrectedExtra = 'hmac_clock_corrected';

  /// How far the device's clock must be off for a refused request to be
  /// signed and sent again.
  static const _clockTolerance = Duration(seconds: 30);

  /// `RequestOptions.extra` flag: sign this request with the app key (v1)
  /// even when a session key exists.
  static const String useAppKeyExtra = kSignWithAppKeyExtra;

  /// Whether requests without a usable session key are signed with the app
  /// key (v1). True by default; false once the backend has retired v1.
  /// Static because the app and the background isolate set it before DI
  /// (`AppExtensions.applyStaticSettings`).
  static bool appKeySigning = true;

  /// Prefix of the v2 string-to-sign; changes with the scheme.
  static const String v2Prefix = 'FB-HMAC-SHA256-V2';

  Completer<String>? _deviceIdCompleter;
  String? _cachedHashedId;

  /// Device identity — computed once and cached for this interceptor
  /// instance's lifetime. Deliberately an instance field (not static): DI
  /// recreates HmacInterceptor on Phoenix.rebirth() (see setupDI()/di.reset()
  /// in app_bootstrap.dart), and a static cache would survive that
  /// recreation, leaking a stale device ID hash into the new session.
  Future<String> get _deviceId async {
    if (_cachedHashedId != null) return _cachedHashedId!;
    if (_deviceIdCompleter != null) return _deviceIdCompleter!.future;

    final completer = _deviceIdCompleter = Completer<String>();
    // Whatever happens below, the completer completes: requests that joined
    // it used to wait forever when a lookup threw an Error (not an
    // Exception), e.g. LocalStorage not registered in DI yet.
    final String finalId;
    try {
      finalId = await _resolveDeviceId();
    } on Object catch (e) {
      Log.e('HmacInterceptor: device id lookup failed', error: e);
      _deviceIdCompleter = null;
      completer
        ..completeError(e)
        ..future.ignore();
      rethrow;
    }

    _cachedHashedId = sha256.convert(utf8.encode(finalId)).toString();

    // Reset the completer BEFORE completing it so any concurrent caller that
    // arrives after complete() fires won't get stuck on a stale completer.
    _deviceIdCompleter = null;
    completer.complete(_cachedHashedId);

    return _cachedHashedId!;
  }

  /// The hardware UDID, else an id persisted on first use, else (storage
  /// unusable) one random to this app run.
  Future<String> _resolveDeviceId() async {
    try {
      // 1. Try fetching hardware UDID with a strict timeout to prevent app hang.
      return await FlutterUdid.udid.timeout(
        const Duration(seconds: 2),
        onTimeout: () => throw TimeoutException('UDID acquisition timed out'),
      );
    } on Object {
      Log.w(
        'HmacInterceptor: Hardware ID failed or timed out. Falling back to storage...',
      );
    }
    try {
      final storage = GetIt.instance.get<LocalStorage>();
      // 2. Try fetching previously persisted fallback ID
      final stored = await storage.read<String>(StorageKey.uniqueDeviceKey);
      if (stored != null) return stored;
      // 3. Generate a truly unique random ID
      final generated = 'persistent_fallback_${const Uuid().v4()}';
      await storage.write(StorageKey.uniqueDeviceKey, generated);
      return generated;
    } on Object {
      // 4. Extreme case: Storage is corrupted/full. Use a session-based random ID.
      return 'session_random_${DateTime.now().microsecondsSinceEpoch}';
    }
  }

  /// Server time offset shared across ALL HmacInterceptor instances.
  ///
  /// _defaultDio and _uploadDio each create a separate HmacInterceptor, but
  /// clock-skew correction should be consistent. Using a static field ensures
  /// that a response from any Dio instance updates the offset for all.
  static Duration _serverOffset = Duration.zero;

  /// Clears the shared clock-skew correction. Static state would otherwise leak
  /// between tests (and between Phoenix rebirths in a long-lived isolate).
  @visibleForTesting
  static void resetServerOffset() => _serverOffset = Duration.zero;

  /// Current server-time correction (exposed for tests).
  @visibleForTesting
  static Duration get serverOffset => _serverOffset;

  /// The time by the server's clock, as far as its answers have told it.
  static DateTime serverNow() => DateTime.now().add(_serverOffset);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Signing headers (including the device ID) belong to the API only.
    if (!isApiHostRequest(options)) {
      handler.next(options);
      return;
    }
    final trace = _perf?.startTrace('hmac_sign');
    try {
      final deviceId = await _deviceId;
      final now = _clock().add(_serverOffset);
      final timestamp = now.millisecondsSinceEpoch.toString();
      final body = _buildSignatureBody(options.data);
      final sessionKey = await _sessionKeyFor(options, now);

      final String signature;
      if (sessionKey != null) {
        final nonce = const Uuid().v4();
        final message = buildV2Message(
          method: options.method,
          path: options.uri.path,
          timestamp: timestamp,
          nonce: nonce,
          query: canonicalUriQuery(options.uri),
          body: body,
        );
        signature = Hmac(sha256, sessionKey.secret)
            .convert(utf8.encode(message))
            .toString();
        options.headers['X-Signature-Version'] = '2';
        options.headers['X-Key-Id'] = sessionKey.id;
        options.headers['X-Nonce'] = nonce;
        trace?.putAttribute('scheme', 'v2');
      } else if (!appKeySigning) {
        // v1 retired: send no signature rather than one made with a key
        // anyone can pull from the app.
        options.headers
          ..remove('X-Signature-Version')
          ..remove('X-Key-Id')
          ..remove('X-Nonce')
          ..remove('X-Signature')
          ..remove('X-Timestamp')
          ..['X-Device-ID'] = deviceId;
        options.extra.remove(_signedOffsetExtra);
        trace?.putAttribute('scheme', 'none');
        await trace?.stop();
        handler.next(options);
        return;
      } else {
        final secret = '${environment.xApiKey}$deviceId';
        final query = _buildSignatureQuery(options.queryParameters);
        final message = '${options.path}$timestamp$query$body';
        signature = Hmac(sha256, utf8.encode(secret))
            .convert(utf8.encode(message))
            .toString();
        // A retried request may carry v2 headers from an earlier attempt.
        options.headers
          ..remove('X-Signature-Version')
          ..remove('X-Key-Id')
          ..remove('X-Nonce');
        trace?.putAttribute('scheme', 'v1');
      }

      options.extra[_signedOffsetExtra] = _serverOffset.inMilliseconds;
      options.headers['X-Timestamp'] = timestamp;
      options.headers['X-Signature'] = signature;
      options.headers['X-Device-ID'] = deviceId;

      if (options.data is FormData) {
        final checksum = _buildFileChecksum(options.data as FormData);
        if (checksum != null) {
          options.headers['X-File-Checksum'] = checksum;
        }
      }

      trace?.putAttribute('path', options.path);
      await trace?.stop();
      handler.next(options);
    } on Object catch (e, s) {
      // Errors too: jsonEncode throws one for a value that is not JSON.
      await trace?.stop();
      Log.e('HmacInterceptor: Request signing failed', error: e, stackTrace: s);
      // `true`: the following error interceptors still run, so
      // DedupInterceptor (before this one) learns the request ended.
      handler.reject(
        DioException(
          requestOptions: options,
          error: 'Request signing failed: $e',
        ),
        true,
      );
    }
  }

  /// The session key to sign [options] with, or null for the app key.
  Future<SessionSigningKey?> _sessionKeyFor(
    RequestOptions options,
    DateTime now,
  ) async {
    if (options.extra[useAppKeyExtra] == true) return null;
    final cache = _tokenCache;
    final loader = _signingKeyLoader;
    if (cache == null || loader == null) return null;
    final SessionSigningKey? key;
    try {
      key = await cache.loadSigningKeyOnce(loader);
    } on Object catch (e) {
      // Secure storage unreadable (e.g. a locked keychain): sign with the app
      // key; a backend that requires v2 answers 401 and the app retries.
      Log.w('HmacInterceptor: signing key unavailable, using app key: $e');
      return null;
    }
    if (key == null) return null;
    if (key.isExpiredAt(now.toUtc())) {
      // The next refresh issues a new key; until then use the app key.
      return null;
    }
    return key;
  }

  /// The v2 string-to-sign. Each part on its own line, so no part can be
  /// shifted into another:
  ///
  /// ```text
  /// FB-HMAC-SHA256-V2
  /// <METHOD>
  /// <path>        (URI path as sent, no query)
  /// <timestamp>   (epoch ms, server-time corrected)
  /// <nonce>       (X-Nonce)
  /// <query>       (canonicalUriQuery)
  /// <body>        (same canonical body as v1)
  /// ```
  @visibleForTesting
  static String buildV2Message({
    required String method,
    required String path,
    required String timestamp,
    required String nonce,
    required String query,
    required String body,
  }) =>
      [
        v2Prefix,
        method.toUpperCase(),
        path,
        timestamp,
        nonce,
        query,
        body,
      ].join('\n');

  /// The query exactly as the server receives it, in canonical form: a JSON
  /// object with sorted names; a name with one value maps to that string,
  /// a repeated name to the sorted list of its strings. Empty when the URL
  /// has no query. Built from the URL, not from `queryParameters`, so a
  /// query written into the path is signed too and every value is a string.
  @visibleForTesting
  static String canonicalUriQuery(Uri uri) {
    final all = uri.queryParametersAll;
    if (all.isEmpty) return '';
    final names = all.keys.toList()..sort();
    return jsonEncode(<String, Object>{
      for (final name in names)
        name: all[name]!.length == 1
            ? all[name]!.single
            : (List<String>.of(all[name]!)..sort()),
    });
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _syncOffset(response.headers, response.requestOptions.uri);
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response != null) {
      _syncOffset(err.response!.headers, err.requestOptions.uri);
    }
    final dio = _dioFactory?.call();
    if (dio == null || !_refusedForItsClock(err)) {
      handler.next(err);
      return;
    }
    // The correction lives in memory, so after a start the first request
    // goes out with the device's own time. When that request was the token
    // refresh, its 401 read as "the session has ended" and signed the user
    // out, on any phone whose clock was wrong.
    Log.w('HmacInterceptor: the clock was off; sending ${err.requestOptions.path} again');
    final options = err.requestOptions..extra[_clockCorrectedExtra] = true;
    try {
      makeBodyReplayable(options);
      handler.resolve(await dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      // It has been through the whole chain.
      handler.reject(e);
    } on Object catch (e, stack) {
      handler.reject(
        DioException(requestOptions: options, error: e, stackTrace: stack),
      );
    }
  }

  /// True when the server refused a request (so it did not act on it) that
  /// was signed with a time far from the server's. The request then sent is
  /// signed with the right one. Once per request: servers that disagree about
  /// the time must not make it go round for ever.
  bool _refusedForItsClock(DioException err) {
    final status = err.response?.statusCode;
    if (status != HttpStatus.badRequest &&
        status != HttpStatus.unauthorized &&
        status != HttpStatus.forbidden) {
      return false;
    }
    if (err.requestOptions.extra[_clockCorrectedExtra] == true) return false;
    final signedWith = err.requestOptions.extra[_signedOffsetExtra];
    if (signedWith is! int || !isApiHostRequest(err.requestOptions)) return false;
    final off = _serverOffset.inMilliseconds - signedWith;
    return off.abs() > _clockTolerance.inMilliseconds;
  }

  void _syncOffset(Headers headers, Uri requestUri) {
    // Only trust Date headers from our primary API host. CDN edge nodes or
    // third-party APIs might have different clock drift or aggressive cache.
    if (requestUri.host != Uri.parse(environment.apiUrl).host) return;

    final dateHeader = headers.value(HttpHeaders.dateHeader);
    if (dateHeader == null) return;
    try {
      final serverTime = HttpDate.parse(dateHeader);
      _serverOffset = serverTime.difference(DateTime.now());
    } on Exception catch (_) {}
  }

  /// Builds a SHA-256 checksum over file metadata (name + size + MIME) for
  /// each file in the FormData. Returns null when there are no file parts.
  ///
  /// This is intentionally over metadata only — hashing raw bytes on the UI
  /// thread for multi-megabyte uploads would cause visible jank. The backend
  /// should treat this header as a tamper-evidence hint, not a full content hash.
  String? _buildFileChecksum(FormData formData) {
    if (formData.files.isEmpty) return null;
    final parts = formData.files.map((e) {
      final mf = e.value;
      return '${e.key}:${mf.filename ?? ""}:${mf.length}:${mf.contentType?.mimeType ?? "application/octet-stream"}';
    }).toList()..sort();
    final digest = sha256.convert(utf8.encode(parts.join('|')));
    return 'sha256:$digest';
  }

  /// Encodes sorted query parameters into a canonical string for HMAC signing.
  ///
  /// Including query params prevents an attacker from modifying URL parameters
  /// (e.g. `?amount=100` → `?amount=10000`) while the signature remains valid.
  /// Keys are sorted to ensure deterministic ordering regardless of how the
  /// caller builds the request.
  ///
  /// Returns an empty string when there are no query parameters.
  String _buildSignatureQuery(Map<String, dynamic> queryParameters) {
    if (queryParameters.isEmpty) return '';
    final sortedKeys = queryParameters.keys.toList()..sort();
    return jsonEncode(<String, dynamic>{
      for (final key in sortedKeys) key: _normalizeValue(queryParameters[key]),
    });
  }

  String _buildSignatureBody(dynamic data) {
    if (data == null) return '';
    if (data is FormData) {
      final fieldMap = <String, dynamic>{
        for (final kv in data.fields) kv.key: kv.value,
      };
      // Include file metadata (name, size, MIME) in the signed payload so the
      // server can detect file-swap attacks without hashing raw bytes on the
      // UI thread. Binary content is still excluded from the signature itself;
      // the X-File-Checksum header carries the SHA-256 for backends that want
      // to verify file integrity independently.
      //
      // Multiple files sharing the same key (e.g. `images[]`) are indexed as
      // `__file_images[][0]_name`, `__file_images[][1]_name`, … so every file's
      // metadata contributes to the signature independently — no overwrite.
      final fileCounters = <String, int>{};
      for (final file in data.files) {
        final idx = fileCounters[file.key] ?? 0;
        fileCounters[file.key] = idx + 1;
        final prefix = '__file_${file.key}[$idx]';
        final mf = file.value;
        fieldMap['${prefix}_name'] = mf.filename ?? '';
        fieldMap['${prefix}_size'] = mf.length.toString();
        fieldMap['${prefix}_mime'] =
            mf.contentType?.mimeType ?? 'application/octet-stream';
      }
      if (fieldMap.isEmpty) return '';
      return jsonEncode(recursiveSort(fieldMap));
    }
    if (data is Map) return jsonEncode(recursiveSort(data));
    if (data is String) {
      // A body the app encoded itself is still JSON on the wire, and the
      // contract (doc/architecture/hmac_session_keys.md) signs the canonical
      // form of any JSON body. Signing it as "" made the server reject it.
      final Object? decoded;
      try {
        decoded = jsonDecode(data);
      } on FormatException {
        return ''; // not JSON: signed as empty, as the contract says
      }
      if (decoded is Map) return jsonEncode(recursiveSort(decoded));
      if (decoded is List) return jsonEncode(decoded.map(recursiveSort).toList());
      return '';
    }
    if (data is List) return jsonEncode(data.map(recursiveSort).toList());
    return '';
  }

  /// Normalises a leaf value before JSON-encoding for signature computation.
  ///
  /// **JSON precision problem:** `jsonEncode(1.0)` produces `"1.0"` in Dart
  /// but some server-side runtimes (Python `json.dumps`, Go `encoding/json`)
  /// may produce `"1"` for the same value — causing a signature mismatch.
  /// Fix: convert whole-number doubles to int.
  ///
  /// **Query-param list problem:** `?tags=flutter&tags=dart` arrives as
  /// `{'tags': ['flutter', 'dart']}`. If the backend canonicalises the list
  /// by sorting before signing, the signatures diverge when the client sends
  /// list items in a different order. Fix: sort scalar-element lists so the
  /// canonical form is order-independent. Lists containing maps or nested
  /// lists are left unsorted — ordering there is meaningful.
  dynamic _normalizeValue(dynamic v) {
    if (v is double && v == v.truncateToDouble()) return v.toInt();
    if (v is List) {
      final normalized = v.map(_normalizeValue).toList();
      // Sort only when all elements are scalar (String/num) — mixed or nested
      // lists have meaningful ordering that must not be altered.
      if (normalized.every((e) => e is String || e is num)) {
        normalized.sort((a, b) => a.toString().compareTo(b.toString()));
      }
      return normalized;
    }
    return v;
  }

  /// Maximum nesting depth allowed in `_recursiveSort`.
  ///
  /// A deeply-nested JSON payload (e.g., 200 levels deep) sent by an attacker
  /// could otherwise exhaust the call stack or pin the UI thread for seconds.
  /// 20 levels covers all real-world API payloads; beyond that we substitute a
  /// sentinel so the signature still computes but the deep content is excluded.
  static const int _kMaxSortDepth = 20;

  /// Recursive key-sort with circular-reference and depth-limit protection.
  @visibleForTesting
  dynamic recursiveSort(dynamic item, [Set<Object>? visited, int depth = 0]) {
    if (depth > _kMaxSortDepth) return '[MAX_DEPTH]';
    if (item == null) return null;
    if (item is! Map && item is! List) return _normalizeValue(item);

    // The containers around [item], by identity. One is removed again once it
    // is done: the same object in two places (one address for billing and
    // shipping, two `const []`) is not a cycle, and signing the second one as
    // '[Circular]' made the server refuse the request.
    final ancestors = visited ?? Set<Object>.identity();
    if (!ancestors.add(item as Object)) return '[Circular]';
    try {
      return _sortContainer(item, ancestors, depth);
    } finally {
      ancestors.remove(item);
    }
  }

  Object _sortContainer(Object item, Set<Object> ancestors, int depth) {
    if (item is Map) {
      final sortedMap = <String, dynamic>{};
      final keys = item.keys.map((k) => k.toString()).toList()..sort();
      for (final key in keys) {
        sortedMap[key] = recursiveSort(item[key], ancestors, depth + 1);
      }
      return sortedMap;
    }
    return (item as List)
        .map((e) => recursiveSort(e, ancestors, depth + 1))
        .toList();
  }
}
