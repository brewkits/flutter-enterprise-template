import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_auth/presentation/cubit/login_cubit.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ─── Mocks ────────────────────────────────────────────────────────────────────

class MockAuthRepository extends Mock implements IAuthRepository {}

class MockAuthenticationCubit extends Mock implements AuthenticationCubit {}

class MockDeviceRepository extends Mock implements DeviceRepository {}

class MockBiometricService extends Mock implements IBiometricService {}

class MockFeatureToggleService extends Mock implements IFeatureToggleService {}

class MockAppIntegrityService extends Mock implements IAppIntegrityService {}

// ─── Helpers ─────────────────────────────────────────────────────────────────

User _makeUser({
  int id = 1,
  String email = 'test@test.com',
  String name = 'Test User',
}) => User(id: id, email: email, name: name);

LoginCubit _makeCubit({
  required MockAuthRepository auth,
  required MockAuthenticationCubit authCubit,
  required MockDeviceRepository device,
  required MockBiometricService biometric,
  required MockFeatureToggleService featureToggle,
  required MockAppIntegrityService appIntegrity,
}) =>
    LoginCubit(auth, authCubit, device, biometric, featureToggle, appIntegrity);

// ─── Tests ────────────────────────────────────────────────────────────────────

void main() {
  late MockAuthRepository mockAuthRepository;
  late MockAuthenticationCubit mockAuthenticationCubit;
  late MockDeviceRepository mockDeviceRepository;
  late MockBiometricService mockBiometricService;
  late MockFeatureToggleService mockFeatureToggleService;
  late MockAppIntegrityService mockAppIntegrityService;

  setUpAll(() {
    registerFallbackValue(
      const CoreUser(id: 1, email: 'test@example.com', name: 'Test'),
    );
    registerFallbackValue(FeatureFlag.enableBiometricLogin);
    registerFallbackValue(const BiometricEnrollment(id: '', accountId: ''));
  });

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    mockAuthenticationCubit = MockAuthenticationCubit();
    mockDeviceRepository = MockDeviceRepository();
    mockBiometricService = MockBiometricService();
    mockFeatureToggleService = MockFeatureToggleService();
    mockAppIntegrityService = MockAppIntegrityService();

    when(
      () => mockAuthenticationCubit.state,
    ).thenReturn(UnAuthenticationState());
    when(
      () => mockAuthenticationCubit.setAuthenticated(any()),
    ).thenReturn(null);
    when(
      () => mockDeviceRepository.getStoredFCMToken(),
    ).thenAnswer((_) async => 'fcm_token');
    when(
      () => mockDeviceRepository.registerDeviceToken(any()),
    ).thenAnswer((_) async {});
    when(
      () => mockDeviceRepository.unregisterDeviceToken(),
    ).thenAnswer((_) async {});
    when(() => mockFeatureToggleService.isEnabled(any())).thenReturn(false);
    when(
      () => mockAppIntegrityService.isEnvironmentSafe(),
    ).thenAnswer((_) async => true);
    when(
      () => mockAppIntegrityService.performFullIntegrityCheck(),
    ).thenAnswer((_) async => true);
  });

  group('LoginCubit.login —', () {
    test('emits success state when repository succeeds', () async {
      final user = _makeUser();
      when(
        () => mockAuthRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => Result.success(user));

      final cubit = _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      );
      await cubit.login('test@test.com', 'password');

      expect(
        cubit.state.maybeMap(success: (s) => s.data, orElse: () => null),
        user,
      );
      await cubit.close();
    });

    blocTest<LoginCubit, DataState<User>>(
      'emits [loading, success] in correct order',
      build: () => _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      ),
      act: (c) async {
        final user = _makeUser();
        when(
          () => mockAuthRepository.loginAndGetProfile(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => Result.success(user));
        await c.login('test@test.com', 'password');
      },
      expect: () => [
        const DataState<User>.loading(),
        isA<DataState<User>>().having(
          (s) => s.maybeWhen(success: (u) => u.email, orElse: () => null),
          'email',
          'test@test.com',
        ),
      ],
    );

    blocTest<LoginCubit, DataState<User>>(
      'emits [loading, error] on ApiException',
      build: () => _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      ),
      act: (c) async {
        when(
          () => mockAuthRepository.loginAndGetProfile(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer(
          (_) async => const Result.failure(ServerFailure(message: 'Invalid credentials', statusCode: '401')),
        );
        await c.login('bad@test.com', 'wrong');
      },
      expect: () => [
        const DataState<User>.loading(),
        isA<DataState<User>>().having(
          (s) => s.maybeWhen(error: (e) => e.message, orElse: () => null),
          'error message',
          isNotNull,
        ),
      ],
    );

    test('calls setAuthenticated on success', () async {
      final user = _makeUser();
      when(
        () => mockAuthRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => Result.success(user));

      final cubit = _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      );
      await cubit.login('test@test.com', 'password');

      verify(
        () => mockAuthenticationCubit.setAuthenticated(any<CoreUser>()),
      ).called(1);
      await cubit.close();
    });

    test('registers FCM token after successful login', () async {
      final user = _makeUser();
      when(
        () => mockAuthRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => Result.success(user));

      final registered = Completer<void>();
      when(
        () => mockDeviceRepository.registerDeviceToken('fcm_token'),
      ).thenAnswer((_) async {
        registered.complete();
      });

      final cubit = _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      );
      await cubit.login('test@test.com', 'password');
      await registered.future;

      verify(() => mockDeviceRepository.getStoredFCMToken()).called(1);
      verify(
        () => mockDeviceRepository.registerDeviceToken('fcm_token'),
      ).called(1);
      await cubit.close();
    });

    // After a login the router replaces the login page, which closes this
    // (page-scoped) cubit within a frame or two. Registering the device for
    // pushes is app business, not the page's: it used to stop as soon as
    // the cubit closed, so often no push token reached the server.
    test('registers the FCM token even when the login page closes right away', () async {
      final user = _makeUser();
      when(
        () => mockAuthRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => Result.success(user));
      final storedToken = Completer<String?>();
      when(() => mockDeviceRepository.getStoredFCMToken()).thenAnswer((_) => storedToken.future);
      final registered = Completer<void>();
      when(() => mockDeviceRepository.registerDeviceToken('fcm_token')).thenAnswer((_) async {
        registered.complete();
      });
      when(() => mockAuthenticationCubit.state).thenReturn(AuthenticatedState(user: user.toCoreUser()));

      final cubit = _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      );
      await cubit.login('test@test.com', 'password');
      await cubit.close(); // the router moved on to home
      storedToken.complete('fcm_token');

      await registered.future.timeout(const Duration(seconds: 2));
    });

    test('skips FCM registration when stored token is null', () async {
      final user = _makeUser();
      when(
        () => mockAuthRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => Result.success(user));

      final tokenFetched = Completer<void>();
      when(() => mockDeviceRepository.getStoredFCMToken()).thenAnswer((
        _,
      ) async {
        tokenFetched.complete();
        return null;
      });

      final cubit = _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      );
      await cubit.login('test@test.com', 'password');
      await tokenFetched.future;

      verifyNever(() => mockDeviceRepository.registerDeviceToken(any()));
      await cubit.close();
    });

    test(
      'FCM registration failure does not affect login success state',
      () async {
        final user = _makeUser();
        when(
          () => mockAuthRepository.loginAndGetProfile(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => Result.success(user));

        final fcmAttempted = Completer<void>();
        when(() => mockDeviceRepository.registerDeviceToken(any())).thenAnswer(
          (_) async {
            fcmAttempted.complete();
            throw Exception('Push service unavailable');
          },
        );

        final cubit = _makeCubit(
          auth: mockAuthRepository,
          authCubit: mockAuthenticationCubit,
          device: mockDeviceRepository,
          biometric: mockBiometricService,
          featureToggle: mockFeatureToggleService,
          appIntegrity: mockAppIntegrityService,
        );
        await cubit.login('test@test.com', 'password');
        await fcmAttempted.future;

        expect(
          cubit.state.maybeWhen(success: (_) => true, orElse: () => false),
          isTrue,
        );
        await cubit.close();
      },
    );
  });

  group('LoginCubit — Biometric login —', () {
    test('biometricLogin calls repository on success', () async {
      final user = _makeUser();
      when(
        () => mockBiometricService.loadToken(localizedReason: any(named: 'localizedReason')),
      ).thenAnswer((_) async => 'valid_token');
      when(
        () => mockAuthRepository.loginWithBiometricToken(any()),
      ).thenAnswer((_) async => Result.success(user));

      final cubit = _makeCubit(
        auth: mockAuthRepository,
        authCubit: mockAuthenticationCubit,
        device: mockDeviceRepository,
        biometric: mockBiometricService,
        featureToggle: mockFeatureToggleService,
        appIntegrity: mockAppIntegrityService,
      );

      await cubit.biometricLogin();

      verify(
        () => mockAuthRepository.loginWithBiometricToken('valid_token'),
      ).called(1);
      verify(
        () => mockAuthenticationCubit.setAuthenticated(any<CoreUser>()),
      ).called(1);
      await cubit.close();
    });
  });

  group('LoginCubit — security & biometric enrolment —', () {
    LoginCubit build() => _makeCubit(
      auth: mockAuthRepository,
      authCubit: mockAuthenticationCubit,
      device: mockDeviceRepository,
      biometric: mockBiometricService,
      featureToggle: mockFeatureToggleService,
      appIntegrity: mockAppIntegrityService,
    );

    Future<List<BaseEffect>> collectEffects(
      LoginCubit cubit,
      Future<void> Function() action,
    ) async {
      final effects = <BaseEffect>[];
      final sub = cubit.effectStream.listen(effects.add);
      await action();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      return effects;
    }

    test('login blocked by integrity check: no repo call, coded toast', () async {
      when(
        () => mockAppIntegrityService.performFullIntegrityCheck(),
      ).thenAnswer((_) async => false);
      final cubit = build();

      final effects = await collectEffects(
        cubit,
        () => cubit.login('test@test.com', 'password'),
      );

      verifyNever(
        () => mockAuthRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
      final toast = effects.single as ShowToastEffect;
      expect(toast.type, ToastType.error);
      expect(toast.errorData?.apiCode, ApiCode.integrityCheckFailed);
      await cubit.close();
    });

    test('biometricLogin without enrolled token: coded warning toast', () async {
      when(
        () => mockBiometricService.loadToken(localizedReason: any(named: 'localizedReason')),
      ).thenAnswer((_) async => null);
      final cubit = build();

      final effects = await collectEffects(cubit, cubit.biometricLogin);

      verifyNever(() => mockAuthRepository.loginWithBiometricToken(any()));
      final toast = effects.single as ShowToastEffect;
      expect(toast.type, ToastType.warning);
      expect(toast.errorData?.apiCode, ApiCode.biometricNotSetUp);
      await cubit.close();
    });

    test('biometricLogin forwards the prompt reason; a cancelled prompt says nothing', () async {
      when(
        () => mockBiometricService.loadToken(localizedReason: any(named: 'localizedReason')),
      ).thenThrow(const BiometricCancelledException());
      final cubit = build();

      final effects = await collectEffects(
        cubit,
        () => cubit.biometricLogin(localizedReason: 'Xác thực để đăng nhập'),
      );

      expect(effects, isEmpty);
      verify(
        () => mockBiometricService.loadToken(localizedReason: 'Xác thực để đăng nhập'),
      ).called(1);
      verifyNever(() => mockAuthRepository.loginWithBiometricToken(any()));
      await cubit.close();
    });

    test('a login never turns biometric login on by itself',
        () async {
      when(() => mockFeatureToggleService.isEnabled(any())).thenReturn(true);
      when(
        () => mockAuthRepository.loginAndGetProfile(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => Result.success(_makeUser()));
      final cubit = build();

      await cubit.login('test@test.com', 'password');

      verifyNever(() => mockBiometricService.saveToken(any(), enrollment: any(named: 'enrollment')));
      await cubit.close();
    });
  });

  group('LoginCubit — FCM race conditions —', () {
    test(
      'logout during FCM registration → unregisterDeviceToken called',
      () async {
        final user = _makeUser();
        when(
          () => mockAuthRepository.loginAndGetProfile(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer((_) async => Result.success(user));

        final tokenCompleter = Completer<String?>();
        when(
          () => mockDeviceRepository.getStoredFCMToken(),
        ).thenAnswer((_) => tokenCompleter.future);

        final unregistered = Completer<void>();
        when(
          () => mockDeviceRepository.unregisterDeviceToken(),
        ).thenAnswer((_) async => unregistered.complete());

        when(
          () => mockAuthenticationCubit.state,
        ).thenReturn(UnAuthenticationState());

        final cubit = _makeCubit(
          auth: mockAuthRepository,
          authCubit: mockAuthenticationCubit,
          device: mockDeviceRepository,
          biometric: mockBiometricService,
          featureToggle: mockFeatureToggleService,
          appIntegrity: mockAppIntegrityService,
        );
        await cubit.login('test@test.com', 'password');
        tokenCompleter.complete('fcm_token');
        await unregistered.future;

        verify(() => mockDeviceRepository.unregisterDeviceToken()).called(1);
        await cubit.close();
      },
    );
  });

  test('a biometric lock-out is shown from its code, not its English message', () async {
    when(
      () => mockBiometricService.loadToken(localizedReason: any(named: 'localizedReason')),
    ).thenThrow(const BiometricLockedOutException('Too many attempts'));
    final cubit = _makeCubit(
      auth: mockAuthRepository,
      authCubit: mockAuthenticationCubit,
      device: mockDeviceRepository,
      biometric: mockBiometricService,
      featureToggle: mockFeatureToggleService,
      appIntegrity: mockAppIntegrityService,
    );
    addTearDown(cubit.close);
    final effects = <BaseEffect>[];
    cubit.effectStream.listen(effects.add);

    await cubit.biometricLogin(localizedReason: 'reason');
    await pumpEventQueue();

    final toast = effects.whereType<ShowToastEffect>().single;
    expect(toast.errorData?.apiCode, ApiCode.biometricLockedOut);
    expect(toast.message, isNot(contains('Too many attempts')));
  });
}
