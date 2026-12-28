import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_navigator_observer.dart';
import 'package:flutter_base_core/infrastructure/performance/rum_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';

class _BrokenRum extends Mock implements RumService {}

/// Measuring navigation must never break it.
void main() {
  tearDown(() => GetIt.I.reset());

  Future<void> navigate(WidgetTester tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      navigatorObservers: [RumNavigatorObserver()],
      initialRoute: '/',
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => Text('page ${settings.name}'),
      ),
    ));
    unawaited(navigator.currentState!.pushNamed('/orders'));
    await tester.pumpAndSettle();
    expect(find.text('page /orders'), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('page /'), findsOneWidget);
  }

  testWidgets('without a RumService registered, navigation still works', (tester) async {
    await navigate(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a RumService that fails does not break navigation', (tester) async {
    final rum = _BrokenRum();
    when(() => rum.startScreenTrace(any())).thenAnswer((_) async => throw StateError('sdk down'));
    when(() => rum.stopScreenTrace(any())).thenThrow(StateError('sdk down'));
    when(() => rum.addBreadcrumb(any(), any(), data: any(named: 'data'))).thenThrow(StateError('sdk down'));
    GetIt.I.registerSingleton<RumService>(rum);

    await navigate(tester);
    expect(tester.takeException(), isNull);
  });
}
