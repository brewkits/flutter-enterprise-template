import 'package:flutter/material.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_link_policy.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_widget_factory.dart';
import 'package:flutter_base_core/router/i_navigation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _Navigation extends Mock implements INavigationService {}

class _Launcher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <String>[];
  bool fails = false;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    if (fails) throw Exception('no browser');
    opened.add(url);
    return true;
  }
}

/// What a remote page may do when it is tapped.
void main() {
  late _Navigation navigation;
  late _Launcher launcher;

  setUp(() async {
    SduiLinkPolicy.allowedHosts = const ['example.com'];
    await di.reset();
    di.registerSingleton<INavigationService>(navigation = _Navigation());
    UrlLauncherPlatform.instance = launcher = _Launcher();
  });
  tearDown(di.reset);

  Future<void> tap(WidgetTester tester, Object? action) async {
    await tester.pumpWidget(
      MaterialApp(home: SduiWidgetFactory.build({'type': 'button', 'label': 'Go', 'action': action})),
    );
    await tester.tap(find.text('Go'));
    await tester.pump();
  }

  testWidgets('goes to a route of the app, but not to a blocked one', (tester) async {
    await tap(tester, {'type': 'navigate', 'props': {'path': '/orders/4'}});
    verify(() => navigation.goTo('/orders/4')).called(1);
    await tap(tester, {'type': 'navigate', 'props': {'path': '/debug-override'}});
    await tap(tester, {'type': 'navigate', 'props': <String, dynamic>{}});
    await tap(tester, {'type': 'toast', 'props': {'message': 'hi'}});
    await tap(tester, 42);
    verifyNoMoreInteractions(navigation);
  });

  testWidgets('opens links to allowed hosts only', (tester) async {
    await tap(tester, 'https://example.com/a');
    await tap(tester, {'type': 'url', 'props': {'url': 'https://help.example.com/b'}});
    await tap(tester, 'https://example.com.evil.example/c');
    await tap(tester, 'javascript:alert(1)');
    expect(launcher.opened, ['https://example.com/a', 'https://help.example.com/b']);
    launcher.fails = true;
    await tap(tester, 'https://example.com/a');
  });

  testWidgets('a page of every kind of node renders, a broken image included', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: SduiWidgetFactory.build({
            'type': 'scroll',
            'children': [
              {'type': 'text', 'content': 'Title', 'textAlign': 'center', 'style': {'bold': true, 'size': 20, 'color': '#112233'}},
              {'type': 'text', 'content': 'end', 'textAlign': 'end', 'style': {'color': '#80112233'}},
              {'type': 'text', 'content': 'right', 'textAlign': 'right', 'style': {'color': 'nonsense'}},
              {'type': 'banner', 'image_url': 'https://example.com/a.png', 'action': 'https://example.com/tapped'},
              {'type': 'banner', 'image_url': ''},
              {'type': 'row', 'children': [{'type': 'text', 'content': 'in a row'}]},
              {'type': 'scroll', 'axis': 'horizontal', 'children': [{'type': 'text', 'content': 'sideways'}]},
              {'type': 'padding', 'padding': 8, 'child': {'type': 'text', 'content': 'padded'}},
              {
                'type': 'container', 'width': 100, 'height': 50, 'color': '#FF0000', 'borderRadius': 4,
                'child': {'type': 'text', 'content': 'boxed'},
              },
              {'type': 'sized_box', 'height': 10},
              {'type': 'divider', 'thickness': 2, 'color': '#zzzzzz'},
              'not a node',
            ],
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final text in ['Title', 'end', 'right', 'in a row', 'sideways', 'padded', 'boxed']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(tester.takeException(), isNull);
  });
}
