import 'package:core_domain/core_domain.dart';
import 'package:core_domain/services/i_app_integrity_service.dart';
import 'package:core_global_states/common_repository.dart';
import 'package:feature_auth/presentation/cubit/login_cubit.dart';
import 'package:feature_auth_api/feature_auth_api.dart';
import 'package:feature_splash/presentation/splash_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/app/min_version_checker.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/infrastructure/notification/device_repository.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_service.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/network/pin_updater_service.dart';
import 'package:flutter_base_core/network/session_repository.dart';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/services/i_biometric_service.dart';
import 'package:core_network_api/i_rest_client.dart';
import 'package:feature_auth/presentation/view/login_page.dart';
import 'package:flutter_base_runtime/router/app_redirect.dart';
import 'package:flutter_base_runtime/router/app_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _Environment extends Fake implements IEnvironment {
  @override
  String get appName => 'Test App';
  @override
  Flavor get flavor => Flavor.staging;
}


class _UserRepository extends Mock implements IUserRepository {}

class _AuthRepository extends Mock implements IAuthRepository {}

class _Common extends Mock implements CommonRepository {}

class _Toggles extends Mock implements IFeatureToggleService {}

class _Biometrics extends Mock implements IBiometricService {}

class _Pins extends Mock implements PinUpdaterService {}

class _Rest extends Mock implements IRestClient {}

class _MinVersion extends Mock implements MinVersionChecker {}

class _Device extends Mock implements DeviceRepository {}

class _Integrity extends Mock implements IAppIntegrityService {}

class _Rum extends Mock implements RumService {}

/// A splash that does not boot: the session decision is made by the test.
class _IdleSplashCubit extends SplashCubit {
  _IdleSplashCubit(AuthenticationCubit auth)
    : super(_UserRepository(), auth, _Common(), _Toggles(), _Biometrics(), _Pins(), _Rest(), _MinVersion());

  @override
  Future<void> initSplash() async {}
}

/// The real route table and guards of buildAppRouter, as the app runs them.
void main() {
  late AuthenticationCubit auth;
  late AppStatusRepository appStatus;
  late GoRouter router;

  setUpAll(() => registerFallbackValue(FeatureFlag.enableBiometricLogin));

  setUp(() async {
    environment = _Environment();
    pendingLocation.clear();
    await di.reset();
    auth = AuthenticationCubit(SessionRepository(TokenCache()));
    appStatus = AppStatusRepository();
    final toggles = _Toggles();
    when(() => toggles.isEnabled(any())).thenReturn(false);
    when(() => toggles.getString(any())).thenReturn('');
    final rum = _Rum();
    when(() => rum.startScreenTrace(any())).thenAnswer((_) async {});
    when(() => rum.stopScreenTrace(any())).thenAnswer((_) async {});
    final biometrics = _Biometrics();
    when(biometrics.isAvailable).thenAnswer((_) async => false);
    when(biometrics.hasToken).thenAnswer((_) async => false);
    di
      ..registerFactory<SplashCubit>(() => _IdleSplashCubit(auth))
      ..registerFactory<LoginCubit>(
        () => LoginCubit(_AuthRepository(), auth, _Device(), biometrics, toggles, _Integrity()),
      )
      ..registerSingleton<IFeatureToggleService>(toggles)
      // RumNavigatorObserver reports every screen change.
      ..registerSingleton<RumService>(rum);
    router = buildAppRouter(auth, appStatus);
  });

  tearDown(() async {
    router.dispose();
    appStatus.close();
    await auth.close();
    await di.reset();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pump();
  }

  String location() => router.routerDelegate.currentConfiguration.uri.toString();

  testWidgets('the splash stays until the session is known; signed out, a '
      'protected page leads to login', (tester) async {
    await pump(tester);
    expect(location(), AppPageRoute.root);

    // Before the check, a protected page waits behind the splash.
    router.go(AppPageRoute.home);
    await tester.pump();
    await tester.pump();
    expect(location(), AppPageRoute.root);

    auth.setUnauthenticated(); // the splash found no session
    router.go(AppPageRoute.home);
    await tester.pump();
    await tester.pump();

    expect(location(), AppPageRoute.login);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('signed out, a deep link goes to login and is kept for after it', (tester) async {
    await pump(tester);
    auth.setUnauthenticated();
    await tester.pump();
    await tester.pump();

    router.go('/campaign/summer?ref=push');
    await tester.pump();
    await tester.pump();

    expect(location(), AppPageRoute.login);
    expect(pendingLocation.value, '/campaign/summer?ref=push');
  });

  testWidgets('a forced update takes over whatever is on screen', (tester) async {
    await pump(tester);
    auth.setUnauthenticated();
    await tester.pump();
    await tester.pump();

    appStatus.updateStatus(AppStatus.forceUpdate);
    await tester.pump();
    await tester.pump();

    expect(location(), AppPageRoute.forceUpdate);
    router.go(AppPageRoute.login);
    await tester.pump();
    expect(location(), AppPageRoute.forceUpdate, reason: 'the gate cannot be routed around');
  });
}
