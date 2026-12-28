import 'dart:async';

import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_bloc_base/presentation/bloc_relay.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:feature_auth/presentation/cubit/login_cubit.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Auth extends Mock implements IAuthRepository {}

class _Session extends Mock implements AuthenticationCubit {}

class _Devices extends Mock implements DeviceRepository {}

class _Biometrics extends Mock implements IBiometricService {}

class _Toggles extends Mock implements IFeatureToggleService {}

class _Integrity extends Mock implements IAppIntegrityService {}

class _Social extends Mock implements ISocialLogin {}

class _Provider extends Mock implements SocialSignIn {}

void main() {
  const credential = SocialCredential(
    provider: 'google',
    idToken: 't',
    nonce: 'n',
  );
  late _Session session;
  late _Integrity integrity;
  late _Social social;
  late _Provider provider;
  late LoginCubit cubit;
  late List<ApiCode?> toasts;

  setUpAll(() {
    registerFallbackValue(const CoreUser(id: 1, email: '', name: ''));
    registerFallbackValue(credential);
  });

  setUp(() {
    session = _Session();
    integrity = _Integrity();
    social = _Social();
    provider = _Provider();
    final devices = _Devices();
    when(() => session.state).thenReturn(UnAuthenticationState());
    when(() => session.setAuthenticated(any())).thenReturn(null);
    when(devices.getStoredFCMToken).thenAnswer((_) async => null);
    when(integrity.performFullIntegrityCheck).thenAnswer((_) async => true);
    when(() => provider.id).thenReturn('google');
    when(provider.signOut).thenAnswer((_) async {});
    when(provider.authenticate).thenAnswer((_) async => credential);
    cubit = LoginCubit(
      _Auth(),
      session,
      devices,
      _Biometrics(),
      _Toggles(),
      integrity,
      socialLogin: social,
    );
    toasts = [];
    cubit.effectStream.listen((e) {
      if (e is ShowToastEffect) toasts.add(e.errorData?.apiCode);
    });
  });
  tearDown(() => cubit.close());

  test('signs in', () async {
    when(
      () => social.signIn(any()),
    ).thenAnswer(
      (_) async => Result.success(User(id: 7, email: 'm@example.com', name: 'Mai')),
    );
    await cubit.socialLogin(provider);
    final user = verify(() => session.setAuthenticated(captureAny())).captured.single as CoreUser;
    expect(user.id, 7);
  });

  test('closing the provider changes nothing and says nothing', () async {
    when(provider.authenticate).thenAnswer((_) async => null);
    await cubit.socialLogin(provider);
    await Future<void>.delayed(Duration.zero);
    verifyNever(() => social.signIn(any()));
    expect(cubit.state, const DataState<User>.initial());
    expect(toasts, isEmpty);
  });

  test('a failing provider, and an unsafe device, end in a message', () async {
    when(provider.authenticate).thenThrow(StateError('misconfigured'));
    await cubit.socialLogin(provider);
    when(integrity.performFullIntegrityCheck).thenAnswer((_) async => false);
    await cubit.socialLogin(provider);
    await Future<void>.delayed(Duration.zero);
    expect(toasts, [ApiCode.socialLoginRejected, ApiCode.integrityCheckFailed]);
    verify(provider.authenticate).called(1);
  });

  test('a second tap while the provider is open does nothing', () async {
    final answer = Completer<SocialCredential?>();
    when(provider.authenticate).thenAnswer((_) => answer.future);
    final first = cubit.socialLogin(provider);
    await cubit.socialLogin(provider);
    answer.complete(null);
    await first;
    verify(provider.authenticate).called(1);
  });

  test('after a refusal the provider asks again which account', () async {
    when(() => social.signIn(any())).thenAnswer(
      (_) async => const Result.failure(
        ServerFailure(message: '', code: ApiCode.socialAccountExists),
      ),
    );
    await cubit.socialLogin(provider);
    expect(
      cubit.state.maybeWhen(error: (e) => e.apiCode, orElse: () => null),
      ApiCode.socialAccountExists,
    );
    verify(provider.signOut).called(1);
    verifyNever(() => session.setAuthenticated(any()));
  });
}
