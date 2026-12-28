import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late MockServer server;
  late TestClient c;

  setUp(() async {
    server = await MockServer.start();
    c = TestClient(server);
  });

  tearDown(() async {
    await c.close();
    await server.close();
  });

  group('health & envelope', () {
    test('health is reachable without signing or auth', () async {
      final r = await c.send('GET', '/v1/health', signed: false, authorized: false);
      expect(r.status, 200);
      expect(r.data['status'], 'ok');
      expect(r.body.containsKey('error'), isTrue, reason: 'client expects the key');
    });

    test('unknown route is a JSON 404', () async {
      final r = await c.send('GET', '/v1/nope');
      expect(r.status, 404);
      expect(r.errorCode, Codes.notFound);
    });

    test('responses carry a Date header (client uses it for clock sync)', () async {
      final r = await c.send('GET', '/v1/health', signed: false, authorized: false);
      expect(r.headers.containsKey('date'), isTrue);
    });
  });

  group('HMAC request signing', () {
    test('missing signature headers are rejected', () async {
      final r = await c.send('POST', '/v1/auth/login',
          body: {'email': 'alice@example.com', 'password': 'password123'},
          signed: false);
      expect(r.status, 401);
      expect(r.errorCode, Codes.badSignature);
    });

    test('a tampered body invalidates the signature', () async {
      final ts = DateTime.now().millisecondsSinceEpoch.toString();
      final good = sign(
        apiKey: server.config.apiKey,
        deviceId: c.deviceId,
        path: '/v1/auth/login',
        timestamp: ts,
        body: {'email': 'alice@example.com', 'password': 'password123'},
      );
      final r = await c.send(
        'POST',
        '/v1/auth/login',
        body: {'email': 'alice@example.com', 'password': 'DIFFERENT'},
        timestamp: ts,
        signature: good,
      );
      expect(r.status, 401);
      expect(r.errorCode, Codes.badSignature);
    });

    test('key order and whole-number doubles do not change the signature', () async {
      // Body built with keys in reverse order and a double that is a whole
      // number; the canonical form (sorted, 5.0 -> 5) must still match.
      final ts = DateTime.now().millisecondsSinceEpoch.toString();
      await c.login('alice@example.com');
      final body = <String, dynamic>{
        'to_account_id': 'acc_bob_usd',
        'memo': 'canon',
        'from_account_id': 'acc_alice_usd',
        'amount_minor': 500,
      };
      final sig = sign(
        apiKey: server.config.apiKey,
        deviceId: c.deviceId,
        path: '/v1/transfers',
        timestamp: ts,
        body: {...body, 'amount_minor': 500.0},
      );
      final r = await c.send(
        'POST',
        '/v1/transfers',
        body: body,
        headers: {'X-Idempotency-Key': 'canon-1'},
        timestamp: ts,
        signature: sig,
      );
      expect(r.status, 201, reason: r.body.toString());
    });

    test('query parameters are part of the signature', () async {
      await c.login('alice@example.com');
      final r = await c.send(
        'GET',
        '/v1/wallet/accounts/acc_alice_usd/transactions',
        query: {'limit': 5},
      );
      expect(r.status, 200);

      final ts = DateTime.now().millisecondsSinceEpoch.toString();
      final forged = sign(
        apiKey: server.config.apiKey,
        deviceId: c.deviceId,
        path: '/v1/wallet/accounts/acc_alice_usd/transactions',
        timestamp: ts,
        query: {'limit': 5},
      );
      final tampered = await c.send(
        'GET',
        '/v1/wallet/accounts/acc_alice_usd/transactions',
        query: {'limit': 500},
        timestamp: ts,
        signature: forged,
      );
      expect(tampered.status, 401);
    });

    test('a timestamp outside the tolerance is rejected', () async {
      c.clockOffset = const Duration(minutes: 10);
      final r = await c.send('POST', '/v1/auth/login',
          body: {'email': 'alice@example.com', 'password': 'password123'},
          authorized: false);
      expect(r.status, 401);
      expect(r.errorCode, Codes.badTimestamp);
    });

    test('a wrong device id yields a different key and is rejected', () async {
      final ts = DateTime.now().millisecondsSinceEpoch.toString();
      final sig = sign(
        apiKey: server.config.apiKey,
        deviceId: 'some-other-device',
        path: '/v1/auth/login',
        timestamp: ts,
        body: {'email': 'alice@example.com', 'password': 'password123'},
      );
      final r = await c.send('POST', '/v1/auth/login',
          body: {'email': 'alice@example.com', 'password': 'password123'},
          timestamp: ts,
          signature: sig,
          authorized: false);
      expect(r.status, 401);
    });

    test('path spelling without a leading slash is accepted (client signs options.path)', () async {
      final r = await c.send('POST', '/v1/auth/login',
          body: {'email': 'alice@example.com', 'password': 'password123'},
          signedPath: 'v1/auth/login',
          authorized: false);
      expect(r.status, 200);
    });
  });

  group('auth', () {
    test('login returns the LoginResponse shape the client parses', () async {
      final r = await c.login('alice@example.com');
      expect(r.status, 200);
      expect(r.data['id'], 1);
      expect(r.data['user_type'], 'customer');
      final parts = (r.data['access_token'] as String).split('.');
      expect(parts, hasLength(3));
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      ) as Map<String, dynamic>;
      expect(payload['exp'], isA<int>());
    });

    test('deleting the account ends its tokens and sign-in at once', () async {
      await c.login('alice@example.com');
      final refresh = c.refreshToken!;
      final r = await c.send('DELETE', '/v1/account');
      expect(r.status, 200);
      expect(r.data['status'], 'deleted');

      expect((await c.send('GET', '/v1/wallet/accounts')).status, 401);
      final refreshed = await c.send('POST', '/v1/auth/token/refresh',
          body: {'refresh_token': refresh, 'user_type': 'customer'},
          authorized: false);
      expect(refreshed.status, 401);
      expect((await c.login('alice@example.com')).status, 401);
      // Another user is untouched.
      expect((await c.login('bob@example.com')).status, 200);
    });

    test('logout revokes the session: its refresh token and access token stop working', () async {
      await c.login('alice@example.com');
      final refresh = c.refreshToken!;

      final out = await c.send('POST', '/v1/auth/logout',
          body: {'refresh_token': refresh}, authorized: false);
      expect(out.status, 200);

      expect((await c.send('GET', '/v1/wallet/accounts')).status, 401);
      final refreshed = await c.send('POST', '/v1/auth/token/refresh',
          body: {'refresh_token': refresh, 'user_type': 'customer'},
          authorized: false);
      expect(refreshed.status, 401);
      // Signing in again starts a new session.
      expect((await c.login('alice@example.com')).status, 200);
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
    });

    test('logout with an unknown refresh token still answers 200 (no oracle)', () async {
      final out = await c.send('POST', '/v1/auth/logout',
          body: {'refresh_token': 'rt_unknown'}, authorized: false);
      expect(out.status, 200);
    });

    group('a refresh whose answer was lost', () {
      late MockServer lenient;
      late TestClient app;
      setUp(() async {
        lenient = await MockServer.start(config: const ServerConfig(refreshReuseGrace: Duration(minutes: 1)));
        app = TestClient(lenient);
        await app.login('alice@example.com');
      });
      tearDown(() async {
        await app.close();
        await lenient.close();
      });
      Future<Res> refresh(String token) => app.send('POST', '/v1/auth/token/refresh',
          body: {'refresh_token': token, 'user_type': 'customer'}, authorized: false);

      test('can be repeated while its token was never used', () async {
        final first = app.refreshToken!;
        expect((await refresh(first)).status, 200); // lost
        final again = await refresh(first);
        expect(again.status, 200);
        expect((await refresh(again.data['refresh_token'] as String)).status, 200);
      });

      test('still ends the session when both answers turn up in use', () async {
        final first = app.refreshToken!;
        final lost = (await refresh(first)).data['refresh_token'] as String;
        final again = (await refresh(first)).data['refresh_token'] as String;
        expect((await refresh(lost)).status, 401);
        expect((await refresh(again)).status, 401, reason: 'the family is revoked');
      });

      test('is not accepted once the new token has been used', () async {
        final first = app.refreshToken!;
        final second = (await refresh(first)).data['refresh_token'] as String;
        expect((await refresh(second)).status, 200);
        expect((await refresh(first)).status, 401);
      });
    });

    group('biometric login', () {
      Future<Map<String, dynamic>> enroll() async =>
          (await c.send('POST', '/v1/auth/biometric/enroll', body: {})).data;
      Future<Res> loginWith(Object? token) =>
          c.send('POST', '/v1/auth/biometric/login', body: {'biometric_token': token}, authorized: false);

      test('needs a session to turn on', () async {
        expect((await c.send('POST', '/v1/auth/biometric/enroll', body: {})).status, 401);
      });

      test('outlives a logout and opens a new session, more than once', () async {
        await c.login('alice@example.com');
        final grant = await enroll();
        await c.send('POST', '/v1/auth/logout', body: {'refresh_token': c.refreshToken}, authorized: false);

        for (var i = 0; i < 2; i++) {
          final r = await loginWith(grant['biometric_token']);
          expect(r.status, 200);
          expect(r.data['id'], 1);
          c.accessToken = r.data['access_token'] as String;
          expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
        }
      });

      test('revoke needs no session, stops the token, and tells nothing about unknown ids', () async {
        await c.login('alice@example.com');
        final grant = await enroll();
        final other = await enroll();
        for (final id in [grant['enrollment_id'], 'unknown']) {
          final r = await c.send('POST', '/v1/auth/biometric/revoke', body: {'enrollment_id': id}, authorized: false);
          expect(r.status, 200);
        }
        final refused = await loginWith(grant['biometric_token']);
        expect(refused.status, 401);
        expect(refused.errorCode, 'auth.007');
        // The enrollment id is not a credential, and another device's
        // enrollment is untouched.
        expect((await loginWith(other['enrollment_id'])).status, 401);
        expect((await loginWith(other['biometric_token'])).status, 200);
      });

      test('account deletion ends it', () async {
        await c.login('alice@example.com');
        final grant = await enroll();
        await c.send('DELETE', '/v1/account');
        expect((await loginWith(grant['biometric_token'])).status, 401);
      });

      test('a request without a token is 400', () async {
        expect((await loginWith(null)).status, 400);
      });
    });

    test('bad credentials are 401', () async {
      final r = await c.login('alice@example.com', 'wrong');
      expect(r.status, 401);
      expect(r.errorCode, 'auth.001');
    });

    test('protected route without a token is 401', () async {
      final r = await c.send('GET', '/v1/wallet/accounts');
      expect(r.status, 401);
    });

    test('refresh rotates tokens and the old refresh token is single-use', () async {
      await c.login('alice@example.com');
      final first = c.refreshToken!;
      final ok = await c.send('POST', '/v1/auth/token/refresh',
          body: {'refresh_token': first, 'user_type': 'customer'},
          authorized: false);
      expect(ok.status, 200);
      final second = ok.data['refresh_token'] as String;
      expect(second, isNot(first));

      // Re-using the old token is treated as theft: family revoked.
      final replay = await c.send('POST', '/v1/auth/token/refresh',
          body: {'refresh_token': first, 'user_type': 'customer'},
          authorized: false);
      expect(replay.status, 401);
      final after = await c.send('POST', '/v1/auth/token/refresh',
          body: {'refresh_token': second, 'user_type': 'customer'},
          authorized: false);
      expect(after.status, 401, reason: 'whole family must be revoked');
    });

    test('chaos expire_tokens invalidates previously issued access tokens', () async {
      await c.login('alice@example.com');
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
      await c.chaos({'expire_tokens': true});
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 401);
    });

    test("a user cannot read another user's account", () async {
      await c.login('alice@example.com');
      final r = await c.send('GET', '/v1/wallet/accounts/acc_bob_usd/transactions');
      expect(r.status, 404);
    });
  });

  group('ledger', () {
    setUp(() async => c.login('alice@example.com'));

    test('transfer moves money and conserves the total', () async {
      final before = await c.state();
      final r = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 2500,
        key: 'k1',
      );
      expect(r.status, 201);
      final after = await c.state();
      expect(balanceOf(after, 'acc_alice_usd'), 100000 - 2500);
      expect(balanceOf(after, 'acc_bob_usd'), 500000 + 2500);
      expect(after['totals_by_currency'], before['totals_by_currency']);
    });

    test('insufficient funds is 422 and changes nothing', () async {
      final r = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 100001,
        key: 'k2',
      );
      expect(r.status, 422);
      expect(r.errorCode, Codes.insufficientFunds);
      expect((await c.state())['txn_count'], 0);
    });

    test('currency mismatch and non-positive amounts are rejected', () async {
      final mismatch = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_jpy',
        amountMinor: 100,
        key: 'k3',
      );
      expect(mismatch.errorCode, Codes.currencyMismatch);
      final zero = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 0,
        key: 'k4',
      );
      expect(zero.errorCode, Codes.invalidAmount);
      final negative = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: -5,
        key: 'k5',
      );
      expect(negative.errorCode, Codes.invalidAmount);
    });

    test('cannot transfer from an account you do not own', () async {
      final r = await c.transfer(
        from: 'acc_bob_usd',
        to: 'acc_alice_usd',
        amountMinor: 100,
        key: 'k6',
      );
      expect(r.status, 404);
    });

    test('history is newest-first and paginates with a cursor', () async {
      for (var i = 1; i <= 5; i++) {
        await c.transfer(
          from: 'acc_alice_usd',
          to: 'acc_bob_usd',
          amountMinor: i * 100,
          key: 'h$i',
        );
      }
      final page1 = await c.send(
        'GET',
        '/v1/wallet/accounts/acc_alice_usd/transactions',
        query: {'limit': 2},
      );
      final items1 = (page1.data['items'] as List).cast<Map<String, dynamic>>();
      expect(items1.map((t) => t['amount_minor']), [500, 400]);
      final cursor = page1.data['next_cursor'] as String;

      final page2 = await c.send(
        'GET',
        '/v1/wallet/accounts/acc_alice_usd/transactions',
        query: {'limit': 2, 'cursor': cursor},
      );
      final items2 = (page2.data['items'] as List).cast<Map<String, dynamic>>();
      expect(items2.map((t) => t['amount_minor']), [300, 200]);
    });

    test('cards can be frozen and unfrozen', () async {
      final frozen = await c.send('POST', '/v1/cards/card_alice_1/freeze');
      expect(frozen.data['frozen'], isTrue);
      final unfrozen = await c.send('POST', '/v1/cards/card_alice_1/unfreeze');
      expect(unfrozen.data['frozen'], isFalse);
      expect(frozen.data['masked'], isNot(contains(RegExp(r'\d{12}'))));
    });

    test('home greets the signed-in user', () async {
      final r = await c.send('GET', '/v1/home');
      expect(r.status, 200);
      expect(r.data['greeting'], contains('Alice'));
      expect(r.data['unread_notifications_count'], 0);
    });

    test('app settings come as a key/value list', () async {
      final r = await c.send('GET', '/v1/setting/app_settings');
      expect(r.status, 200);
      final keys = (r.body['data'] as List).map((e) => (e as Map)['key']);
      expect(keys, containsAll(<String>['cloud_front_url', 'number_file_attach']));
    });

    test('promotions are SDUI and vary by user for the experiment', () async {
      final a = await c.send('GET', '/v1/promotions');
      expect((a.data['layout'] as Map<String, dynamic>)['type'], 'column');
      final variantAlice = (a.data['experiment'] as Map<String, dynamic>)['variant'];
      final bob = TestClient(server);
      await bob.login('bob@example.com');
      final b = await bob.send('GET', '/v1/promotions');
      expect((b.data['experiment'] as Map<String, dynamic>)['variant'], isNot(variantAlice));
      await bob.close();
    });
  });

  group('server-side idempotency', () {
    setUp(() async => c.login('alice@example.com'));

    test('the same key executes once and replays the stored response', () async {
      final first = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 1000,
        key: 'dup-1',
      );
      final second = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 1000,
        key: 'dup-1',
      );
      expect(first.status, 201);
      expect(second.status, 201);
      expect(second.data['id'], first.data['id']);
      expect(second.headers['idempotent-replayed'], 'true');
      final state = await c.state();
      expect(state['txn_count'], 1);
      expect(balanceOf(state, 'acc_alice_usd'), 100000 - 1000);
    });

    test('reusing a key for a different request is 422', () async {
      await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 1000,
        key: 'reuse',
      );
      final r = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 2000,
        key: 'reuse',
      );
      expect(r.status, 422);
      expect(r.errorCode, Codes.idempotencyKeyReuse);
      expect((await c.state())['txn_count'], 1);
    });

    test('a missing idempotency key is 400', () async {
      final r = await c.send('POST', '/v1/transfers', body: {
        'from_account_id': 'acc_alice_usd',
        'to_account_id': 'acc_bob_usd',
        'amount_minor': 1,
      });
      expect(r.status, 400);
    });

    test('a deterministic rejection is stored and replayed identically', () async {
      final first = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 999999999,
        key: 'rej',
      );
      final second = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 999999999,
        key: 'rej',
      );
      expect(first.status, 422);
      expect(second.status, 422);
      expect(second.headers['idempotent-replayed'], 'true');
    });

    test('a concurrent duplicate while the first is in flight gets 409', () async {
      await c.chaos({'processing_delay_ms': 300});
      final a = c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 700,
        key: 'race',
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final b = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 700,
        key: 'race',
      );
      expect(b.status, 409);
      expect(b.errorCode, Codes.idempotencyInProgress);
      expect(b.headers['retry-after'], '1');
      expect((await a).status, 201);
      expect((await c.state())['txn_count'], 1);
    });

    test('keys are scoped per user', () async {
      final bob = TestClient(server);
      await bob.login('bob@example.com');
      final a = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 100,
        key: 'shared-key',
      );
      final b = await bob.transfer(
        from: 'acc_bob_usd',
        to: 'acc_alice_usd',
        amountMinor: 100,
        key: 'shared-key',
      );
      expect(a.status, 201);
      expect(b.status, 201);
      expect((await c.state())['txn_count'], 2);
      await bob.close();
    });
  });

  group('telemetry', () {
    test('analytics events are counted and kept, the last 50', () async {
      for (var i = 0; i < 52; i++) {
        final r = await c.send('POST', '/__telemetry',
            body: {'name': 'e$i', 'parameters': {'n': i}}, signed: false, authorized: false);
        expect(r.status, 200);
      }
      final stats = await c.send('GET', '/__stats', signed: false, authorized: false);
      expect(stats.data['analytics_events'], 52);
      final events = (await c.send('GET', '/__telemetry', signed: false, authorized: false)).data['events'] as List;
      expect(events, hasLength(50));
      expect((events.last as Map)['name'], 'e51');
      expect(
        (await c.send('POST', '/__telemetry', body: <String, dynamic>{}, signed: false, authorized: false)).status,
        400,
      );
    });
  });

  group('chaos controls', () {
    setUp(() async => c.login('alice@example.com'));

    test('min_app_version answers 426 to older apps until switched off', () async {
      await c.chaos({'min_app_version': '2.0.0'});
      final old = await c.send('GET', '/v1/wallet/accounts', headers: {'X-App-Version': '1.9.3'});
      expect(old.status, 426);
      expect((old.body['error'] as Map)['code'], Codes.upgradeRequired);
      final current = await c.send('GET', '/v1/wallet/accounts', headers: {'X-App-Version': '2.0.0+7'});
      expect(current.status, 200);
      await c.chaos({'reset': true});
      expect(
        (await c.send('GET', '/v1/wallet/accounts', headers: {'X-App-Version': '1.9.3'})).status,
        200,
      );
    });

    test('revoke_sessions ends every session: access and refresh tokens stop working', () async {
      await c.chaos({'revoke_sessions': true});
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 401);
      expect((await c.refresh()).status, 401, reason: 'the app has to sign in again');
      await c.login('alice@example.com');
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200, reason: 'a new session works');
    });

    test('fail_next returns the configured status N times then recovers', () async {
      await c.chaos({'fail_next': 2, 'fail_status': 503});
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 503);
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 503);
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
    });

    test('close_next drops the connection before processing (nothing committed)', () async {
      await c.chaos({'close_next': 1});
      await expectLater(
        c.transfer(
          from: 'acc_alice_usd',
          to: 'acc_bob_usd',
          amountMinor: 100,
          key: 'close-1',
        ),
        throwsA(isA<Exception>()),
      );
      expect((await c.state())['txn_count'], 0);
    });

    test('drop_after_commit commits, cuts the connection, and a retry replays', () async {
      await c.chaos({'drop_after_commit_next': 1});
      await expectLater(
        c.transfer(
          from: 'acc_alice_usd',
          to: 'acc_bob_usd',
          amountMinor: 4200,
          key: 'drop-1',
        ),
        throwsA(isA<Exception>()),
      );
      // The client never saw a response, but the money moved exactly once.
      expect((await c.state())['txn_count'], 1);

      final retry = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 4200,
        key: 'drop-1',
      );
      expect(retry.status, 201);
      expect(retry.headers['idempotent-replayed'], 'true');
      final state = await c.state();
      expect(state['txn_count'], 1);
      expect(balanceOf(state, 'acc_alice_usd'), 100000 - 4200);
    });

    test('reject_path_prefix returns a permanent business rejection', () async {
      await c.chaos({'reject_path_prefix': '/v1/transfers', 'reject_status': 422});
      final r = await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 100,
        key: 'rej-1',
      );
      expect(r.status, 422);
      expect((await c.state())['txn_count'], 0);
    });

    test('clock skew: server clock ahead makes the client timestamp stale until it syncs', () async {
      await c.chaos({'clock_skew_ms': 10 * 60 * 1000});
      final stale = await c.send('GET', '/v1/wallet/accounts');
      expect(stale.status, 401);
      expect(stale.errorCode, Codes.badTimestamp);

      // The Date header exposes the server clock; a client that applies the
      // offset then succeeds.
      final serverNow = HttpDate.parse(stale.headers['date']!);
      c.clockOffset = serverNow.difference(DateTime.now());
      // By the server's clock the token issued before the jump has run out.
      await c.login('alice@example.com');
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
    });

    test('fail_rate is reproducible for a given seed', () async {
      Future<List<int>> run() async {
        await c.reset();
        await c.login('alice@example.com');
        await c.chaos({'fail_rate': 0.5});
        final out = <int>[];
        for (var i = 0; i < 20; i++) {
          out.add((await c.send('GET', '/v1/wallet/accounts')).status);
        }
        return out;
      }

      final a = await run();
      final b = await run();
      expect(a, b);
      expect(a.toSet(), containsAll(<int>[200, 503]));
    });

    test('control endpoints are not subject to chaos', () async {
      await c.chaos({'fail_next': 100, 'close_next': 100, 'latency_ms': 1});
      final s = await c.stats();
      expect(s['requests'], isA<int>());
    });

    test('reset restores seed data, tokens and chaos', () async {
      await c.transfer(
        from: 'acc_alice_usd',
        to: 'acc_bob_usd',
        amountMinor: 100,
        key: 'r1',
      );
      await c.chaos({'fail_next': 5});
      await c.reset();
      final state = await c.state();
      expect(state['txn_count'], 0);
      expect(balanceOf(state, 'acc_alice_usd'), 100000);
      expect((await c.login('alice@example.com')).status, 200);
      expect((await c.send('GET', '/v1/wallet/accounts')).status, 200);
    });
  });
}
