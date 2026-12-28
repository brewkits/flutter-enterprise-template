import 'package:core_domain/domain/feature_flag.dart';
import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/app/debug_override_screen.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/services/feature_toggle_service.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:flutter_test/flutter_test.dart';

class _Env extends Fake implements IEnvironment {
  _Env(this.flavor);

  @override
  final Flavor flavor;
  @override
  String get apiUrl => 'https://built-in.example.com';
}

void main() {
  late InMemoryLocalStorage storage;
  late LocalFeatureToggleService flags;

  setUp(() async {
    await di.reset();
    environment = _Env(Flavor.dev);
    storage = InMemoryLocalStorage();
    flags = LocalFeatureToggleService(storage);
    di
      ..registerSingleton<LocalStorage>(storage)
      ..registerSingleton<IFeatureToggleService>(flags);
  });
  tearDown(di.reset);

  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: DebugOverrideScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the build address, saves another one and clears it', (tester) async {
    await open(tester);
    expect(find.text('https://built-in.example.com'), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), ' https://qa.example.com ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(storage.values[StorageKey.debugApiUrlOverride], 'https://qa.example.com');
    expect(find.textContaining('Saved.'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(storage.values[StorageKey.debugApiUrlOverride], isNull);
  });

  testWidgets('starts from the address saved earlier', (tester) async {
    await storage.write(StorageKey.debugApiUrlOverride, 'https://saved.example.com');
    await open(tester);
    expect(find.text('https://saved.example.com'), findsOneWidget);
  });

  testWidgets('a flag can be overridden, given back, and all at once', (tester) async {
    const flag = FeatureFlag.enableNewOnboarding;
    await open(tester);
    final row = find.widgetWithText(SwitchListTile, flag.remoteKey);

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(flags.isEnabled(flag), isTrue);
    expect(find.text('Local override: true'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear override'));
    await tester.pumpAndSettle();
    expect(flags.getLocalOverride(flag), isNull);

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear All'));
    await tester.pumpAndSettle();
    expect(flags.getLocalOverride(flag), isNull);
  });

  group('DebugTapDetector', () {
    Future<int> tap(WidgetTester tester, int times, {Duration between = Duration.zero}) async {
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DebugTapDetector(onTriggered: () => opened++, child: const Center(child: Text('logo'))),
        ),
      );
      for (var i = 0; i < times; i++) {
        await tester.tap(find.text('logo'));
        await tester.pump(between);
      }
      await tester.pump(const Duration(seconds: 3));
      return opened;
    }

    testWidgets('five quick taps open the menu', (tester) async {
      expect(await tap(tester, 4), 0);
      expect(await tap(tester, 5), 1);
      expect(await tap(tester, 5, between: const Duration(seconds: 3)), 0, reason: 'too slow');
    });

    testWidgets('never in production', (tester) async {
      environment = _Env(Flavor.production);
      expect(await tap(tester, 10), 0);
      expect(find.byType(GestureDetector), findsNothing);
    });
  });
}
