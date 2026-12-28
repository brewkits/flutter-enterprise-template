import 'dart:async';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_base_core/presentation/base/base_cubit.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_test/flutter_test.dart';

class StressCubit extends BaseCubit<String> {
  StressCubit() : super();
}

void main() {
  group('BaseCubit Stress & Concurrency Protection', () {
    late StressCubit cubit;

    setUp(() {
      cubit = StressCubit();
    });

    tearDown(() {
      cubit.close();
    });

    test(
      'should DROP stale responses if multiple requests are made rapidly',
      () async {
        // 1. Request A: takes 300ms
        final requestA = cubit.requestData(
          request: () => Future.delayed(
            const Duration(milliseconds: 300),
            () => 'RESULT_A',
          ),
        );

        // 2. Request B: takes 100ms (Fired 10ms after A)
        await Future.delayed(const Duration(milliseconds: 10));
        final requestB = cubit.requestData(
          request: () => Future.delayed(
            const Duration(milliseconds: 100),
            () => 'RESULT_B',
          ),
        );

        // Wait for both
        await Future.wait([requestA, requestB]);

        // ASSERTION: Only RESULT_B should be emitted because it has a higher generation counter.
        // We check success state via maybeWhen since SuccessState is not a concrete type in Freezed.
        final isSuccess = cubit.state.maybeWhen(
          success: (data) => data == 'RESULT_B',
          orElse: () => false,
        );
        expect(
          isSuccess,
          isTrue,
          reason: 'Only the latest result should be in state',
        );
      },
    );

    blocTest<StressCubit, DataState<String>>(
      'emits correct sequence for rapid calls',
      build: StressCubit.new,
      act: (cubit) async {
        unawaited(
          cubit.requestData(
            request: () =>
                Future.delayed(const Duration(milliseconds: 50), () => 'A'),
          ),
        );
        unawaited(
          cubit.requestData(
            request: () =>
                Future.delayed(const Duration(milliseconds: 10), () => 'B'),
          ),
        );
      },
      wait: const Duration(milliseconds: 100),
      expect: () => [
        // The first call triggers a loading state. The second call also triggers loading,
        // but since Cubit ignores consecutive identical states, it's only emitted once.
        predicate<DataState<String>>(
          (s) => s.maybeWhen(loading: () => true, orElse: () => false),
        ),
        // Only B wins
        predicate<DataState<String>>(
          (s) =>
              s.maybeWhen(success: (data) => data == 'B', orElse: () => false),
        ),
      ],
      verify: (cubit) {
        final data = cubit.state.maybeWhen(
          success: (data) => data,
          orElse: () => '',
        );
        expect(data, isNot('A'), reason: 'A should have been dropped');
      },
    );
  });
}
