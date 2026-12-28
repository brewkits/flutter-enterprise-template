import 'dart:convert';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_network/interceptor/hmac_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

String _tokenExpiring(Duration fromNow) {
  String part(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().add(fromNow).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256'})}.${part({'sub': 1, 'exp': exp})}.sig';
}

/// The app has just started on a phone whose clock is wrong: the correction
/// learnt from the server's Date header is gone, and whatever is sent first
/// is refused. Seen on an emulator, where the background sync found the
/// access token expired, had its refresh refused for the time, and signed
/// the user out with a sale still in the outbox.
void main() {
  late ChaosHarness h;

  setUp(() async {
    h = await ChaosHarness.start();
  });
  tearDown(() async => h.dispose());

  /// Signs in while the server's clock is [server] away from the device's,
  /// then starts the app again.
  Future<void> signInAndRestart(Duration server) async {
    h.server.chaos.clockSkewMs = server.inMilliseconds;
    await h.login('alice@example.com', 'alice');
    HmacInterceptor.resetServerOffset();
  }

  Future<void> accessTokenExpires(Duration fromNow) async {
    final token = _tokenExpiring(fromNow);
    await h.storage.write(StorageKey.userAccessToken, token);
    h.tokenCache.set(token);
  }

  for (final off in const [Duration(minutes: 20), Duration(minutes: -20)]) {
    test('server ${off.inMinutes} min away: sign-in and the first request after a restart succeed', () async {
      await signInAndRestart(off);
      final response = await h.dio.get<dynamic>('/v1/wallet/accounts');
      expect(response.statusCode, 200);
      // With the server behind, the token looks used up until its first answer.
      expect(h.server.auth.refreshCalls, off.isNegative ? 1 : 0);
    });

    test('server ${off.inMinutes} min away: a refresh sent first does not sign the user out', () async {
      await signInAndRestart(off);
      await accessTokenExpires(const Duration(seconds: 5));
      final response = await h.dio.get<dynamic>('/v1/wallet/accounts');
      expect(response.statusCode, 200);
      expect(h.tokenCache.isSessionEnded, isFalse);
      expect(await h.storage.read<String>(StorageKey.userRefreshToken), isNotNull);
    });
  }

  test('a queued write goes out once', () async {
    await signInAndRestart(const Duration(minutes: 20));
    h.connectivity.setOnline(online: false);
    await h.postTransfer();
    await accessTokenExpires(const Duration(seconds: 5));
    h.connectivity.setOnline(online: true);
    await h.worker.processOutbox();
    expect(h.committedTransfers, 1);
    expect(h.tokenCache.isSessionEnded, isFalse);
  });

  test('a refresh token the server no longer accepts still ends the session', () async {
    await signInAndRestart(const Duration(minutes: 20));
    await accessTokenExpires(const Duration(seconds: 5));
    await h.storage.write(StorageKey.userRefreshToken, 'revoked');
    await expectLater(h.dio.get<dynamic>('/v1/wallet/accounts'), throwsA(anything));
    expect(h.tokenCache.isSessionEnded, isTrue);
  });

  test("a clock ahead of the token's life does not refresh before every request", () async {
    // The token lives 5 minutes by the server's clock, 20 minutes behind.
    h.server.chaos.clockSkewMs = -const Duration(minutes: 20).inMilliseconds;
    await h.login('alice@example.com', 'alice');
    for (var i = 0; i < 3; i++) {
      expect((await h.dio.get<dynamic>('/v1/wallet/accounts')).statusCode, 200);
    }
    expect(h.server.auth.refreshCalls, 0);
  });
}
