import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/empty_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EmptyWidget Golden Tests', () {
    goldenTest(
      'renders correctly',
      fileName: 'empty_widget',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Default (no message)',
            child: const EmptyWidget(),
          ),
          GoldenTestScenario(
            name: 'With custom message',
            child: const EmptyWidget(message: 'No items found'),
          ),
        ],
      ),
    );
  });

  group('EmptyWidget unit tests', () {
    testWidgets('renders custom message when provided', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: EmptyWidget(message: 'Nothing here')),
        ),
      );
      expect(find.text('Nothing here'), findsOneWidget);
    });

    testWidgets('renders without message (uses default language string)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: EmptyWidget()),
        ),
      );
      // Widget renders without throwing — message comes from language provider.
      expect(find.byType(EmptyWidget), findsOneWidget);
    });
  });
}
