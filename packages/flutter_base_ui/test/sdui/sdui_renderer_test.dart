import 'package:flutter/material.dart';
import 'package:flutter_base_ui/sdui/sdui_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _render(WidgetTester tester, Map<String, dynamic> json) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SDUIRenderer(json: json)),
      ),
    );

void main() {
  group('SDUIRenderer', () {
    testWidgets('renders a column of text', (tester) async {
      await _render(tester, {
        'type': 'column',
        'props': {
          'children': [
            {
              'type': 'text',
              'props': {'text': 'Hello'},
            },
          ],
        },
      });

      expect(find.text('Hello'), findsOneWidget);
    });

    // Regression: the mock server's OTA menu banner (and the README's
    // "publish a banner without a release" step) used a type this renderer
    // did not know, so it drew nothing in release builds.
    testWidgets('renders a banner', (tester) async {
      await _render(tester, {
        'type': 'column',
        'props': {
          'children': [
            {
              'type': 'banner',
              'props': {'text': 'Combo: 59.000đ'},
            },
          ],
        },
      });

      expect(find.text('Combo: 59.000đ'), findsOneWidget);
      expect(find.byIcon(Icons.campaign_outlined), findsOneWidget);
    });

    testWidgets('an unknown type is flagged in debug builds', (tester) async {
      await _render(tester, {'type': 'hologram'});

      expect(find.textContaining('unknown type "hologram"'), findsOneWidget);
    });

    testWidgets('a node without a type renders nothing', (tester) async {
      await _render(tester, {'props': <String, dynamic>{}});

      expect(find.byType(SizedBox), findsWidgets);
      expect(find.byType(Text), findsNothing);
    });
  });
}
