import 'package:flutter_base_local_notifications/flutter_base_local_notifications.dart';
import 'package:feature_cockpit/l10n/cockpit_strings.dart' show CockpitLocalizations;
import 'package:feature_kitchen/l10n/kitchen_strings.dart' show KitchenLocalizations;
import 'package:feature_pos/l10n/quay_strings.dart' show QuayLocalizations;
import 'package:feature_home/presentation/home_shortcut.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_core/app/core_global.dart';
import 'package:flutter_base_core/constants/flavor.dart';
import 'package:flutter_base_demo_app/demo_extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

class _Env implements IEnvironment {
  _Env(this.flavor);

  @override
  final Flavor flavor;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('every home shortcut opens a route the demo app registers', () {
    final paths = demoExtensions.routes.whereType<GoRoute>().map((r) => r.path).toSet();

    expect(demoExtensions.homeShortcuts, hasLength(3));
    expect(demoExtensions.homeShortcuts.first.route, '/quay', reason: 'Quầy is the main demo');
    expect(demoExtensions.homeShortcuts[1].route, '/kitchen', reason: 'its kitchen board comes next');
    for (final shortcut in demoExtensions.homeShortcuts) {
      expect(paths, contains(shortcut.route));
    }
  });

  test('applying extensions registers their home shortcuts', () async {
    final di = GetIt.asNewInstance();
    final extensions = AppExtensions(
      homeShortcuts: [
        HomeShortcut(title: (_) => 'A', subtitle: (_) => 'a', icon: Icons.abc, route: '/a'),
      ],
    );

    await extensions.applyTo(di);

    expect(di.get<HomeShortcuts>().items.single.route, '/a');
  });

  test('the base app without extensions registers no home shortcuts', () async {
    final di = GetIt.asNewInstance();

    await const AppExtensions().applyTo(di);

    expect(di.isRegistered<HomeShortcuts>(), isFalse);
  });

  test('the resilience cockpit is on in every flavor but production', () {
    for (final f in Flavor.values) {
      environment = _Env(f);
      expect(cockpitEnabled, f != Flavor.production, reason: f.name);
    }
  });

  testWidgets('in production the app builder adds nothing around the page', (tester) async {
    environment = _Env(Flavor.production);
    const page = Text('page', textDirection: TextDirection.ltr);
    await tester.pumpWidget(Builder(builder: (context) => demoExtensions.appBuilder!(context, page)));
    expect(find.byKey(const Key('cockpit.tab')), findsNothing);
    expect(find.text('page'), findsOneWidget);
  });

  test('each example feature registers its own strings, in every language the app speaks', () {
    final types = demoExtensions.localizationsDelegates.map((d) => d.type).toSet();
    expect(types, containsAll(<Type>[QuayLocalizations, KitchenLocalizations, CockpitLocalizations]));
    for (final code in ['en', 'vi', 'ja']) {
      for (final d in demoExtensions.localizationsDelegates) {
        expect(d.isSupported(Locale(code)), isTrue, reason: '${d.type} in $code');
      }
    }
  });

  test('delivery notices show as local notifications, in the background sync too', () {
    expect(demoExtensions.integrations.whereType<LocalNotificationsIntegration>(), hasLength(1));
    expect(demoExtensions.backgroundSync, same(demoBackgroundSync),
        reason: "integrations run in the background isolate only through the app's own entry point");
  });
}
