import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:crypto/crypto.dart';

class Res {
  Res(this.status, this.body, this.headers);

  final int status;
  final Map<String, dynamic> body;
  final Map<String, String> headers;

  Map<String, dynamic> get data {
    final d = body['data'];
    return d is Map<String, dynamic> ? d : <String, dynamic>{};
  }

  Map<String, dynamic>? get error => body['error'] as Map<String, dynamic>?;
  String? get errorCode => error?['code'] as String?;
}

/// Independent re-implementation of the client's signing algorithm (see
/// packages/flutter_base_core/.../hmac_interceptor.dart). Deliberately NOT
/// shared with the server code so the two can disagree and be caught.
dynamic _normalize(dynamic v) {
  if (v is double && v == v.truncateToDouble()) return v.toInt();
  if (v is List) {
    final n = v.map<dynamic>(_normalize).toList();
    if (n.every((e) => e is String || e is num)) {
      n.sort((a, b) => a.toString().compareTo(b.toString()));
    }
    return n;
  }
  return v;
}

dynamic _sortDeep(dynamic item) {
  if (item is Map) {
    final keys = item.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: _sortDeep(item[k])};
  }
  if (item is List) return item.map<dynamic>(_sortDeep).toList();
  return _normalize(item);
}

String sign({
  required String apiKey,
  required String deviceId,
  required String path,
  required String timestamp,
  Map<String, dynamic>? query,
  Object? body,
}) {
  final q = (query == null || query.isEmpty)
      ? ''
      : jsonEncode({
          for (final k in (query.keys.toList()..sort())) k: _normalize(query[k]),
        });
  final b = body == null
      ? ''
      : (body is Map || body is List)
          ? jsonEncode(_sortDeep(body))
          : '';
  final msg = '$path$timestamp$q$b';
  return Hmac(sha256, utf8.encode('$apiKey$deviceId'))
      .convert(utf8.encode(msg))
      .toString();
}

/// Independent re-implementation of the client's v2 (session key) signing.
String signV2({
  required List<int> secret,
  required String method,
  required String path,
  required String timestamp,
  required String nonce,
  Map<String, List<String>>? query,
  Object? body,
}) {
  final q = (query == null || query.isEmpty)
      ? ''
      : jsonEncode({
          for (final k in (query.keys.toList()..sort()))
            k: query[k]!.length == 1
                ? query[k]!.single
                : (List<String>.of(query[k]!)..sort()),
        });
  final b = body == null
      ? ''
      : (body is Map || body is List)
          ? jsonEncode(_sortDeep(body))
          : '';
  final msg = [
    'FB-HMAC-SHA256-V2',
    method.toUpperCase(),
    path,
    timestamp,
    nonce,
    q,
    b,
  ].join('\n');
  return Hmac(sha256, secret).convert(utf8.encode(msg)).toString();
}

List<int> decodeKey(String b64) => base64Url.decode(base64Url.normalize(b64));

/// A signing client. `clockOffset` models the device clock relative to the
/// real clock, so tests can exercise skew handling.
class TestClient {
  TestClient(this.server, {this.deviceId = 'device-hash-1'});

  final MockServer server;
  final String deviceId;
  final HttpClient _http = HttpClient();

  String? accessToken;
  String? refreshToken;

  /// The session signing key from the last login/refresh.
  String? signingKeyId;
  List<int>? signingKeySecret;

  /// Sign with the session key (v2) instead of the app key (v1).
  bool useSessionKey = false;

  /// Sign with the app key (v1) when not signing with the session key. Off
  /// models a client with `HmacInterceptor.appKeySigning = false`: requests
  /// without a session key go unsigned.
  bool appKeySigning = true;
  int _nonceSeq = 0;
  Duration clockOffset = Duration.zero;

  Future<void> close() async => _http.close(force: true);

  Future<Res> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? query,
    Map<String, String> headers = const {},
    bool signed = true,
    bool authorized = true,
    String? timestamp,
    String? signature,
    String? signedPath,
    String? nonce,
    List<int>? v2Secret,
    String? v2KeyId,
  }) async {
    final uri = server.baseUri.replace(
      path: path,
      queryParameters: query?.map((k, v) => MapEntry(k, v.toString())),
    );
    final req = await _http.openUrl(method, uri);
    req.headers.set('X-Api-Key', server.config.apiKey);
    if (authorized && accessToken != null) {
      req.headers.set('Authorization', 'Bearer $accessToken');
    }
    final v2 = signed && useSessionKey && signingKeyId != null;
    if (v2) {
      final ts = timestamp ??
          DateTime.now().add(clockOffset).millisecondsSinceEpoch.toString();
      final n = nonce ?? 'nonce-${++_nonceSeq}-${DateTime.now().microsecondsSinceEpoch}';
      req.headers
        ..set('X-Signature-Version', '2')
        ..set('X-Key-Id', v2KeyId ?? signingKeyId!)
        ..set('X-Nonce', n)
        ..set('X-Timestamp', ts)
        ..set('X-Device-ID', deviceId)
        ..set(
          'X-Signature',
          signature ??
              signV2(
                secret: v2Secret ?? signingKeySecret!,
                method: method,
                path: uri.path,
                timestamp: ts,
                nonce: n,
                query: uri.queryParametersAll,
                body: body,
              ),
        );
    } else if (signed && appKeySigning) {
      final ts = timestamp ??
          DateTime.now().add(clockOffset).millisecondsSinceEpoch.toString();
      req.headers
        ..set('X-Timestamp', ts)
        ..set('X-Device-ID', deviceId)
        ..set(
          'X-Signature',
          signature ??
              sign(
                apiKey: server.config.apiKey,
                deviceId: deviceId,
                path: signedPath ?? path,
                timestamp: ts,
                query: query,
                body: body,
              ),
        );
    }
    headers.forEach(req.headers.set);
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close();
    final text = await utf8.decoder.bind(res).join();
    final h = <String, String>{};
    res.headers.forEach((k, v) => h[k] = v.join(','));
    return Res(
      res.statusCode,
      text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>,
      h,
    );
  }

  Future<Res> login(String email, [String password = 'password123']) async {
    final r = await send(
      'POST',
      '/v1/auth/login',
      body: {'email': email, 'password': password},
      authorized: false,
    );
    if (r.status == 200) _takeTokens(r.data);
    return r;
  }

  /// Refreshes with the stored refresh token (signed with the app key, as
  /// the client does) and keeps the new tokens and key.
  Future<Res> refresh() async {
    final wasV2 = useSessionKey;
    useSessionKey = false;
    try {
      final r = await send(
        'POST',
        '/v1/auth/token/refresh',
        body: {'refresh_token': refreshToken, 'user_type': 'customer'},
        authorized: false,
      );
      if (r.status == 200) _takeTokens(r.data);
      return r;
    } finally {
      useSessionKey = wasV2;
    }
  }

  void _takeTokens(Map<String, dynamic> data) {
    accessToken = data['access_token'] as String;
    refreshToken = data['refresh_token'] as String;
    final id = data['signing_key_id'];
    final key = data['signing_key'];
    signingKeyId = id is String ? id : null;
    signingKeySecret = key is String ? decodeKey(key) : null;
  }

  Future<Res> transfer({
    required String from,
    required String to,
    required int amountMinor,
    required String key,
    String memo = '',
    String? currency,
  }) => send(
    'POST',
    '/v1/transfers',
    headers: {'X-Idempotency-Key': key},
    body: {
      'from_account_id': from,
      'to_account_id': to,
      'amount_minor': amountMinor,
      if (memo.isNotEmpty) 'memo': memo,
      if (currency != null) 'currency': currency,
    },
  );

  Future<Map<String, dynamic>> state() async {
    final r = await send('GET', '/__state', signed: false, authorized: false);
    return r.data;
  }

  Future<Map<String, dynamic>> stats() async {
    final r = await send('GET', '/__stats', signed: false, authorized: false);
    return r.data;
  }

  Future<void> chaos(Map<String, dynamic> settings) async {
    await send('POST', '/__chaos',
        body: settings, signed: false, authorized: false);
  }

  Future<void> reset() async {
    await send('POST', '/__reset', signed: false, authorized: false);
    accessToken = null;
    refreshToken = null;
    signingKeyId = null;
    signingKeySecret = null;
    useSessionKey = false;
    clockOffset = Duration.zero;
  }
}

int balanceOf(Map<String, dynamic> state, String accountId) {
  final accounts = (state['accounts'] as List).cast<Map<String, dynamic>>();
  return accounts.firstWhere((a) => a['id'] == accountId)['balance_minor'] as int;
}
