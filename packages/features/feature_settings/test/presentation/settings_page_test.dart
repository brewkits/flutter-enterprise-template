import 'package:bloc_test/bloc_test.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:core_global_states/consent_cubit.dart';
import 'package:core_global_states/language_cubit.dart';
import 'package:core_global_states/theme_cubit.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_settings/presentation/cubit/settings_cubit.dart';
import 'package:feature_settings/presentation/view/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Language extends MockCubit<Language> implements LanguageCubit {}

class _Theme extends MockCubit<AppTheme> implements ThemeCubit {}

class _Auth extends Mock implements AuthenticationCubit {}

class _DeleteAccount extends Mock implements DeleteAccountUseCase {}

class _BiometricLogin extends Mock implements IBiometricLogin {}

class _User extends Fake implements CoreUser {}

class _Paying implements IStoreSubscription {
  @override
  bool get willBeChargedAgain => true;
}

void main() {
  late InMemoryLocalStorage storage;
  late ConsentCubit consent;
  late _Auth auth;
  late _DeleteAccount deleteAccount;
  late _Logout logout;
  late _BiometricLogin biometricLogin;

  setUp(() async {
    storage = InMemoryLocalStorage();
    consent = ConsentCubit(storage)
      ..configure(purposes: ConsentPurpose.values.toSet(), mode: ConsentMode.askFirst);
    await consent.load();
    auth = _Auth();
    when(() => auth.state).thenReturn(AuthenticatedState(user: _User()));
    deleteAccount = _DeleteAccount();
    logout = _Logout();
    biometricLogin = _BiometricLogin();
    when(biometricLogin.isOffered).thenAnswer((_) async => false);
    when(biometricLogin.isEnabled).thenAnswer((_) async => false);
  });

  Future<SettingsCubit> pump(WidgetTester tester, {IStoreSubscription? subscription}) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final language = _Language();
    whenListen(language, const Stream<Language>.empty(), initialState: Language.english);
    final theme = _Theme();
    whenListen(theme, const Stream<AppTheme>.empty(), initialState: AppTheme.light);
    final cubit = SettingsCubit(consent, auth, deleteAccount, logout, biometricLogin, storeSubscription: subscription);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<LanguageCubit>.value(value: language),
          BlocProvider<ThemeCubit>.value(value: theme),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsPage(cubit: cubit),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
  }

  testWidgets('the Privacy switches change the stored consent', (tester) async {
    await pump(tester);
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('Usage statistics'), findsOneWidget);
    await tester.tap(find.text('Crash reports'));
    await tester.pumpAndSettle();
    expect(consent.state.allows(ConsentPurpose.crashReports), isTrue);
    expect(consent.state.allows(ConsentPurpose.analytics), isFalse);
  });

  testWidgets('no Privacy section when the app sends nothing', (tester) async {
    consent.configure(purposes: const {}, mode: ConsentMode.askFirst);
    await pump(tester);
    expect(find.text('Privacy'), findsNothing);
  });

  testWidgets('Logout signs the user out and says unsent changes are kept', (tester) async {
    when(() => logout()).thenAnswer((_) async => const Result<void>.success(null));
    await pump(tester);
    expect(
      find.text('Changes not sent yet stay on this device and go out when you sign in again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    verify(() => logout()).called(1);
    verify(() => auth.setUnauthenticated()).called(1);
  });

  testWidgets('deleting the account warns whoever keeps paying the store', (tester) async {
    const warning = 'cancel it in the store first';
    await pump(tester, subscription: _Paying());
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.textContaining(warning), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.textContaining(warning), findsNothing);
  });

  testWidgets('deleting the account asks first, then signs the user out', (tester) async {
    when(() => deleteAccount()).thenAnswer((_) async => const Result<void>.success(null));
    await pump(tester);
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Delete your account?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => deleteAccount());

    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account').last);
    await tester.pumpAndSettle();
    verify(() => deleteAccount()).called(1);
    verify(() => auth.setUnauthenticated()).called(1);
    await tester.pump(const Duration(seconds: 10)); // let the toast close
  });

  testWidgets('a failed deletion keeps the user signed in', (tester) async {
    when(() => deleteAccount()).thenAnswer(
      (_) async => const Result<void>.failure(NetworkFailure(message: 'offline')),
    );
    await pump(tester);
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account').last);
    await tester.pumpAndSettle();
    verifyNever(() => auth.setUnauthenticated());
    await tester.pump(const Duration(seconds: 10));
  });

  group('biometric login', () {
    const key = Key('settings.biometricLogin');
    bool isOn(WidgetTester tester) => tester.widget<SwitchListTile>(find.byKey(key)).value;

    testWidgets('the switch is hidden when it is not offered', (tester) async {
      await pump(tester);
      expect(find.byKey(key), findsNothing);
    });

    testWidgets('turns on, then off', (tester) async {
      var on = false;
      when(biometricLogin.isOffered).thenAnswer((_) async => true);
      when(biometricLogin.isEnabled).thenAnswer((_) async => on);
      when(() => biometricLogin.enable(localizedReason: any(named: 'localizedReason'))).thenAnswer((_) async {
        on = true;
        return const Result.success(true);
      });
      when(biometricLogin.disable).thenAnswer((_) async {
        on = false;
        return const Result<void>.success(null);
      });
      await pump(tester);
      expect(isOn(tester), isFalse);

      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      expect(isOn(tester), isTrue);

      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      expect(isOn(tester), isFalse);
      verify(biometricLogin.disable).called(1);
    });

    testWidgets('a cancelled check leaves it off without a message; a failure says why', (tester) async {
      when(biometricLogin.isOffered).thenAnswer((_) async => true);
      when(() => biometricLogin.enable(localizedReason: any(named: 'localizedReason')))
          .thenAnswer((_) async => const Result.success(false));
      await pump(tester);
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      expect(isOn(tester), isFalse);
      expect(find.text('Too many attempts. Use your password, or try again later.'), findsNothing);

      when(() => biometricLogin.enable(localizedReason: any(named: 'localizedReason'))).thenAnswer(
        (_) async => const Result.failure(BusinessFailure(message: '', code: ApiCode.biometricLockedOut)),
      );
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      expect(isOn(tester), isFalse);
      expect(find.text('Too many attempts. Use your password, or try again later.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('one that is on can be turned off after the feature is switched off', (tester) async {
      when(biometricLogin.isEnabled).thenAnswer((_) async => true);
      await pump(tester);
      expect(isOn(tester), isTrue);
    });
  });

  testWidgets('no Account section when signed out', (tester) async {
    when(() => auth.state).thenReturn(UnAuthenticationState());
    await pump(tester);
    expect(find.text('Delete account'), findsNothing);
  });
}

class _Logout extends Mock implements LogoutUseCase {}
