import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_domain/domain/core_user.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_global_states/session_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockSessionRepository extends Mock implements SessionRepository {}

void main() {
  late MockSessionRepository mockSessionRepo;
  late StreamController<AuthenticationStatus> statusController;

  const testUser = CoreUser(id: 1, name: 'Test User', email: 'test@example.com');

  setUp(() {
    mockSessionRepo = MockSessionRepository();
    statusController = StreamController<AuthenticationStatus>.broadcast();
    when(() => mockSessionRepo.status).thenAnswer(
      (_) => statusController.stream,
    );
  });

  tearDown(() {
    statusController.close();
  });

  group('AuthenticationCubit', () {
    test('initial state is UnAuthenticationState', () {
      final cubit = AuthenticationCubit(mockSessionRepo);
      expect(cubit.state, isA<UnAuthenticationState>());
      cubit.close();
    });

    blocTest<AuthenticationCubit, AuthenticationState>(
      'setAuthenticated emits AuthenticatedState with user',
      build: () => AuthenticationCubit(mockSessionRepo),
      act: (cubit) => cubit.setAuthenticated(testUser),
      expect: () => [
        isA<AuthenticatedState>().having((s) => s.user, 'user', testUser),
      ],
    );

    blocTest<AuthenticationCubit, AuthenticationState>(
      'setUnauthenticated emits UnAuthenticationState',
      build: () => AuthenticationCubit(mockSessionRepo),
      seed: () => const AuthenticatedState(user: testUser),
      act: (cubit) => cubit.setUnauthenticated(),
      expect: () => [isA<UnAuthenticationState>()],
    );

    blocTest<AuthenticationCubit, AuthenticationState>(
      'reacts to SessionRepository unauthenticated status',
      build: () => AuthenticationCubit(mockSessionRepo),
      seed: () => const AuthenticatedState(user: testUser),
      act: (cubit) => statusController.add(AuthenticationStatus.unauthenticated),
      expect: () => [isA<UnAuthenticationState>()],
    );

    blocTest<AuthenticationCubit, AuthenticationState>(
      'does NOT react to authenticated status from SessionRepository',
      build: () => AuthenticationCubit(mockSessionRepo),
      act: (cubit) => statusController.add(AuthenticationStatus.authenticated),
      expect: () => <AuthenticationState>[],
    );
  });
}
