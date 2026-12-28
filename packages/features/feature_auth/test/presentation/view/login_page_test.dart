import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:feature_auth/presentation/cubit/login_cubit.dart';
import 'package:feature_auth/presentation/view/login_page.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _AuthRepository extends Mock implements IAuthRepository {}

class _AuthenticationCubit extends Mock implements AuthenticationCubit {}

class _DeviceRepository extends Mock implements DeviceRepository {}

class _Biometrics extends Mock implements IBiometricService {}

class _FeatureToggles extends Mock implements IFeatureToggleService {}

class _Integrity extends Mock implements IAppIntegrityService {}

class _Social extends Mock implements ISocialLogin {}

class _Google implements SocialSignIn {
  final answer = Completer<SocialCredential?>();
  int asked = 0;

  @override
  String get id => 'google';
  @override
  String get name => 'Google';
  @override
  Widget logo(BuildContext context) => const Icon(Icons.login);
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<SocialCredential?> authenticate() {
    asked++;
    return answer.future;
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  late _AuthRepository auth;
  late _Biometrics biometrics;
  late _FeatureToggles toggles;
  late LoginCubit cubit;
  late _Social social;

  setUpAll(() {
    registerFallbackValue(const CoreUser(id: 1, email: 'a@b.c', name: 'A'));
    registerFallbackValue(FeatureFlag.enableBiometricLogin);
  });

  setUp(() {
    auth = _AuthRepository();
    biometrics = _Biometrics();
    toggles = _FeatureToggles();
    final authCubit = _AuthenticationCubit();
    final device = _DeviceRepository();
    final integrity = _Integrity();
    when(() => authCubit.state).thenReturn(UnAuthenticationState());
    when(() => authCubit.setAuthenticated(any())).thenReturn(null);
    when(device.getStoredFCMToken).thenAnswer((_) async => null);
    when(integrity.performFullIntegrityCheck).thenAnswer((_) async => true);
    when(biometrics.isAvailable).thenAnswer((_) async => false);
    when(biometrics.hasToken).thenAnswer((_) async => false);
    when(() => toggles.isEnabled(any())).thenReturn(false);
    social = _Social();
    when(social.available).thenAnswer((_) async => []);
    cubit = LoginCubit(auth, authCubit, device, biometrics, toggles, integrity, socialLogin: social);
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LoginPage(cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(int index) => find.byType(TextFormField).at(index);

  testWidgets('an invalid email or a missing password is refused before any request', (tester) async {
    await pump(tester);

    await tester.enterText(field(0), 'not-an-email');
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    // ValidationService's codes, shown through the app's translations.
    expect(find.text('Please enter a valid email address'), findsWidgets);
    expect(find.text('Please enter your password.'), findsWidgets);
    verifyNever(
      () => auth.loginAndGetProfile(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('without a provider there is no button and no divider', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('login.social.google')), findsNothing);
    expect(find.text('or'), findsNothing);
  });

  testWidgets('a provider has its button; closing its sheet leaves the page as it was', (tester) async {
    final google = _Google();
    when(social.available).thenAnswer((_) async => [google]);
    await pump(tester);
    expect(find.text('or'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    expect(google.asked, 1, reason: 'one sheet for two taps');

    google.answer.complete(null);
    await tester.pumpAndSettle();
    expect(tester.widget<BaseButton>(find.byKey(const Key('login.submit'))).isLoading, isFalse);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('valid credentials sign in, with the button busy until the answer', (tester) async {
    final answer = Completer<Result<User>>();
    when(
      () => auth.loginAndGetProfile(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) => answer.future);
    await pump(tester);

    await tester.enterText(field(0), 'alice@example.com');
    await tester.enterText(field(1), 'password123');
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pump();

    verify(
      () => auth.loginAndGetProfile(email: 'alice@example.com', password: 'password123'),
    ).called(1);
    expect(tester.widget<BaseButton>(find.byKey(const Key('login.submit'))).isLoading, isTrue);

    answer.complete(Result.success(User(id: 1, email: 'alice@example.com', name: 'Alice')));
    await tester.pumpAndSettle();
    expect(tester.widget<BaseButton>(find.byKey(const Key('login.submit'))).isLoading, isFalse);
  });

  testWidgets('a short password is not refused at sign-in (the new-password policy is for sign-up)', (tester) async {
    when(
      () => auth.loginAndGetProfile(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => Result.success(User(id: 1, email: 'alice@example.com', name: 'Alice')));
    await pump(tester);

    await tester.enterText(field(0), 'alice@example.com');
    await tester.enterText(field(1), 'abc');
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    verify(() => auth.loginAndGetProfile(email: 'alice@example.com', password: 'abc')).called(1);
  });

  testWidgets('validation messages follow the app language', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('vi'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LoginPage(cubit: cubit),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    expect(find.text('Bạn nhập email nhé.'), findsWidgets);
    expect(find.text('Bạn nhập mật khẩu nhé.'), findsWidgets);
  });

  // Keyboards and autofill (iOS QuickType) often add a space after an
  // email. It passed validation, then went to the server as typed and the
  // login failed with "invalid credentials".
  testWidgets('a space typed or autofilled after the email does not break the login', (tester) async {
    when(
      () => auth.loginAndGetProfile(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => Result.success(User(id: 1, email: 'alice@example.com', name: 'Alice')));
    await pump(tester);

    await tester.enterText(field(0), 'alice@example.com ');
    await tester.enterText(field(1), ' pass word 123 ');
    await tester.tap(find.byKey(const Key('login.submit')));
    await tester.pumpAndSettle();

    // The password is sent exactly as typed: spaces can be part of it.
    verify(
      () => auth.loginAndGetProfile(email: 'alice@example.com', password: ' pass word 123 '),
    ).called(1);
  });

  testWidgets('the biometric button shows only with the flag on, a sensor and saved credentials', (tester) async {
    await pump(tester);
    expect(find.byIcon(Icons.fingerprint), findsNothing);

    when(() => toggles.isEnabled(FeatureFlag.enableBiometricLogin)).thenReturn(true);
    when(biometrics.isAvailable).thenAnswer((_) async => true);
    when(biometrics.hasToken).thenAnswer((_) async => true);
    await tester.pumpWidget(const SizedBox());
    await pump(tester);

    expect(find.byIcon(Icons.fingerprint), findsOneWidget);
  });
}
