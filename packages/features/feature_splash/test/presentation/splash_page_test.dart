
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/core_domain.dart';
import 'package:feature_splash/presentation/splash_cubit.dart';
import 'package:feature_splash/presentation/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/app/min_version_checker.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/error/error_message.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/network/common_repository.dart';
import 'package:flutter_base_core/network/pin_updater_service.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_base_core/router/i_navigation_service.dart';
import 'package:mocktail/mocktail.dart';

class _Users extends Mock implements IUserRepository {}

class _Auth extends Mock implements AuthenticationCubit {}

class _Common extends Mock implements CommonRepository {}

class _Toggles extends Mock implements IFeatureToggleService {}

class _Biometrics extends Mock implements IBiometricService {}

class _Pins extends Mock implements PinUpdaterService {}

class _Rest extends Mock implements IRestClient {}

class _MinVersion extends Mock implements MinVersionChecker {}

class _Environment extends Fake implements IEnvironment {
  @override
  Flavor get flavor => Flavor.staging;
}

class _Navigation extends Mock implements INavigationService {}

class _Splash extends SplashCubit {
  _Splash(this.outcome)
    : super(_Users(), _Auth(), _Common(), _Toggles(), _Biometrics(), _Pins(), _Rest(), _MinVersion());

  final DataState<CoreUser?> outcome;

  @override
  Future<void> initSplash() async => emit(outcome);
}

void main() {
  late _Navigation navigation;

  setUp(() {
    environment = _Environment();
    di.registerSingleton<INavigationService>(navigation = _Navigation());
  });
  tearDown(di.reset);

  Future<void> pump(WidgetTester tester, SplashCubit cubit) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SplashPage(cubit: cubit),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('no session, or one that cannot be read, leads to login', (tester) async {
    for (final outcome in <DataState<CoreUser?>>[
      const DataState.empty(),
      const DataState.error(ErrorMessage(message: 'x')),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, _Splash(outcome));
      verify(() => navigation.goTo(AppPageRoute.login)).called(1);
    }
  });

  testWidgets('a session is left to the app, which opens home once', (tester) async {
    await pump(tester, _Splash(const DataState.success(CoreUser(id: 1, name: 'An'))));
    verifyNever(() => navigation.goTo(any()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  test('a service that breaks with an Error does not hold the user on the splash', () async {
    final users = _Users();
    final auth = _Auth();
    final toggles = _Toggles();
    final common = _Common();
    final minVersion = _MinVersion();
    final biometrics = _Biometrics();
    when(users.getLocalUser).thenAnswer((_) async => Result.success(User(id: 1)));
    when(common.getAppSetting).thenAnswer((_) async {});
    when(toggles.fetchAndActivate).thenAnswer((_) async {});
    when(minVersion.check).thenThrow(StateError('broken'));
    when(biometrics.hasToken).thenThrow(TypeError());
    final cubit = SplashCubit(users, auth, common, toggles, biometrics, _Pins(), _Rest(), minVersion);
    await cubit.initSplash();
    expect(cubit.state, const DataState<CoreUser?>.empty());
    verify(auth.setUnauthenticated).called(1);
    await cubit.close();
  });
}
