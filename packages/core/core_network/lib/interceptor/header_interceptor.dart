import 'dart:async';

import 'package:core_domain/config/core_global.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_global_states/language_cubit.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:core_network/interceptor/api_host.dart';
import 'package:core_network/interceptor/base_interceptor.dart';
import 'package:core_network/interceptor/session_guard.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:core_utils/device_util.dart';
import 'package:dio/dio.dart';

/// Attaches standard request headers (auth, device info, language, API key).
///
/// Dependencies are **constructor-injected** rather than resolved via
/// `di.get<>()` inside [onRequest]. [onRequest] executes on every network
/// call — performing a GetIt lookup in a hot path is wasteful even though
/// GetIt itself is O(1). Constructor injection also makes the class easily
/// testable without a live DI container.
class HeaderInterceptor extends BaseInterceptor {
  HeaderInterceptor({
    required DeviceUtil deviceUtil,
    required TokenCache tokenCache,
    required LanguageCubit languageCubit,
    required LocalStorage localStorage,
  }) : _deviceUtil = deviceUtil,
       _tokenCache = tokenCache,
       _languageCubit = languageCubit,
       _localStorage = localStorage;

  final DeviceUtil _deviceUtil;
  final TokenCache _tokenCache;
  final LanguageCubit _languageCubit;
  final LocalStorage _localStorage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final traceId = Zone.current[#traceId] as String?;
    if (traceId != null) {
      options.headers['X-Trace-ID'] = traceId;
    }

    // Requests to another host (CDN, pre-signed upload URL, OTA manifest)
    // get none of the API headers below: no token, no API key, no device
    // details.
    if (!isApiHostRequest(options)) {
      handler.next(options);
      return;
    }

    final accessToken = await _tokenCache.loadOnce(
      () => _localStorage.read<String>(StorageKey.userAccessToken),
    );

    // Never attach this session's token to a request of an earlier one: a
    // retry or a queued write of the user who just logged out. No await may
    // come between this check and the use of [accessToken].
    final account = options.extra[SessionGuard.accountExtra];
    final otherAccount =
        account is String &&
        await _localStorage.read<String>(StorageKey.outboxAccount) != account;
    if (otherAccount || SessionGuard.isStale(options, _tokenCache)) {
      // `true`: the outbox and the deduplication learn that it ended.
      handler.reject(SessionGuard.error(options), true);
      return;
    }

    // Language is read from the in-memory LanguageCubit state — O(1), no I/O.
    final language = _languageCubit.state;

    // Defaults only: a caller that sets its own Accept or Content-Type (a
    // form-encoded token call, a binary upload) keeps it.
    if (!options.headers.containsKey('accept')) {
      options.headers['Accept'] = '*/*';
    }
    options.contentType ??= Headers.jsonContentType;

    options.headers.addAll({
      'Connection': 'keep-alive',
      'X-Client-Type': 'mobile_app',
      'X-Device-Name': headerSafe(_deviceUtil.deviceName),
      'X-Platform': _deviceUtil.platform,
      'X-App-Version': _deviceUtil.versionName,
      'X-OS-Version': _deviceUtil.osVersion,
      'X-Language': language.code,
      // SECURITY NOTE — X-Api-Key travels in clear text inside the TLS
      // tunnel and is also half of the HMAC secret (HmacInterceptor), whose
      // other half, X-Device-ID, is sent in the same request. Anyone who can
      // read one request can therefore sign others. Treat it as an app
      // identifier, not a secret; real request signing needs a key the
      // backend issues per session.
      'X-Api-Key': environment.xApiKey,
      if (accessToken?.isNotEmpty ?? false)
        'Authorization': 'Bearer $accessToken',
    });

    handler.next(options);
  }

  /// [value] as an HTTP header may carry it. An owner's device name can be
  /// "iPhone của Hoà"; dart:io refuses such a header, and with it the
  /// request. Those characters go percent-encoded, plain ones as they are.
  static String headerSafe(String value) => value.replaceAllMapped(
    RegExp(r'[^\x20-\x7E]+'),
    (match) => Uri.encodeComponent(match[0]!),
  );
}
