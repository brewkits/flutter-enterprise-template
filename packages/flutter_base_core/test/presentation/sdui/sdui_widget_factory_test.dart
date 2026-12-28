import 'package:flutter/material.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_widget_factory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SduiWidgetFactory', () {
    test('builds a valid text node', () {
      final widget = SduiWidgetFactory.build({
        'type': 'text',
        'content': 'Hello',
      });
      expect(widget, isA<Text>());
    });

    test('builds a valid nested column of children', () {
      final widget = SduiWidgetFactory.build({
        'type': 'column',
        'children': [
          {'type': 'text', 'content': 'A'},
          {'type': 'divider'},
        ],
      });
      expect(widget, isA<Column>());
      expect((widget as Column).children, hasLength(2));
    });

    test('renders a placeholder for an unknown type instead of crashing', () {
      final widget = SduiWidgetFactory.build({'type': 'not_a_real_widget'});
      expect(widget, isA<SizedBox>());
    });

    test(
      'does not throw when a field has the wrong value type (malformed OTA payload)',
      () {
        // `content` should be a String; the server sent a number instead.
        expect(
          () => SduiWidgetFactory.build({'type': 'text', 'content': 42}),
          returnsNormally,
        );
      },
    );

    test('does not throw when style is malformed', () {
      expect(
        () => SduiWidgetFactory.build({
          'type': 'text',
          'content': 'Hello',
          'style': 'not_a_map',
        }),
        returnsNormally,
      );
    });

    test('does not throw when a child node is malformed', () {
      expect(
        () => SduiWidgetFactory.build({
          'type': 'column',
          'children': [
            {'type': 'padding', 'padding': 'not_a_number'},
          ],
        }),
        returnsNormally,
      );
    });

    test('a malformed subtree does not prevent sibling nodes from rendering', () {
      final widget = SduiWidgetFactory.build({
        'type': 'column',
        'children': [
          {'type': 'text', 'content': 'Good'},
          {'type': 'text', 'content': 123}, // malformed: content must be String
        ],
      }) as Column;

      expect(widget.children, hasLength(2));
      expect(widget.children.first, isA<Text>());
      // The malformed sibling still yields a widget (fallback), not a crash.
      expect(widget.children.last, isA<Widget>());
    });
  });
}
