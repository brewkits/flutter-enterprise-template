import 'dart:async';

import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TokenCache tokenCache;

  setUp(() {
    tokenCache = TokenCache();
  });

  group('TokenCache', () {
    test('initial accessToken is null', () {
      expect(tokenCache.accessToken, isNull);
    });

    test('set updates accessToken', () {
      tokenCache.set('abc123');
      expect(tokenCache.accessToken, 'abc123');
    });

    test('invalidate clears accessToken', () {
      tokenCache.set('abc123');
      tokenCache.invalidate();
      expect(tokenCache.accessToken, isNull);
    });

    test('loadOnce calls loader exactly once', () async {
      var callCount = 0;
      Future<String?> loader() async {
        callCount++;
        return 'loaded_token';
      }

      final result = await tokenCache.loadOnce(loader);
      expect(result, 'loaded_token');
      expect(callCount, 1);
      expect(tokenCache.accessToken, 'loaded_token');
    });

    test('loadOnce returns cached token on second call without re-loading', () async {
      var callCount = 0;
      Future<String?> loader() async {
        callCount++;
        return 'loaded_token';
      }

      await tokenCache.loadOnce(loader);
      final result2 = await tokenCache.loadOnce(loader);
      expect(result2, 'loaded_token');
      expect(callCount, 1);
    });

    test('loadOnce resets completer on exception so retry is possible', () async {
      var callCount = 0;

      // First call: fails
      try {
        await tokenCache.loadOnce(() async {
          callCount++;
          throw Exception('network error');
        });
      } on Exception {
        // expected
      }

      // After failure, completer should be reset
      expect(tokenCache.accessToken, isNull);

      // Second call: succeeds
      final result = await tokenCache.loadOnce(() async {
        callCount++;
        return 'retry_token';
      });

      expect(result, 'retry_token');
      expect(callCount, 2);
    });

    test('set(null) clears the token', () {
      tokenCache.set('abc');
      tokenCache.set(null);
      expect(tokenCache.accessToken, isNull);
    });
  });

  group('TokenCache signing key', () {
    final key = SessionSigningKey(id: 'sk', secret: List<int>.filled(32, 1));

    test('loads once and serves the cached value after', () async {
      var loads = 0;
      Future<SessionSigningKey?> loader() async {
        loads++;
        return key;
      }

      final results = await Future.wait(
        List.generate(5, (_) => tokenCache.loadSigningKeyOnce(loader)),
      );
      expect(results, everyElement(same(key)));
      expect(await tokenCache.loadSigningKeyOnce(loader), same(key));
      expect(loads, 1);
    });

    test('a missing key is cached too (no storage read per request)', () async {
      var loads = 0;
      Future<SessionSigningKey?> loader() async {
        loads++;
        return null;
      }

      expect(await tokenCache.loadSigningKeyOnce(loader), isNull);
      expect(await tokenCache.loadSigningKeyOnce(loader), isNull);
      expect(loads, 1);
    });

    test('a failed load is not cached', () async {
      var fail = true;
      Future<SessionSigningKey?> loader() async {
        if (fail) throw StateError('locked');
        return key;
      }

      await expectLater(
        tokenCache.loadSigningKeyOnce(loader),
        throwsStateError,
      );
      fail = false;
      expect(await tokenCache.loadSigningKeyOnce(loader), same(key));
    });

    test('setSigningKey replaces it and invalidate forgets it', () async {
      tokenCache.setSigningKey(key);
      expect(
        await tokenCache.loadSigningKeyOnce(() async => fail('no load')),
        same(key),
      );
      tokenCache.invalidate();
      expect(await tokenCache.loadSigningKeyOnce(() async => null), isNull);
    });
  });

  group('TokenCache after the session ends', () {
    test('a load that was in flight when the session ended is not cached', () async {
      final storageRead = Completer<String?>();
      final load = tokenCache.loadOnce(() => storageRead.future);

      tokenCache.invalidate(); // logout, while storage still holds the token
      storageRead.complete('old_account_token');

      expect(await load, isNull);
      expect(tokenCache.accessToken, isNull);
    });

    test('storage is not read again until the next session starts', () async {
      tokenCache
        ..set('old_account_token')
        ..invalidate();

      // Logout has not finished clearing storage yet.
      var reads = 0;
      Future<String?> staleStorage() async {
        reads++;
        return 'old_account_token';
      }

      expect(await tokenCache.loadOnce(staleStorage), isNull);
      expect(tokenCache.accessToken, isNull);
      expect(reads, 0);

      // The next login hands over its own token.
      tokenCache.set('new_account_token');
      expect(await tokenCache.loadOnce(staleStorage), 'new_account_token');
      expect(reads, 0);
    });

    test('the signing key is not reloaded from storage either', () async {
      final key = SessionSigningKey(id: 'old', secret: List<int>.filled(32, 2));
      tokenCache.invalidate();
      expect(await tokenCache.loadSigningKeyOnce(() async => key), isNull);

      tokenCache.set('new_account_token');
      expect(await tokenCache.loadSigningKeyOnce(() async => key), same(key));
    });

    test('a token set while a load is in flight wins over the stale read', () async {
      final storageRead = Completer<String?>();
      final load = tokenCache.loadOnce(() => storageRead.future);

      tokenCache.set('refreshed_token');
      storageRead.complete('stale_token');

      expect(await load, 'refreshed_token');
      expect(tokenCache.accessToken, 'refreshed_token');
    });

    test('sessionEpoch changes when a session ends, not on refresh', () {
      final start = tokenCache.sessionEpoch;
      tokenCache.set('refreshed_token');
      expect(tokenCache.sessionEpoch, start);
      tokenCache.invalidate();
      expect(tokenCache.sessionEpoch, isNot(start));
      expect(tokenCache.isSessionEnded, isTrue);
      tokenCache.set('next_session');
      expect(tokenCache.isSessionEnded, isFalse);
    });

    test('a loader that throws an Error releases every waiter', () async {
      final storageRead = Completer<String?>();
      final first = tokenCache.loadOnce(() => storageRead.future);
      final second = tokenCache.loadOnce(() async => fail('joins the first load'));

      storageRead.completeError(StateError('keystore locked'));

      await expectLater(first, throwsStateError);
      await expectLater(second.timeout(const Duration(seconds: 1)), throwsStateError);
      expect(await tokenCache.loadOnce(() async => 'retry'), 'retry');
    });
  });

  test('sessionStarts fires on a sign-in after a session ended, not on a refresh', () async {
    final cache = TokenCache();
    final starts = <void>[];
    cache.sessionStarts.listen(starts.add);
    cache.set('first');
    cache.set('refreshed');
    await pumpEventQueue();
    expect(starts, isEmpty, reason: 'no session had ended');

    cache.invalidate();
    cache.set('next account');
    cache.set('next account, refreshed');
    await pumpEventQueue();
    expect(starts, hasLength(1));
  });
}
