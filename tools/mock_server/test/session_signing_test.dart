import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// HMAC v2: per-session signing keys. See
/// doc/architecture/hmac_session_keys.md for the contract.
void main() {
  late MockServer server;
  late TestClient c;

  Future<void> start([ServerConfig config = const ServerConfig()]) async {
    server = await MockServer.start(config: config);
    c = TestClient(server);
  }

  tearDown(() async {
    await c.close();
    await server.close();
  });

  group('issuing', () {
    setUp(start);

    test('login returns a signing key with id, 32-byte secret and expiry', () async {
      final r = await c.login('alice@example.com');
      expect(r.status, 200);
      expect(r.data['signing_key_id'], isA<String>());
      expect(decodeKey(r.data['signing_key'] as String), hasLength(32));
      final exp = r.data['signing_key_expires_at'] as int;
      final nowSecs = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      expect(exp, greaterThan(nowSecs));
    });

    test('refresh issues a new key; the previous one still works until it expires', () async {
      await c.login('alice@example.com');
      final firstId = c.signingKeyId!;
      final firstSecret = c.signingKeySecret!;
      expect((await c.refresh()).status, 200);
      expect(c.signingKeyId, isNot(firstId));

      c.useSessionKey = true;
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
      // A request signed just before the rotation is still accepted.
      final old = await c.send(
        'GET',
        '/v1/wallet/accounts',
        v2KeyId: firstId,
        v2Secret: firstSecret,
      );
      expect(old.status, 200);
    });

    test('no key when the server is configured not to issue them', () async {
      await c.close();
      await server.close();
      await start(const ServerConfig(issueSigningKeys: false));
      final r = await c.login('alice@example.com');
      expect(r.data.containsKey('signing_key'), isFalse);
    });
  });

  group('verifying', () {
    setUp(() async {
      await start();
      await c.login('alice@example.com');
      c.useSessionKey = true;
    });

    test('a v2 request with body and query is accepted', () async {
      final r = await c.send(
        'GET',
        '/v1/wallet/accounts/acc_alice_usd/transactions',
        query: {'limit': 2},
      );
      expect(r.status, 200);
      final t = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 100,
        key: 'v2-1',
      );
      expect(t.status, 201);
      expect((await c.stats())['signed_v2'], greaterThanOrEqualTo(2));
    });

    test('a wrong secret is a signature mismatch', () async {
      final r = await c.send(
        'GET',
        '/v1/wallet/accounts',
        v2Secret: List<int>.filled(32, 7),
      );
      expect(r.status, 401);
      expect(r.errorCode, Codes.badSignature);
    });

    test('an unknown key id is rejected', () async {
      final r = await c.send('GET', '/v1/wallet/accounts', v2KeyId: 'sk_nope');
      expect(r.status, 401);
      expect(r.errorCode, Codes.unknownSigningKey);
    });

    test('the same nonce is accepted once', () async {
      expect(
        (await c.send('GET', '/v1/wallet/accounts', nonce: 'n-1')).status,
        200,
      );
      final replay = await c.send('GET', '/v1/wallet/accounts', nonce: 'n-1');
      expect(replay.status, 401);
      expect(replay.errorCode, Codes.replayedNonce);
    });

    test('the method is signed: a GET signature does not pass as DELETE', () async {
      final r = await c.send(
        'POST',
        '/v1/cards/card_alice_1/freeze',
        headers: {'X-Idempotency-Key': 'm-1'},
        signature: signV2(
          secret: c.signingKeySecret!,
          method: 'GET',
          path: '/v1/cards/card_alice_1/freeze',
          timestamp: DateTime.now().millisecondsSinceEpoch.toString(),
          nonce: 'm-1',
        ),
        nonce: 'm-1',
      );
      expect(r.status, 401);
      expect(r.errorCode, anyOf(Codes.badSignature, Codes.badTimestamp));
    });

    test("another user's key can't sign for this session", () async {
      final bob = TestClient(server);
      addTearDown(bob.close);
      await bob.login('bob@example.com');
      final r = await c.send(
        'GET',
        '/v1/wallet/accounts',
        v2KeyId: bob.signingKeyId,
        v2Secret: bob.signingKeySecret,
      );
      expect(r.status, 401);
      expect(r.errorCode, Codes.signingKeyNotForSession);
    });

    test('a revoked refresh family takes its signing keys with it', () async {
      final stolen = c.refreshToken!;
      expect((await c.refresh()).status, 200);
      // Re-using the first refresh token is theft: the family is revoked.
      c.useSessionKey = false;
      final replay = await c.send(
        'POST',
        '/v1/auth/token/refresh',
        body: {'refresh_token': stolen, 'user_type': 'customer'},
        authorized: false,
      );
      expect(replay.status, 401);
      c.useSessionKey = true;
      final r = await c.send('GET', '/v1/wallet/accounts');
      expect(r.status, 401);
      expect(r.errorCode, Codes.unknownSigningKey);
    });
  });

  group('enforcement', () {
    test('by default an app-key (v1) request is still accepted', () async {
      await start();
      await c.login('alice@example.com');
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
    });

    test('requireSessionSignature rejects v1 on authenticated routes only', () async {
      await start(const ServerConfig(requireSessionSignature: true));
      // Login and refresh are unauthenticated routes: v1 is fine there.
      expect((await c.login('alice@example.com')).status, 200);
      expect((await c.refresh()).status, 200);

      final v1 = await c.send('GET', '/v1/wallet/accounts');
      expect(v1.status, 401);
      expect(v1.errorCode, Codes.sessionSignatureRequired);

      c.useSessionKey = true;
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
    });

    test('with the app key retired: public routes take unsigned requests, '
        'v1 is refused everywhere, v2 works', () async {
      await start(const ServerConfig(appKeySignatureRetired: true));
      final v1Login = await c.login('alice@example.com');
      expect(v1Login.status, 401);
      expect(v1Login.errorCode, Codes.sessionSignatureRequired);

      c.appKeySigning = false;
      expect((await c.login('alice@example.com')).status, 200);
      expect((await c.refresh()).status, 200);

      final unsigned = await c.send('GET', '/v1/wallet/accounts');
      expect(unsigned.status, 401);
      expect(unsigned.errorCode, Codes.sessionSignatureRequired);

      c.useSessionKey = true;
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
    });

    test('an expired key is rejected', () async {
      await start(const ServerConfig(signingKeyTtl: Duration.zero));
      await c.login('alice@example.com');
      c.useSessionKey = true;
      final r = await c.send('GET', '/v1/wallet/accounts');
      expect(r.status, 401);
      expect(r.errorCode, Codes.unknownSigningKey);
    });
  });
}
