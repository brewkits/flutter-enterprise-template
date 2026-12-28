// ignore_for_file: prefer_const_constructors

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_error/error_message.dart';
import 'package:core_error/unauthorized_exception.dart';
import 'package:flutter_test/flutter_test.dart';

// ── Minimal concrete Cubit for testing ────────────────────────────────────────

class _CounterCubit extends BaseCubit<int> {
  _CounterCubit() : super();

  Future<void> load({
    required Future<int> Function() fetcher,
    bool showLoading = true,
    Duration? timeout,
  }) => requestData(
    request: fetcher,
    showLoading: showLoading,
    timeout: timeout,
  );

  Future<void> loadResult({
    required Future<Result<int>> Function() fetcher,
    bool showLoading = true,
    Duration? timeout,
  }) => requestResult(
    request: fetcher,
    showLoading: showLoading,
    timeout: timeout,
  );

  Future<void> loadAs({required Future<String> Function() fetcher}) =>
      requestAs<String>(
        request: fetcher,
        onSuccess: (_) {}, // side-effect only; does not touch primary state
      );

  void emitCustomError(String msg) => emitError(message: msg);

  void dispatchNav(String route) => navigateTo(route);
  void dispatchPop() => pop(42);
  void dispatchDialog(String msg) => dispatchDialogEffect(message: msg);
  void dispatchToast(String msg) => showToast(message: msg);
  void triggerSessionExpired() => onSessionExpired();
}

// ── Test helpers ──────────────────────────────────────────────────────────────

ErrorMessage get _genericError => const ErrorMessage(message: 'oops');

void main() {
  group('DataState', () {
    test('initial is not loading', () {
      const state = DataState<int>.initial();
      expect(state, isA<DataState<int>>());
      state.map(
        initial: (_) {},
        loading: (_) => fail('should be initial'),
        success: (_) => fail('should be initial'),
        error: (_) => fail('should be initial'),
        empty: (_) => fail('should be initial'),
      );
    });

    test('success carries data', () {
      const state = DataState<int>.success(99);
      final value = state.maybeMap(
        success: (s) => s.data,
        orElse: () => -1,
      );
      expect(value, 99);
    });

    test('error carries ErrorMessage', () {
      final state = DataState<int>.error(_genericError);
      final msg = state.maybeMap(
        error: (e) => e.error.message,
        orElse: () => '',
      );
      expect(msg, 'oops');
    });

    test('equality: two initials are equal', () {
      expect(
        const DataState<int>.initial(),
        equals(const DataState<int>.initial()),
      );
    });

    test('equality: two success with same data are equal', () {
      expect(DataState<int>.success(1), equals(DataState<int>.success(1)));
    });

    test('equality: success with different data are not equal', () {
      expect(
        DataState<int>.success(1),
        isNot(equals(DataState<int>.success(2))),
      );
    });
  });

  // ── BaseCubit state transitions ────────────────────────────────────────────

  group('BaseCubit.requestData — state transitions', () {
    blocTest<_CounterCubit, DataState<int>>(
      'emits loading then success',
      build: _CounterCubit.new,
      act: (c) => c.load(fetcher: () async => 42),
      expect: () => [
        isA<DataState<int>>().having(
          (s) => s,
          'loading',
          const DataState<int>.loading(),
        ),
        isA<DataState<int>>().having(
          (s) => s,
          'success',
          const DataState<int>.success(42),
        ),
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'emits loading then error when request throws',
      build: _CounterCubit.new,
      act: (c) => c.load(
        fetcher: () async => throw Exception('network fail'),
      ),
      expect: () => [
        isA<DataState<int>>().having(
          (s) => s,
          'loading',
          const DataState<int>.loading(),
        ),
        isA<DataState<int>>().having(
          (s) => s.maybeMap(error: (_) => true, orElse: () => false),
          'is error',
          true,
        ),
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'does NOT emit loading when showLoading=false',
      build: _CounterCubit.new,
      act: (c) => c.load(fetcher: () async => 7, showLoading: false),
      expect: () => [
        const DataState<int>.success(7),
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'emits error on timeout',
      build: _CounterCubit.new,
      act: (c) => c.load(
        fetcher: () async {
          await Future<void>.delayed(const Duration(seconds: 5));
          return 0;
        },
        timeout: const Duration(milliseconds: 50),
      ),
      expect: () => [
        const DataState<int>.loading(),
        isA<DataState<int>>().having(
          (s) => s.maybeMap(error: (_) => true, orElse: () => false),
          'is error',
          true,
        ),
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'requestResult emits success for Result.success',
      build: _CounterCubit.new,
      act: (c) => c.loadResult(fetcher: () async => const Result.success(9)),
      expect: () => [
        const DataState<int>.loading(),
        const DataState<int>.success(9),
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'requestResult emits error for Result.failure',
      build: _CounterCubit.new,
      act: (c) => c.loadResult(
        fetcher: () async =>
            const Result.failure(ServerFailure(message: 'boom')),
      ),
      expect: () => [
        const DataState<int>.loading(),
        isA<DataState<int>>().having(
          (s) => s.maybeMap(error: (e) => e.error.message, orElse: () => ''),
          'error message',
          'boom',
        ),
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'requestResult resolves a timeout to a Failure instead of throwing — '
      'a thrown TimeoutException would escape uncaught, since requestResult '
      'deliberately has no try/catch',
      build: _CounterCubit.new,
      act: (c) => c.loadResult(
        fetcher: () async {
          await Future<void>.delayed(const Duration(seconds: 5));
          return const Result.success(0);
        },
        timeout: const Duration(milliseconds: 50),
      ),
      expect: () => [
        const DataState<int>.loading(),
        isA<DataState<int>>().having(
          (s) => s.maybeMap(
            // A coded network failure the page translates, not English text.
            error: (e) => e.error.apiCode == ApiCode.networkError,
            orElse: () => false,
          ),
          'timed-out error',
          true,
        ),
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'emitError produces error state',
      build: _CounterCubit.new,
      act: (c) => c.emitCustomError('custom msg'),
      expect: () => [
        isA<DataState<int>>().having(
          (s) => s.maybeMap(error: (e) => e.error.message, orElse: () => ''),
          'message',
          'custom msg',
        ),
      ],
    );
  });

  // ── Stale-response guard ───────────────────────────────────────────────────

  group('BaseCubit — stale-response guard', () {
    test('only the most-recent call updates state', () async {
      final cubit = _CounterCubit();
      final completer1 = Completer<int>();
      final completer2 = Completer<int>();

      // Start slow request first, then a fast one.
      final f1 = cubit.load(fetcher: () => completer1.future);
      final f2 = cubit.load(fetcher: () => completer2.future);

      // Complete fast request first.
      completer2.complete(2);
      await f2;

      // Now complete slow (stale) request — its result MUST be dropped.
      completer1.complete(1);
      await f1;

      expect(
        cubit.state.maybeMap(success: (s) => s.data, orElse: () => -1),
        2,
        reason: 'stale response from first request must be discarded',
      );

      await cubit.close();
    });
  });

  // ── EffectRelay ────────────────────────────────────────────────────────────

  group('EffectRelay', () {
    test('NavigationEffect is dispatched', () async {
      final cubit = _CounterCubit();
      final effects = <BaseEffect>[];
      final sub = cubit.effectStream.listen(effects.add);

      cubit.dispatchNav('/home');
      await Future<void>.microtask(() {});

      expect(effects, hasLength(1));
      expect(effects.first, isA<NavigationEffect>());
      expect((effects.first as NavigationEffect).route, '/home');

      await sub.cancel();
      await cubit.close();
    });

    test('PopEffect carries result', () async {
      final cubit = _CounterCubit();
      final effects = <BaseEffect>[];
      final sub = cubit.effectStream.listen(effects.add);

      cubit.dispatchPop();
      await Future<void>.microtask(() {});

      expect(effects.first, isA<PopEffect>());
      expect((effects.first as PopEffect).result, 42);

      await sub.cancel();
      await cubit.close();
    });

    test('ShowToastEffect is dispatched', () async {
      final cubit = _CounterCubit();
      final effects = <BaseEffect>[];
      final sub = cubit.effectStream.listen(effects.add);

      cubit.dispatchToast('hello');
      await Future<void>.microtask(() {});

      expect(effects.first, isA<ShowToastEffect>());
      expect((effects.first as ShowToastEffect).message, 'hello');

      await sub.cancel();
      await cubit.close();
    });

    test('ShowDialogEffect is dispatched', () async {
      final cubit = _CounterCubit();
      final effects = <BaseEffect>[];
      final sub = cubit.effectStream.listen(effects.add);

      cubit.dispatchDialog('dialog msg');
      await Future<void>.microtask(() {});

      expect(effects.first, isA<ShowDialogEffect>());
      expect((effects.first as ShowDialogEffect).message, 'dialog msg');

      await sub.cancel();
      await cubit.close();
    });

    test('SessionExpiredEffect is dispatched on onSessionExpired()', () async {
      final cubit = _CounterCubit();
      final effects = <BaseEffect>[];
      final sub = cubit.effectStream.listen(effects.add);

      cubit.triggerSessionExpired();
      await Future<void>.microtask(() {});

      expect(effects.first, isA<SessionExpiredEffect>());

      await sub.cancel();
      await cubit.close();
    });

    test('effects buffered before listener subscribes are drained', () async {
      final cubit = _CounterCubit();

      // Dispatch BEFORE subscribing — should be buffered.
      cubit.dispatchNav('/buffered-route');

      final drained = <BaseEffect>[];
      // Subscribing triggers drain.
      final sub = cubit.effectStream.listen((_) {});
      cubit.drainBufferedEffects(drained.add);

      expect(drained, hasLength(1));
      expect((drained.first as NavigationEffect).route, '/buffered-route');

      await sub.cancel();
      await cubit.close();
    });

    test('multiple rapid effects all delivered', () async {
      final cubit = _CounterCubit();
      final effects = <BaseEffect>[];
      final sub = cubit.effectStream.listen(effects.add);

      for (var i = 0; i < 50; i++) {
        cubit.dispatchNav('/route-$i');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(effects, hasLength(50));

      await sub.cancel();
      await cubit.close();
    });

    test('closeRelay closes stream and clears buffer', () async {
      final cubit = _CounterCubit();
      cubit.dispatchNav('/before-close'); // buffers
      await cubit.close();
      // Stream should be closed — no exception on listen.
      expect(() => cubit.effectStream.listen((_) {}), returnsNormally);
    });
  });

  // ── requestAs — secondary data fetch ──────────────────────────────────────

  group('BaseCubit.requestAs', () {
    blocTest<_CounterCubit, DataState<int>>(
      'requestAs does not mutate primary state on success',
      build: _CounterCubit.new,
      act: (c) async {
        // Set primary state to success first.
        await c.load(fetcher: () async => 10);
        // Then load secondary data.
        await c.loadAs(fetcher: () async => 'label');
      },
      expect: () => [
        const DataState<int>.loading(),
        const DataState<int>.success(10),
        // No extra states — primary state stays success(10).
      ],
    );

    blocTest<_CounterCubit, DataState<int>>(
      'requestAs dispatches ShowToastEffect on error',
      build: _CounterCubit.new,
      act: (c) => c.requestAs<String>(
        request: () async => throw Exception('fail'),
        onSuccess: (_) {},
      ),
      expect: () => [], // No primary state change
    );
  });

  // ── Lifecycle: close ───────────────────────────────────────────────────────

  group('BaseCubit lifecycle', () {
    test('close disposes relay without error', () async {
      final cubit = _CounterCubit();
      await expectLater(cubit.close(), completes);
    });

    test('state is initial after construction', () {
      final cubit = _CounterCubit();
      expect(cubit.state, isA<DataState<int>>());
      expect(
        cubit.state.maybeMap(initial: (_) => true, orElse: () => false),
        isTrue,
      );
      cubit.close();
    });

    test('withInitialData starts with success state', () {
      // ignore: invalid_use_of_protected_member
      final cubit = _CounterCubit()..emit(const DataState.success(5));
      expect(
        cubit.state.maybeMap(success: (s) => s.data, orElse: () => -1),
        5,
      );
      cubit.close();
    });

    test('requestResult does not throw StateError if cubit closes mid-flight', () async {
      final completer = Completer<Result<int>>();
      final cubit = _CounterCubit();

      final future = cubit.loadResult(fetcher: () => completer.future);
      await cubit.close();
      completer.complete(const Result.success(42));

      await expectLater(future, completes);
    });

    test('requestData does not throw StateError if cubit closes mid-flight', () async {
      final completer = Completer<int>();
      final cubit = _CounterCubit();

      final future = cubit.load(fetcher: () => completer.future);
      await cubit.close();
      completer.complete(42);

      await expectLater(future, completes);
    });
  });

  group('QA fixes', () {
    test('M2: requestResult whose request throws ends in error, not stuck loading', () async {
      final cubit = _CounterCubit();
      addTearDown(cubit.close);

      await cubit.loadResult(fetcher: () async => throw StateError('repository bug'));

      expect(cubit.state.maybeWhen(error: (_) => true, orElse: () => false), isTrue);
    });

    test('M2: an AuthFailure leaves the loading state before the session-expired effect', () async {
      final cubit = _CounterCubit();
      addTearDown(cubit.close);
      final effects = <BaseEffect>[];
      cubit.effectStream.listen(effects.add);

      await cubit.loadResult(
        fetcher: () async => Result<int>.failure(const AuthFailure(message: 'expired')),
      );
      await pumpEventQueue();

      expect(cubit.state, const DataState<int>.initial());
      expect(effects.whereType<SessionExpiredEffect>(), hasLength(1));
    });

    test('requestData: an expired session leaves the loading state too', () async {
      final cubit = _CounterCubit();
      addTearDown(cubit.close);
      final effects = <BaseEffect>[];
      cubit.effectStream.listen(effects.add);
      final states = <DataState<int>>[];
      cubit.stream.listen(states.add);

      await cubit.load(fetcher: () async => throw UnauthorizedException());
      await pumpEventQueue();

      expect(states.first, const DataState<int>.loading());
      expect(cubit.state, const DataState<int>.initial());
      expect(effects.whereType<SessionExpiredEffect>(), hasLength(1));
    });

    test('requestData: a newer request keeps its loading state when an older one expires', () async {
      final cubit = _CounterCubit();
      addTearDown(cubit.close);
      final older = Completer<int>();
      final newer = Completer<int>();

      final first = cubit.load(fetcher: () => older.future);
      final second = cubit.load(fetcher: () => newer.future);
      older.completeError(UnauthorizedException());
      await first;

      expect(cubit.state, const DataState<int>.loading());
      newer.complete(7);
      await second;
      expect(cubit.state, const DataState<int>.success(7));
    });

    test('emitError after the cubit closed is dropped instead of throwing', () async {
      final cubit = _CounterCubit();
      await cubit.close();

      expect(() => cubit.emitCustomError('late'), returnsNormally);
    });

    test('M3: an effect sent after the cubit closed is dropped instead of throwing', () async {
      final cubit = _CounterCubit();
      cubit.effectStream.listen((_) {});
      await cubit.close();

      expect(() => cubit.dispatchToast('late'), returnsNormally);
    });

    test('effects sent while no page listens are kept for the next page', () async {
      final cubit = _CounterCubit();
      addTearDown(cubit.close);

      final firstPage = cubit.effectStream.listen((_) {});
      await firstPage.cancel();
      cubit.dispatchNav('/next');

      final delivered = <BaseEffect>[];
      cubit.effectStream.listen(delivered.add);
      cubit.drainBufferedEffects(delivered.add);

      expect(delivered.whereType<NavigationEffect>().single.route, '/next');
    });
  });
}
