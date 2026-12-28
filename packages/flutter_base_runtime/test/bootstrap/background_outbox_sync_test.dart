import 'package:flutter_base_runtime/bootstrap/background_outbox_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('runHeadlessOutboxSync', () {
    test('sets up the environment, then DI, then processes the outbox', () async {
      final calls = <String>[];

      final result = await runHeadlessOutboxSync(
        configureEnvironment: () => calls.add('environment'),
        setupDependencies: () async => calls.add('di'),
        processOutbox: () async => calls.add('outbox'),
      );

      expect(result, isTrue);
      expect(calls, ['environment', 'di', 'outbox']);
    });

    test('returns false and reports an Error, not only an Exception', () async {
      // The unset environment global throws a StateError, which is an Error.
      final reported = <Object>[];

      final result = await runHeadlessOutboxSync(
        configureEnvironment: () {},
        setupDependencies: () async => throw StateError('environment not set'),
        processOutbox: () async => fail('must not run after a failed setup'),
        reportError: (error, _) => reported.add(error),
      );

      expect(result, isFalse);
      expect(reported.single, isA<StateError>());
    });

    test('returns false when processing the outbox throws', () async {
      final reported = <Object>[];

      final result = await runHeadlessOutboxSync(
        configureEnvironment: () {},
        setupDependencies: () async {},
        processOutbox: () async => throw Exception('server down'),
        reportError: (error, _) => reported.add(error),
      );

      expect(result, isFalse);
      expect(reported.single, isA<Exception>());
    });

    test('a failing error reporter does not escape', () async {
      final result = await runHeadlessOutboxSync(
        configureEnvironment: () => throw StateError('boom'),
        setupDependencies: () async {},
        processOutbox: () async {},
        reportError: (_, _) async => throw Exception('crashlytics unavailable'),
      );

      expect(result, isFalse);
    });
  });
}
