import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SecondaryButton Golden Tests', () {
    goldenTest(
      'renders correctly in different states',
      fileName: 'secondary_button',
      pumpBeforeTest: pumpOnce,
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Default State',
            child: SecondaryButton(
              text: 'Secondary Button',
              onPressed: () {},
            ),
          ),
          GoldenTestScenario(
            name: 'Disabled State',
            child: SecondaryButton(
              text: 'Disabled Button',
              isDisabled: true,
              onPressed: () {},
            ),
          ),
          GoldenTestScenario(
            name: 'Loading State',
            child: SecondaryButton(
              text: 'Loading Button',
              isLoading: true,
              onPressed: () {},
            ),
          ),
        ],
      ),
    );
  });

  group('SecondaryButton unit tests', () {
    testWidgets('renders label text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SecondaryButton(
              text: 'Click me',
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.text('Click me'), findsOneWidget);
    });

    testWidgets('onPressed is invoked on tap when enabled', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SecondaryButton(
              text: 'Tap',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(SecondaryButton));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('disabled button does not invoke onPressed', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SecondaryButton(
              text: 'No tap',
              isDisabled: true,
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(SecondaryButton), warnIfMissed: false);
      await tester.pump();
      expect(tapped, isFalse);
    });
  });
}
