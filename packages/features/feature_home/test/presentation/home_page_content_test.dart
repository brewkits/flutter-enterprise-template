import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/domain/use_cases/get_home_data_use_case.dart';
import 'package:feature_home/presentation/home_cubit.dart';
import 'package:feature_home/presentation/home_page.dart';
import 'package:feature_home/presentation/home_shortcut.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/network/ota/module_registry_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _Auth extends Mock implements AuthenticationCubit {}

class _Home extends Mock implements GetHomeDataUseCase {}

class _Toggles extends Mock implements IFeatureToggleService {}

class _Modules extends Mock implements IModuleRegistryService {}

void main() {
  setUpAll(() => environment = _Environment());

  tearDown(di.reset);

  testWidgets('greets, lists the shortcuts, opens one, and reloads on a pull', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final modules = _Modules();
    when(() => modules.getCachedContent(any())).thenReturn(null);
    when(() => modules.getModuleInfo(any())).thenAnswer((_) async => null);
    final toggles = _Toggles();
    when(() => toggles.getString(any())).thenReturn('');
    when(() => toggles.getJsonConfig(any())).thenReturn({});
    di
      ..registerSingleton<IFeatureToggleService>(toggles)
      ..registerSingleton<IModuleRegistryService>(modules)
      ..registerSingleton(
        HomeShortcuts([
          HomeShortcut(title: (_) => 'Till', subtitle: (_) => 'Offline', icon: Icons.add, route: '/till'),
        ]),
      );
    final auth = _Auth();
    when(() => auth.state).thenReturn(const AuthenticatedState(user: CoreUser(id: 1, name: 'An')));
    when(() => auth.stream).thenAnswer((_) => const Stream<AuthenticationState>.empty());
    final useCase = _Home();
    when(useCase.call).thenAnswer(
      (_) async => const Result.success(HomeModel(greeting: 'Hello An', unreadNotificationsCount: 3)),
    );

    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => HomePage(cubit: HomeCubit(auth, useCase))),
        GoRoute(path: '/till', builder: (_, _) => const Text('the till')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hello An'), findsOneWidget);
    expect(find.textContaining('3'), findsWidgets);
    verify(useCase.call).called(1);

    await tester.fling(find.text('Hello An'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    verify(useCase.call).called(1);

    await tester.tap(find.text('Till'));
    await tester.pumpAndSettle();
    expect(find.text('the till'), findsOneWidget);
  });
}

class _Environment extends Fake implements IEnvironment {
  @override
  String get appName => 'Acme';
}
