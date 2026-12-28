import 'package:core_network/ota/module_registry_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRegistry extends Mock implements IModuleRegistryService {}

/// Regression: the wrapper called Firebase Performance directly, which threw
/// in builds without Firebase (`ENABLE_FIREBASE=false`, the demo's setting),
/// and any error left the slot showing a spinner for ever.
void main() {
  late _MockRegistry registry;

  setUp(() {
    registry = _MockRegistry();
    when(() => registry.getCachedContent(any())).thenReturn(null);
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: OtaModuleWrapper(
          moduleName: 'promo',
          registry: registry,
          fallbackWidget: const Text('fallback'),
        ),
      ),
    ),
  );

  testWidgets('a module is drawn by the registered renderer, from the network and from the cache', (tester) async {
    SduiWidgetFactoryDelegate.register((node, _) => Text('drawn ${node['type']}'));
    addTearDown(() => SduiWidgetFactoryDelegate.register((_, _) => const SizedBox.shrink()));
    const meta = ModuleMetadata(name: 'promo', version: '1', sduiUrl: 'u', checksum: 'c');
    when(() => registry.getModuleInfo('promo')).thenAnswer((_) async => meta);
    when(() => registry.fetchModuleContent(meta)).thenAnswer((_) async => {'type': 'banner'});
    await pump(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('drawn banner'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    when(() => registry.getCachedContent('promo')).thenReturn({'type': 'cached'});
    await pump(tester);
    expect(find.text('drawn cached'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    when(() => registry.getCachedContent('promo')).thenReturn({'no': 'type'});
    await pump(tester);
    expect(find.textContaining('drawn'), findsNothing);
  });

  testWidgets('no module in the manifest shows the fallback', (tester) async {
    when(() => registry.getModuleInfo('promo')).thenAnswer((_) async => null);

    await pump(tester);
    await tester.pumpAndSettle();

    expect(find.text('fallback'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a failing registry shows the fallback, not a spinner', (
    tester,
  ) async {
    when(
      () => registry.getModuleInfo('promo'),
    ).thenAnswer((_) async => throw StateError('manifest down'));

    await pump(tester);
    await tester.pumpAndSettle();

    expect(find.text('fallback'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
