import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:core_domain/core_domain.dart';
import 'package:core_global_states/authentication_cubit.dart';
import 'package:core_global_states/authentication_state.dart';
import 'package:feature_home/domain/use_cases/get_home_data_use_case.dart';
import 'package:feature_home/presentation/home_cubit.dart';
import 'package:feature_home/presentation/home_page.dart';
import 'package:feature_home/presentation/home_shortcut.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthenticationCubit extends Mock implements AuthenticationCubit {}

class _MockGetHomeDataUseCase extends Mock implements GetHomeDataUseCase {}

/// Regression (M10): a failed home load fell through to the loading skeleton
/// forever, with no message and no way to retry.
void main() {
  setUpAll(() => environment = _Environment());

  testWidgets('failed load shows an error with retry, and retry reloads', (
    tester,
  ) async {
    final auth = _MockAuthenticationCubit();
    when(() => auth.state).thenReturn(UnAuthenticationState());
    when(
      () => auth.stream,
    ).thenAnswer((_) => const Stream<AuthenticationState>.empty());
    final useCase = _MockGetHomeDataUseCase();
    when(useCase.call).thenAnswer(
      (_) async => const Result.failure(UnexpectedFailure(message: 'down')),
    );
    final cubit = HomeCubit(auth, useCase);

    await tester.pumpWidget(MaterialApp(home: HomePage(cubit: cubit)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_error_view')), findsOneWidget);
    verify(useCase.call).called(1);

    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();
    verify(useCase.call).called(1);
    expect(find.byKey(const Key('home_error_view')), findsOneWidget);

    await cubit.close();
  });

  testWidgets("the app's own pages stay reachable when the load fails", (
    tester,
  ) async {
    final auth = _MockAuthenticationCubit();
    when(() => auth.state).thenReturn(UnAuthenticationState());
    when(
      () => auth.stream,
    ).thenAnswer((_) => const Stream<AuthenticationState>.empty());
    final useCase = _MockGetHomeDataUseCase();
    when(useCase.call).thenAnswer(
      (_) async => const Result.failure(UnexpectedFailure(message: 'down')),
    );
    GetIt.I.registerSingleton(
      HomeShortcuts([
        HomeShortcut(
          title: (_) => 'Shop',
          subtitle: (_) => 'Offline till',
          icon: Icons.point_of_sale,
          route: '/quay',
        ),
      ]),
    );
    addTearDown(() => GetIt.I.unregister<HomeShortcuts>());
    final cubit = HomeCubit(auth, useCase);

    await tester.pumpWidget(MaterialApp(home: HomePage(cubit: cubit)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_error_view')), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);

    await cubit.close();
  });
}

class _Environment extends Fake implements IEnvironment {
  @override
  String get appName => 'Acme';
}
