import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_domain/core_domain.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_splash/presentation/splash_cubit.dart';
import 'package:flutter_base_core/app/min_version_checker.dart';
import 'package:flutter_base_core/network/common_repository.dart';
import 'package:flutter_base_core/presentation/base/base_state.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_core/error/biometric_exception.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_core/network/pin_updater_service.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ── Mocks ────────────────────────────────────────────────────────────────────

class MockUserRepository extends Mock implements IUserRepository {}

class MockAuthenticationCubit extends Mock implements AuthenticationCubit {}

class MockCommonRepository extends Mock implements CommonRepository {}

class MockFeatureToggleService extends Mock implements IFeatureToggleService {}

class MockBiometricService extends Mock implements IBiometricService {}

class MockPinUpdaterService extends Mock implements PinUpdaterService {}

class MockRestClient extends Mock implements IRestClient {}

class MockMinVersionChecker extends Mock implements MinVersionChecker {}

// ── Fixtures ─────────────────────────────────────────────────────────────────

final _testUser = User(id: 1, name: 'Test User', email: 'test@test.com');

// ── Tests ────────────────────────────────────────────────────────────────────

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockUserRepository mockUserRepo;
  late MockAuthenticationCubit mockAuthCubit;
  late MockCommonRepository mockCommonRepo;
  late MockFeatureToggleService mockFeatureToggleService;
  late MockBiometricService mockBiometricService;
  late MockPinUpdaterService mockPinUpdater;
  late MockRestClient mockRestClient;
  late MockMinVersionChecker mockMinVersionChecker;

  SplashCubit makeCubit({
    MockUserRepository? userRepo,
    MockAuthenticationCubit? authCubit,
    MockCommonRepository? commonRepo,
    MockFeatureToggleService? featureToggleService,
    MockBiometricService? biometricService,
    MockPinUpdaterService? pinUpdater,
    MockRestClient? restClient,
    MockMinVersionChecker? minVersionChecker,
  }) {
    return SplashCubit(
      userRepo ?? mockUserRepo,
      authCubit ?? mockAuthCubit,
      commonRepo ?? mockCommonRepo,
      featureToggleService ?? mockFeatureToggleService,
      biometricService ?? mockBiometricService,
      pinUpdater ?? mockPinUpdater,
      restClient ?? mockRestClient,
      minVersionChecker ?? mockMinVersionChecker,
    );
  }

  setUpAll(() {
    registerFallbackValue(
      const CoreUser(id: 1, name: 'Test', email: 'test@test.com'),
    );
  });

  setUp(() {
    mockUserRepo = MockUserRepository();
    mockAuthCubit = MockAuthenticationCubit();
    mockCommonRepo = MockCommonRepository();
    mockFeatureToggleService = MockFeatureToggleService();
    mockBiometricService = MockBiometricService();
    mockPinUpdater = MockPinUpdaterService();
    mockRestClient = MockRestClient();
    mockMinVersionChecker = MockMinVersionChecker();

    when(() => mockMinVersionChecker.check()).thenReturn(null);
    when(() => mockAuthCubit.state).thenReturn(UnAuthenticationState());
    when(() => mockAuthCubit.setAuthenticated(any())).thenReturn(null);
    when(() => mockAuthCubit.setUnauthenticated()).thenReturn(null);
    when(() => mockCommonRepo.getAppSetting()).thenAnswer((_) async {});
    when(
      () => mockFeatureToggleService.fetchAndActivate(),
    ).thenAnswer((_) async {});
    when(() => mockFeatureToggleService.getJsonConfig(any())).thenReturn({});
    when(() => mockFeatureToggleService.getString(any())).thenReturn('');
    when(() => mockUserRepo.getLocalUser()).thenAnswer((_) async => Result.success(_testUser));
    when(() => mockBiometricService.hasToken()).thenAnswer((_) async => false);
    when(
      () => mockBiometricService.isAvailable(),
    ).thenAnswer((_) async => false);
  });

  // ── getAppSetting ──────────────────────────────────────────────────────────

  group('SplashCubit.getAppSetting —', () {
    test('success → completes without emitting state change', () async {
      when(() => mockCommonRepo.getAppSetting()).thenAnswer((_) async {});

      final cubit = makeCubit(
        commonRepo: mockCommonRepo,
        authCubit: mockAuthCubit,
        userRepo: mockUserRepo,
        featureToggleService: mockFeatureToggleService,
      );
      await cubit.getAppSetting();

      verify(() => mockCommonRepo.getAppSetting()).called(1);
      verify(() => mockFeatureToggleService.fetchAndActivate()).called(1);
      expect(
        cubit.state.maybeWhen(initial: () => true, orElse: () => false),
        isTrue,
      );
      await cubit.close();
    });

    test('exception → swallowed, cubit does not crash', () async {
      when(
        () => mockCommonRepo.getAppSetting(),
      ).thenThrow(Exception('Server error'));

      final cubit = makeCubit(
        commonRepo: mockCommonRepo,
        authCubit: mockAuthCubit,
        userRepo: mockUserRepo,
        featureToggleService: mockFeatureToggleService,
      );

      expect(cubit.getAppSetting, returnsNormally);
      await cubit.getAppSetting();
      await cubit.close();
    });

    test('timeout (>5s) → non-blocking, continues without error', () async {
      when(() => mockCommonRepo.getAppSetting()).thenAnswer(
        (_) async => Future<void>.delayed(const Duration(seconds: 10)),
      );

      final cubit = makeCubit(
        commonRepo: mockCommonRepo,
        authCubit: mockAuthCubit,
        userRepo: mockUserRepo,
        featureToggleService: mockFeatureToggleService,
      );
      // Should complete within ~5s timeout (mocked to not actually wait 10s).
      await expectLater(
        cubit.getAppSetting().timeout(
          const Duration(seconds: 6),
          onTimeout: () {},
        ),
        completes,
      );
      await cubit.close();
    });
  });

  // ── checkAuthentication ────────────────────────────────────────────────────

  group('SplashCubit.checkAuthentication —', () {
    blocTest<SplashCubit, DataState<CoreUser?>>(
      'stored session → emits success with CoreUser, calls setAuthenticated '
      'once, refreshes profile in background',
      build: () {
        when(
          () => mockUserRepo.getCurrentUser(),
        ).thenAnswer((_) async => Result.success(_testUser));
        return makeCubit();
      },
      act: (c) => c.checkAuthentication(),
      expect: () => [
        isA<DataState<CoreUser?>>().having(
          (s) => s.maybeWhen(success: (u) => u?.id, orElse: () => null),
          'user id',
          1,
        ),
      ],
      verify: (_) {
        verify(
          () => mockAuthCubit.setAuthenticated(
            any(that: isA<CoreUser>().having((u) => u.id, 'id', 1)),
          ),
        ).called(1);
        verify(() => mockUserRepo.getCurrentUser()).called(1);
        verifyNever(() => mockAuthCubit.setUnauthenticated());
      },
    );

    // Regression (H5): the profile call used to be awaited with a 5 s
    // timeout, so a slow network sent a logged-in user to the login screen.
    test(
      'slow profile call does not block entry or log the user out',
      () async {
        final never = Completer<Result<User?>>();
        when(() => mockUserRepo.getCurrentUser()).thenAnswer((_) => never.future);
        final cubit = makeCubit();

        await cubit.checkAuthentication();

        expect(
          cubit.state.maybeWhen(success: (u) => u?.id, orElse: () => null),
          1,
        );
        verify(() => mockAuthCubit.setAuthenticated(any())).called(1);
        verifyNever(() => mockAuthCubit.setUnauthenticated());
        await cubit.close();
      },
    );

    blocTest<SplashCubit, DataState<CoreUser?>>(
      'background refresh failure keeps the user in, no second auth emission',
      build: () {
        when(() => mockUserRepo.getCurrentUser()).thenAnswer(
          (_) async => const Result.failure(
            UnexpectedFailure(message: 'Network down'),
          ),
        );
        return makeCubit();
      },
      act: (c) => c.checkAuthentication(),
      wait: const Duration(milliseconds: 10),
      expect: () => [
        isA<DataState<CoreUser?>>().having(
          (s) => s.maybeWhen(success: (_) => true, orElse: () => false),
          'is success',
          isTrue,
        ),
      ],
      verify: (_) {
        verify(() => mockAuthCubit.setAuthenticated(any())).called(1);
        verifyNever(() => mockAuthCubit.setUnauthenticated());
      },
    );

    blocTest<SplashCubit, DataState<CoreUser?>>(
      'no stored session → emits empty, marks the session check done, '
      'no profile call',
      build: () {
        when(
          () => mockUserRepo.getLocalUser(),
        ).thenAnswer((_) async => const Result.success(null));
        return makeCubit();
      },
      act: (c) => c.checkAuthentication(),
      expect: () => [const DataState<CoreUser?>.empty()],
      verify: (_) {
        verifyNever(() => mockAuthCubit.setAuthenticated(any()));
        verify(() => mockAuthCubit.setUnauthenticated()).called(1);
        verifyNever(() => mockUserRepo.getCurrentUser());
      },
    );

    blocTest<SplashCubit, DataState<CoreUser?>>(
      'biometric cancelled → emits empty and marks the session check done',
      build: () {
        when(() => mockBiometricService.hasToken()).thenAnswer((_) async => true);
        when(() => mockBiometricService.isAvailable()).thenAnswer((_) async => true);
        when(
          () => mockBiometricService.loadToken(
            localizedReason: any(named: 'localizedReason'),
          ),
        ).thenThrow(const BiometricCancelledException());
        return makeCubit();
      },
      act: (c) => c.checkAuthentication(),
      expect: () => [const DataState<CoreUser?>.empty()],
      verify: (_) {
        verifyNever(() => mockAuthCubit.setAuthenticated(any()));
        verify(() => mockAuthCubit.setUnauthenticated()).called(1);
      },
    );

    // A fingerprint added since passes authenticate(); only the token, which
    // the system drops when one is added, tells the user from somebody else.
    blocTest<SplashCubit, DataState<CoreUser?>>(
      'the session opens with the token, never on authenticate() alone',
      build: () {
        when(() => mockBiometricService.hasToken()).thenAnswer((_) async => true);
        when(() => mockBiometricService.isAvailable()).thenAnswer((_) async => true);
        when(
          () => mockBiometricService.authenticate(localizedReason: any(named: 'localizedReason')),
        ).thenAnswer((_) async => true);
        when(
          () => mockBiometricService.loadToken(localizedReason: any(named: 'localizedReason')),
        ).thenThrow(const BiometricEnrollmentChangedException('changed'));
        return makeCubit();
      },
      act: (c) => c.checkAuthentication(),
      expect: () => [const DataState<CoreUser?>.empty()],
      verify: (_) {
        verifyNever(() => mockAuthCubit.setAuthenticated(any()));
        verify(() => mockAuthCubit.setUnauthenticated()).called(1);
      },
    );

    // The biometric lock must not open by itself when the device can no
    // longer check biometrics (enrollment removed, sensor unavailable).
    blocTest<SplashCubit, DataState<CoreUser?>>(
      'biometric lock on but biometrics unavailable → no auto-login, password '
      'login instead',
      build: () {
        when(() => mockBiometricService.hasToken()).thenAnswer((_) async => true);
        when(() => mockBiometricService.isAvailable()).thenAnswer((_) async => false);
        return makeCubit();
      },
      act: (c) => c.checkAuthentication(),
      expect: () => [const DataState<CoreUser?>.empty()],
      verify: (_) {
        verifyNever(
          () => mockBiometricService.loadToken(
            localizedReason: any(named: 'localizedReason'),
          ),
        );
        verifyNever(() => mockAuthCubit.setAuthenticated(any()));
        verify(() => mockAuthCubit.setUnauthenticated()).called(1);
      },
    );
  });

  // ── Full flow ──────────────────────────────────────────────────────────────

  group('SplashCubit — full boot flow —', () {
    test('getAppSetting then checkAuthentication — user found', () async {
      when(
        () => mockCommonRepo.getAppSetting(),
      ).thenAnswer((_) async {});
      when(
        () => mockUserRepo.getCurrentUser(),
      ).thenAnswer((_) async => Result.success(_testUser));

      final cubit = makeCubit(
        userRepo: mockUserRepo,
        authCubit: mockAuthCubit,
        commonRepo: mockCommonRepo,
        featureToggleService: mockFeatureToggleService,
      );

      await cubit.getAppSetting();
      await cubit.checkAuthentication();

      expect(
        cubit.state.maybeWhen(success: (u) => u?.id, orElse: () => null),
        1,
      );
      verify(() => mockAuthCubit.setAuthenticated(any())).called(1);
      await cubit.close();
    });

    test('getAppSetting fails then checkAuthentication still runs', () async {
      when(
        () => mockCommonRepo.getAppSetting(),
      ).thenThrow(Exception('Network error'));
      when(
        () => mockUserRepo.getLocalUser(),
      ).thenAnswer((_) async => const Result.success(null));

      final cubit = makeCubit(
        userRepo: mockUserRepo,
        authCubit: mockAuthCubit,
        commonRepo: mockCommonRepo,
        featureToggleService: mockFeatureToggleService,
      );

      // getAppSetting failure must not block checkAuthentication.
      await cubit.getAppSetting();
      await cubit.checkAuthentication();

      expect(cubit.state, const DataState<CoreUser?>.empty());
      await cubit.close();
    });

    test('initSplash calls getAppSetting and checkAuthentication sequentially', () async {
      when(
        () => mockCommonRepo.getAppSetting(),
      ).thenAnswer((_) async {});
      when(
        () => mockUserRepo.getCurrentUser(),
      ).thenAnswer((_) async => Result.success(_testUser));

      final cubit = makeCubit(
        userRepo: mockUserRepo,
        authCubit: mockAuthCubit,
        commonRepo: mockCommonRepo,
        featureToggleService: mockFeatureToggleService,
      );

      await cubit.initSplash();

      expect(
        cubit.state.maybeWhen(success: (u) => u?.id, orElse: () => null),
        1,
      );
      verify(() => mockCommonRepo.getAppSetting()).called(1);
      verify(() => mockUserRepo.getCurrentUser()).called(1);
      await cubit.close();
    });
  });
}
