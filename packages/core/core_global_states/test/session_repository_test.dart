import 'dart:async';

import 'package:core_global_states/session_repository.dart';
import 'package:core_global_states/token_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TokenCache tokenCache;
  late SessionRepository repository;

  setUp(() {
    tokenCache = TokenCache()..set('access');
    repository = SessionRepository(tokenCache);
  });

  test('invalidate runs every session-end cleanup and reports logged out', () async {
    final ran = <String>[];
    repository
      ..onSessionEnd(() async => ran.add('stored tokens'))
      ..onSessionEnd(() async => ran.add('api cache'));
    final statuses = <AuthenticationStatus>[];
    final sub = repository.status.listen(statuses.add);
    addTearDown(sub.cancel);

    repository.invalidate();
    await repository.sessionEndSettled;

    expect(tokenCache.accessToken, isNull);
    expect(ran, ['stored tokens', 'api cache']);
    expect(statuses, [AuthenticationStatus.unauthenticated]);
  });

  test('one failing cleanup does not stop the others', () async {
    var cacheCleared = false;
    repository
      ..onSessionEnd(() async => throw StateError('keystore locked'))
      ..onSessionEnd(() async => cacheCleared = true);

    repository.invalidate();
    await repository.sessionEndSettled;

    expect(cacheCleared, isTrue);
  });

  test('a session started before the cleanup ran keeps its data', () async {
    final storageCleared = Completer<void>();
    var cacheCleared = false;
    repository
      ..onSessionEnd(() => storageCleared.future)
      ..onSessionEnd(() async => cacheCleared = true);

    repository.invalidate();
    tokenCache.set('next_account'); // the next login
    storageCleared.complete();
    await repository.sessionEndSettled;

    expect(cacheCleared, isFalse);
  });

  test('two session ends run their cleanups one after the other', () async {
    var running = 0;
    var overlapped = false;
    repository.onSessionEnd(() async {
      running++;
      if (running > 1) overlapped = true;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      running--;
    });

    repository
      ..invalidate()
      ..invalidate();
    await repository.sessionEndSettled;

    expect(overlapped, isFalse);
  });
}
