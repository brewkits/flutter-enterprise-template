import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_global_states/consent_cubit.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_settings/presentation/cubit/settings_cubit.dart';
import 'package:feature_settings/presentation/cubit/settings_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockConsentCubit extends Mock implements ConsentCubit {}

class MockAuthenticationCubit extends Mock implements AuthenticationCubit {}

class MockDeleteAccountUseCase extends Mock implements DeleteAccountUseCase {}

class MockBiometricLogin extends Mock implements IBiometricLogin {}

class MockLogoutUseCase extends Mock implements LogoutUseCase {}

void main() {
  late MockConsentCubit consent;
  late MockAuthenticationCubit authentication;
  late MockDeleteAccountUseCase deleteAccount;
  late MockLogoutUseCase logout;
  late MockBiometricLogin biometricLogin;

  setUp(() {
    consent = MockConsentCubit();
    authentication = MockAuthenticationCubit();
    deleteAccount = MockDeleteAccountUseCase();
    logout = MockLogoutUseCase();
    biometricLogin = MockBiometricLogin();
  });

  SettingsCubit build() => SettingsCubit(consent, authentication, deleteAccount, logout, biometricLogin);

  group('logout', () {
    test('logs out through the use case, then signs the user out', () async {
      when(() => logout()).thenAnswer((_) async => const Result<void>.success(null));
      final cubit = build();
      addTearDown(cubit.close);
      await cubit.logout();
      verify(() => logout()).called(1);
      verify(() => authentication.setUnauthenticated()).called(1);
    });

    test('signs the user out even when the logout reports an error', () async {
      when(() => logout()).thenAnswer(
        (_) async => const Result<void>.failure(NetworkFailure(message: 'offline')),
      );
      final cubit = build();
      addTearDown(cubit.close);
      await cubit.logout();
      verify(() => authentication.setUnauthenticated()).called(1);
    });
  });

  group('account deletion', () {
    test('signs the user out once the account is deleted', () async {
      when(() => deleteAccount()).thenAnswer((_) async => const Result<void>.success(null));
      final cubit = build();
      expect(await cubit.deleteAccount(), isTrue);
      verifyNever(() => authentication.setUnauthenticated());
      cubit.finishAccountDeletion();
      verify(() => authentication.setUnauthenticated()).called(1);
      expect(cubit.state, const DataState.success(SettingsData()));
      await cubit.close();
    });

    test('keeps the user signed in when the deletion fails', () async {
      when(() => deleteAccount()).thenAnswer(
        (_) async => const Result<void>.failure(NetworkFailure(message: 'offline')),
      );
      final cubit = build();
      expect(await cubit.deleteAccount(), isFalse);
      verifyNever(() => authentication.setUnauthenticated());
      expect(cubit.state, const DataState.success(SettingsData()));
      await cubit.close();
    });

    test('shows the Account section only when signed in', () {
      when(() => authentication.state).thenReturn(UnAuthenticationState());
      expect(build().isSignedIn, isFalse);
    });
  });

  test('setConsent records one purpose', () async {
    when(() => consent.choose(any())).thenAnswer((_) async {});
    await build().setConsent(ConsentPurpose.analytics, granted: false);
    verify(() => consent.choose({ConsentPurpose.analytics: false})).called(1);
  });

  group('SettingsCubit', () {
    blocTest<SettingsCubit, DataState<SettingsData>>(
      'initial state is success with default SettingsData',
      build: build,
      verify: (cubit) {
        expect(cubit.state, const DataState.success(SettingsData()));
      },
    );
  });
}
