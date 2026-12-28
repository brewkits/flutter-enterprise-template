import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/domain/use_cases/get_home_data_use_case.dart';
import 'package:feature_home/presentation/home_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthenticationCubit extends Mock implements AuthenticationCubit {}

class MockGetHomeDataUseCase extends Mock implements GetHomeDataUseCase {}

void main() {
  late MockAuthenticationCubit mockAuthCubit;
  late MockGetHomeDataUseCase mockGetHomeDataUseCase;

  setUp(() {
    mockAuthCubit = MockAuthenticationCubit();
    mockGetHomeDataUseCase = MockGetHomeDataUseCase();
    when(() => mockAuthCubit.state).thenReturn(UnAuthenticationState());
    when(() => mockAuthCubit.stream).thenAnswer(
      (_) => const Stream<AuthenticationState>.empty(),
    );
  });

  group('HomeCubit', () {
    test('initial state is DataState.initial', () {
      final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
      expect(cubit.state, const DataState<HomeModel>.initial());
      cubit.close();
    });

    test('isAuthenticated returns false when unauthenticated', () {
      final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
      expect(cubit.isAuthenticated, isFalse);
      cubit.close();
    });

    test('isAuthenticated returns true when authenticated', () {
      when(() => mockAuthCubit.state).thenReturn(
        const AuthenticatedState(
          user: CoreUser(id: 1, name: 'Test User', email: 'test@example.com'),
        ),
      );
      final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
      expect(cubit.isAuthenticated, isTrue);
      cubit.close();
    });

    blocTest<HomeCubit, DataState<HomeModel>>(
      'fetchHomeData emits loading then success',
      build: () {
        when(() => mockGetHomeDataUseCase()).thenAnswer(
          (_) async => const Result.success(HomeModel(
            greeting: 'Hello',
            unreadNotificationsCount: 1,
          )),
        );
        return HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
      },
      act: (cubit) => cubit.fetchHomeData(),
      expect: () => [
        const DataState<HomeModel>.loading(),
        const DataState<HomeModel>.success(
          HomeModel(greeting: 'Hello', unreadNotificationsCount: 1),
        ),
      ],
    );

    blocTest<HomeCubit, DataState<HomeModel>>(
      'fetchHomeData emits loading then error',
      build: () {
        when(() => mockGetHomeDataUseCase()).thenAnswer(
          (_) async => const Result.failure(UnexpectedFailure(message: 'Fail')),
        );
        return HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
      },
      act: (cubit) => cubit.fetchHomeData(),
      expect: () => [
        const DataState<HomeModel>.loading(),
        isA<DataState<HomeModel>>().having(
          (s) => s.maybeWhen(error: (e) => true, orElse: () => false),
          'is error',
          isTrue,
        ),
      ],
    );

    blocTest<HomeCubit, DataState<HomeModel>>(
      'reset emits DataState.initial',
      build: () => HomeCubit(mockAuthCubit, mockGetHomeDataUseCase),
      act: (cubit) => cubit.reset(),
      expect: () => [const DataState<HomeModel>.initial()],
    );

    // Regression (M10): fetchHomeData returned void, so pull-to-refresh
    // finished immediately while the request was still running.
    group('pull to refresh', () {
      const before = HomeModel(greeting: 'Hello', unreadNotificationsCount: 1);
      const after = HomeModel(greeting: 'Hi again', unreadNotificationsCount: 2);

      test('keeps what is on screen while it loads, then shows the new data', () async {
        final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
        addTearDown(cubit.close);
        when(() => mockGetHomeDataUseCase()).thenAnswer((_) async => const Result.success(before));
        await cubit.fetchHomeData();
        final states = <DataState<HomeModel>>[];
        cubit.stream.listen(states.add);

        when(() => mockGetHomeDataUseCase()).thenAnswer((_) async => const Result.success(after));
        await cubit.refresh();
        await pumpEventQueue();

        expect(states, [const DataState<HomeModel>.success(after)], reason: 'no loading state in between');
      });

      test('a failed refresh keeps the data and reports the error as a toast', () async {
        final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
        addTearDown(cubit.close);
        final effects = <BaseEffect>[];
        cubit.effectStream.listen(effects.add);
        when(() => mockGetHomeDataUseCase()).thenAnswer((_) async => const Result.success(before));
        await cubit.fetchHomeData();

        when(() => mockGetHomeDataUseCase()).thenAnswer((_) async => const Result.failure(NetworkFailure()));
        await cubit.refresh();
        await pumpEventQueue();

        expect(cubit.state, const DataState<HomeModel>.success(before));
        expect(effects.whereType<ShowToastEffect>().single.errorData?.apiCode, ApiCode.networkError);
      });

      test('with nothing shown yet, it loads like the first time', () async {
        final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
        addTearDown(cubit.close);
        final states = <DataState<HomeModel>>[];
        cubit.stream.listen(states.add);
        when(() => mockGetHomeDataUseCase()).thenAnswer((_) async => const Result.success(after));

        await cubit.refresh();
        await pumpEventQueue();

        expect(states, [const DataState<HomeModel>.loading(), const DataState<HomeModel>.success(after)]);
      });
    });

    test('fetchHomeData completes only after the request finishes', () async {
      final gate = Completer<Result<HomeModel>>();
      when(() => mockGetHomeDataUseCase()).thenAnswer((_) => gate.future);
      final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);

      var done = false;
      final future = cubit.fetchHomeData().then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);

      gate.complete(
        const Result.success(
          HomeModel(greeting: 'Hi', unreadNotificationsCount: 0),
        ),
      );
      await future;
      expect(done, isTrue);
      expect(cubit.state, isA<DataState<HomeModel>>());
      await cubit.close();
    });

    test('openRoute navigates to a route registered through a home shortcut', () async {
      final cubit = HomeCubit(mockAuthCubit, mockGetHomeDataUseCase);
      final effects = <BaseEffect>[];
      cubit.effectStream.listen(effects.add);

      cubit.openRoute('/demo/partner');
      await pumpEventQueue();

      expect(effects.whereType<NavigationEffect>().single.route, '/demo/partner');
      await cubit.close();
    });
  });
}
