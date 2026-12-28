import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_base_core/domain/entities/core_user.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ─── Mock ─────────────────────────────────────────────────────────────────────

class MockSessionRepository extends Mock implements SessionRepository {
  final StreamController<AuthenticationStatus> _controller =
      StreamController<AuthenticationStatus>.broadcast();

  @override
  Stream<AuthenticationStatus> get status => _controller.stream;

  void emitStatus(AuthenticationStatus s) => _controller.add(s);

  @override
  void updateStatus(AuthenticationStatus s) => _controller.add(s);

  @override
  void invalidate() {
    _controller.add(AuthenticationStatus.unauthenticated);
  }

  void dispose() => _controller.close();
}

// ─── Fixtures ─────────────────────────────────────────────────────────────────

const _testUser = CoreUser(id: 1, name: 'Test User', email: 'test@example.com');

// ─── Tests ────────────────────────────────────────────────────────────────────

void main() {
  late MockSessionRepository sessionRepository;

  setUp(() {
    sessionRepository = MockSessionRepository();
  });

  tearDown(() {
    sessionRepository.dispose();
  });

  group('AuthenticationCubit —', () {
    test('initial state is UnAuthenticationState', () {
      final cubit = AuthenticationCubit(sessionRepository);
      expect(cubit.state, isA<UnAuthenticationState>());
      cubit.close();
    });

    // ── setAuthenticated ────────────────────────────────────────────────────

    blocTest<AuthenticationCubit, AuthenticationState>(
      'setAuthenticated(user) emits AuthenticatedState with correct user',
      build: () => AuthenticationCubit(sessionRepository),
      act: (c) => c.setAuthenticated(_testUser),
      expect: () => [
        isA<AuthenticatedState>().having(
          (s) => s.user,
          'user',
          _testUser,
        ),
      ],
    );

    // ── setUnauthenticated ──────────────────────────────────────────────────

    blocTest<AuthenticationCubit, AuthenticationState>(
      'setUnauthenticated() emits UnAuthenticationState',
      build: () => AuthenticationCubit(sessionRepository),
      seed: () => const AuthenticatedState(user: _testUser),
      act: (c) => c.setUnauthenticated(),
      expect: () => [isA<UnAuthenticationState>()],
    );

    // ── Session stream ──────────────────────────────────────────────────────

    blocTest<AuthenticationCubit, AuthenticationState>(
      'SessionRepository emitting unauthenticated triggers UnAuthenticationState',
      build: () => AuthenticationCubit(sessionRepository),
      seed: () => const AuthenticatedState(user: _testUser),
      act: (_) =>
          sessionRepository.emitStatus(AuthenticationStatus.unauthenticated),
      wait: const Duration(milliseconds: 50),
      expect: () => [isA<UnAuthenticationState>()],
    );

    blocTest<AuthenticationCubit, AuthenticationState>(
      'SessionRepository emitting authenticated does NOT auto-emit AuthenticatedState '
      '(user data required — must call setAuthenticated explicitly)',
      build: () => AuthenticationCubit(sessionRepository),
      act: (_) =>
          sessionRepository.emitStatus(AuthenticationStatus.authenticated),
      wait: const Duration(milliseconds: 50),
      expect: () => <AuthenticationState>[],
    );

    // ── Equatable ───────────────────────────────────────────────────────────

    test('AuthenticatedState with same user is equal', () {
      const a = AuthenticatedState(user: _testUser);
      const b = AuthenticatedState(user: _testUser);
      expect(a, equals(b));
    });

    test('AuthenticatedState with different users is not equal', () {
      const a = AuthenticatedState(user: _testUser);
      const b = AuthenticatedState(
        user: CoreUser(id: 2, name: 'Other', email: 'other@example.com'),
      );
      expect(a, isNot(equals(b)));
    });

    test('UnAuthenticationState instances are equal', () {
      expect(UnAuthenticationState(), equals(UnAuthenticationState()));
    });

    // ── Lifecycle ───────────────────────────────────────────────────────────

    test('close() cancels session subscription without error', () async {
      final cubit = AuthenticationCubit(sessionRepository);
      await cubit.close();
      expect(
        () =>
            sessionRepository.emitStatus(AuthenticationStatus.unauthenticated),
        returnsNormally,
      );
    });
  });
}
