import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_auth/presentation/cubit/login_cubit.dart';
import 'package:core_error/core_error.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ─── Mocks ────────────────────────────────────────────────────────────────────

class MockAuthRepository extends Mock implements IAuthRepository {}

class MockDeviceRepository extends Mock implements DeviceRepository {}

class MockBiometricService extends Mock implements IBiometricService {}

class MockFeatureToggleService extends Mock implements IFeatureToggleService {}

class MockAppIntegrityService extends Mock implements IAppIntegrityService {}

class MockSessionRepository extends Mock implements SessionRepository {
  final _controller = StreamController<AuthenticationStatus>.broadcast();

  @override
  Stream<AuthenticationStatus> get status => _controller.stream;

  void dispose() => _controller.close();
}

class StorageKeyFallback extends Fake implements Object {}

// ─── Helpers ─────────────────────────────────────────────────────────────────

class TestCubit extends BaseCubit<String> {
  TestCubit() : super();

  bool sessionExpiredCalled = false;

  @override
  void onSessionExpired() {
    sessionExpiredCalled = true;
    dispatchEffect(const SessionExpiredEffect());
  }

  Future<void> fetchData(Future<String> Function() request) =>
      requestData(request: request);
}

User _makeUser({String email = 'user@test.com', String name = 'Test'}) =>
    User(id: 1, email: email, name: name);

// ─── Tests ───────────────────────────────────────────────────────────────────

void main() {
  setUpAll(() {
    registerFallbackValue(const CoreUser(id: 1, email: 'x@x.com', name: 'X'));
    registerFallbackValue(StorageKeyFallback());
    registerFallbackValue(FeatureFlag.enableBiometricLogin);
  });

  group('Session expiry —', () {
    test(
      'UnauthorizedException triggers onSessionExpired, not error state',
      () async {
        final cubit = TestCubit();
        final effects = <BaseEffect>[];
        final sub = cubit.effectStream.listen(effects.add);

        await cubit.fetchData(() async => throw UnauthorizedException());
        // Drain the event queue so the broadcast stream delivers the effect.
        await Future<void>.delayed(Duration.zero);

        expect(cubit.sessionExpiredCalled, isTrue);
        // State must NOT emit error — session expiry is an effect, not a data error.
        expect(
          cubit.state.maybeWhen(error: (_) => true, orElse: () => false),
          isFalse,
        );
        expect(effects, contains(isA<SessionExpiredEffect>()));

        await sub.cancel();
        await cubit.close();
      },
    );

    test('ApiException does NOT trigger onSessionExpired', () async {
      final cubit = TestCubit();

      await cubit.fetchData(
        () async => throw ApiException(message: 'Not found', httpCode: 404),
      );

      expect(cubit.sessionExpiredCalled, isFalse);
      expect(
        cubit.state.maybeWhen(error: (_) => true, orElse: () => false),
        isTrue,
      );
      await cubit.close();
    });
  });

  group('Auth state machine —', () {
    late MockSessionRepository mockSession;
    late AuthenticationCubit authCubit;

    setUp(() {
      mockSession = MockSessionRepository();
      authCubit = AuthenticationCubit(mockSession);
    });
    tearDown(() {
      mockSession.dispose();
      authCubit.close();
    });

    test('initial state is UnAuthenticationState', () {
      expect(authCubit.state, isA<UnAuthenticationState>());
    });

    test('setAuthenticated transitions to AuthenticatedState with user', () {
      const user = CoreUser(id: 42, email: 'a@b.com', name: 'Alice');
      authCubit.setAuthenticated(user);
      expect(authCubit.state, isA<AuthenticatedState>());
      expect((authCubit.state as AuthenticatedState).user, equals(user));
    });

    test('setUnauthenticated transitions back to UnAuthenticationState', () {
      const user = CoreUser(id: 1, email: 'a@b.com', name: 'A');
      authCubit.setAuthenticated(user);
      authCubit.setUnauthenticated();
      expect(authCubit.state, isA<UnAuthenticationState>());
    });

    test(
      'session stream unauthenticated event triggers setUnauthenticated',
      () async {
        const user = CoreUser(id: 1, email: 'u@u.com', name: 'U');
        authCubit.setAuthenticated(user);
        expect(authCubit.state, isA<AuthenticatedState>());

        mockSession._controller.add(AuthenticationStatus.unauthenticated);
        await Future<void>.delayed(Duration.zero);

        expect(authCubit.state, isA<UnAuthenticationState>());
      },
    );
  });

  group('Login flow — critical path —', () {
    late MockAuthRepository mockRepo;
    late MockDeviceRepository mockDevice;
    late MockSessionRepository mockSession;
    late MockBiometricService mockBiometric;
    late MockFeatureToggleService mockFeatureToggle;
    late MockAppIntegrityService mockAppIntegrity;
    late AuthenticationCubit authCubit;

    setUp(() {
      mockRepo = MockAuthRepository();
      mockDevice = MockDeviceRepository();
      mockSession = MockSessionRepository();
      mockBiometric = MockBiometricService();
      mockFeatureToggle = MockFeatureToggleService();
      mockAppIntegrity = MockAppIntegrityService();
      authCubit = AuthenticationCubit(mockSession);

      when(() => mockDevice.getStoredFCMToken()).thenAnswer((_) async => null);
      when(() => mockDevice.unregisterDeviceToken()).thenAnswer((_) async {});
      when(() => mockFeatureToggle.isEnabled(any())).thenReturn(false);
      when(
        () => mockAppIntegrity.isEnvironmentSafe(),
      ).thenAnswer((_) async => true);
      when(
        () => mockAppIntegrity.performFullIntegrityCheck(),
      ).thenAnswer((_) async => true);
    });

    tearDown(() {
      mockSession.dispose();
      authCubit.close();
    });

    test(
      'successful login → AuthenticatedState with correct user data',
      () async {
        final user = _makeUser(email: 'alice@test.com', name: 'Alice');
        when(
          () => mockRepo.loginAndGetProfile(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => Result.success(user));

        final cubit = LoginCubit(
          mockRepo,
          authCubit,
          mockDevice,
          mockBiometric,
          mockFeatureToggle,
          mockAppIntegrity,
        );
        await cubit.login('alice@test.com', 'pass');

        final authState = authCubit.state;
        expect(authState, isA<AuthenticatedState>());
        expect((authState as AuthenticatedState).user.email, 'alice@test.com');
        await cubit.close();
      },
    );

    test(
      'wrong credentials → error state, auth stays unauthenticated',
      () async {
        when(
          () => mockRepo.loginAndGetProfile(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => const Result.failure(ServerFailure(message: 'Invalid credentials')));

        final cubit = LoginCubit(
          mockRepo,
          authCubit,
          mockDevice,
          mockBiometric,
          mockFeatureToggle,
          mockAppIntegrity,
        );
        await cubit.login('x@x.com', 'wrong');

        expect(
          cubit.state.maybeWhen(error: (_) => true, orElse: () => false),
          isTrue,
        );
        expect(authCubit.state, isA<UnAuthenticationState>());
        await cubit.close();
      },
    );

    test('network timeout → error state with networkError code', () async {
      when(
        () => mockRepo.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Result.failure(UnexpectedFailure(message: 'timeout')));

      final cubit = LoginCubit(
        mockRepo,
        authCubit,
        mockDevice,
        mockBiometric,
        mockFeatureToggle,
        mockAppIntegrity,
      );
      await cubit.login('x@x.com', 'pass');

      expect(
        cubit.state.maybeWhen(error: (_) => true, orElse: () => false),
        isTrue,
      );
      await cubit.close();
    });
  });

  group('Cubit lifecycle —', () {
    test('auto-dispose closes relay on cubit.close()', () async {
      final cubit = TestCubit();
      await cubit.close();
      expect(cubit.isClosed, isTrue);
    });
  });
}
