import 'package:core_domain/services/i_feature_toggle_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/force_update_screen.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _Toggles extends Mock implements IFeatureToggleService {}

class _Launcher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

void main() {
  testWidgets('opens the store, and Back does not get around it', (tester) async {
    await di.reset();
    addTearDown(di.reset);
    final toggles = _Toggles();
    var store = '';
    when(() => toggles.getString('force_update_store_url')).thenAnswer((_) => store);
    di.registerSingleton<IFeatureToggleService>(toggles);
    final launcher = _Launcher();
    UrlLauncherPlatform.instance = launcher;

    await tester.pumpWidget(const MaterialApp(home: Text('home')));
    tester.state<NavigatorState>(find.byType(Navigator)).push(
      MaterialPageRoute<void>(builder: (_) => const ForceUpdateScreen()),
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ForceUpdateScreen), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(launcher.opened, isEmpty, reason: 'no address configured');
    store = 'https://store.example.com/app';
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(launcher.opened, ['https://store.example.com/app']);
  });
}
