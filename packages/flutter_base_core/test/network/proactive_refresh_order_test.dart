import 'dart:convert';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chaos/support/harness.dart';

/// Records the headers a request leaves with, after every interceptor.
class _LastHeaders extends Interceptor {
  Map<String, dynamic>? headers;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!options.path.contains('/auth/')) headers = Map.of(options.headers);
    handler.next(options);
  }
}

/// An access token that expires in a few seconds, so the next request
/// refreshes it before going out. Its signature does not matter: the
/// refresh replaces it before anything is sent.
String _expiringToken() {
  String part(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(seconds: 5)).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256'})}.${part({'sub': 1, 'exp': exp})}.sig';
}

void main() {
  late ChaosHarness h;
  late _LastHeaders sent;

  setUp(() async {
    h = await ChaosHarness.start();
    sent = _LastHeaders();
    h.dio.interceptors.add(sent);
  });
  tearDown(() async => h.dispose());

  /// In memory and in storage, as after a real login: a valid token in
  /// storage would mean that another isolate has already refreshed.
  Future<String> expireSoon() async {
    final token = _expiringToken();
    await h.storage.write(StorageKey.userAccessToken, token);
    h.tokenCache.set(token);
    return token;
  }

  test('a request that triggers a refresh is signed with the new session key '
      'and carries the new token', () async {
    await h.login();
    final oldKey = SessionSigningKey.decode(
      await h.storage.read<String>(StorageKey.sessionSigningKey),
    )!;
    await expireSoon();

    final response = await h.dio.get<dynamic>('/v1/cards');
    expect(response.statusCode, 200);
    expect(h.server.auth.refreshCalls, 1);

    final newKey = SessionSigningKey.decode(
      await h.storage.read<String>(StorageKey.sessionSigningKey),
    )!;
    expect(newKey.id, isNot(oldKey.id));
    expect(sent.headers!['X-Key-Id'], newKey.id, reason: 'signed with the key the refresh issued');
    expect(sent.headers!['Authorization'], 'Bearer ${h.tokenCache.accessToken}');
  });

  test('requests that find the token expiring together share one refresh', () async {
    await h.login();
    await expireSoon();

    final responses = await Future.wait([
      h.dio.get<dynamic>('/v1/cards'),
      h.dio.get<dynamic>('/v1/wallet/accounts'),
      h.dio.get<dynamic>('/v1/cards?page=2'),
    ]);

    expect(responses.map((r) => r.statusCode), everyElement(200));
    expect(h.server.auth.refreshCalls, 1);
  });

  test('a refresh that fails for a moment keeps the session', () async {
    await h.login();
    final refreshToken = await h.storage.read<String>(StorageKey.userRefreshToken);
    final expiring = await expireSoon();
    h.server.chaos
      ..rejectPathPrefix = '/v1/auth/token/refresh'
      ..rejectStatus = 503;

    await expectLater(h.dio.get<dynamic>('/v1/cards'), throwsA(isA<DioException>()));

    expect(h.tokenCache.accessToken, expiring);
    expect(h.tokenCache.isSessionEnded, isFalse);
    expect(await h.storage.read<String>(StorageKey.userRefreshToken), refreshToken);
  });
}
