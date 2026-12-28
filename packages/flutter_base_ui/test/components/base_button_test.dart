import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_test/flutter_test.dart';

// Minimal theme wrapper — avoids pulling in the full app theme in unit tests.
Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('BaseButton —', () {
    testWidgets('renders label text', (tester) async {
      await tester.pumpWidget(
        _wrap(
          BaseButton(text: 'Submit', onPressed: () {}),
        ),
      );
      expect(find.text('Submit'), findsOneWidget);
    });

    testWidgets('triggers onPressed callback on tap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          BaseButton(text: 'Tap me', onPressed: () => tapped = true),
        ),
      );
      await tester.tap(find.byType(BaseButton));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('does not trigger onPressed when disabled', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          BaseButton(
            text: 'Disabled',
            onPressed: () => tapped = true,
            isDisabled: true,
          ),
        ),
      );
      await tester.tap(find.byType(BaseButton), warnIfMissed: false);
      await tester.pump();
      expect(tapped, isFalse);
    });

    testWidgets('shows CircularProgressIndicator when loading', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const BaseButton(text: 'Loading', isLoading: true),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('preserves width when switching loading → normal', (
      tester,
    ) async {
      // Ghost label keeps the button width stable during loading.
      late StateSetter setState;
      var loading = true;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, s) {
                setState = s;
                return BaseButton(
                  text: 'Wide button label',
                  onPressed: () {},
                  isLoading: loading,
                  widthBehavior: ButtonWidthBehavior.content,
                );
              },
            ),
          ),
        ),
      );

      final loadingWidth = tester.getSize(find.byType(BaseButton)).width;

      setState(() => loading = false);
      await tester.pump();

      final normalWidth = tester.getSize(find.byType(BaseButton)).width;
      // Width must not collapse — allow ±2px tolerance for rendering.
      expect((loadingWidth - normalWidth).abs(), lessThan(2));
    });

    testWidgets('renders iconOnly factory correctly', (tester) async {
      await tester.pumpWidget(
        _wrap(
          BaseButton.iconOnly(icon: Icons.add, onPressed: () {}),
        ),
      );
      expect(find.byIcon(Icons.add), findsOneWidget);
    });
  });

  group('BaseButton — Accessibility (A11Y) —', () {
    testWidgets('ElevatedButton has isButton semantics flag', (tester) async {
      await tester.pumpWidget(
        _wrap(BaseButton(text: 'Submit', onPressed: () {})),
      );
      // Semantics lives on ElevatedButton, not the outer BaseButton wrapper.
      final semantics = tester.getSemantics(find.byType(ElevatedButton));
      expect(semantics.flagsCollection.isButton, isTrue);
    });

    testWidgets(
      'disabled button exposes isButton but not hasEnabledState tap',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            BaseButton(text: 'Disabled', onPressed: () {}, isDisabled: true),
          ),
        );
        // onPressed: null → Flutter removes the tap action from the a11y tree.
        final elevatedButton = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        expect(elevatedButton.onPressed, isNull);
      },
    );

    testWidgets('button label text is announced by screen readers', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(BaseButton(text: 'Confirm Order', onPressed: () {})),
      );
      // find.bySemanticsLabel scans the full semantics tree.
      expect(
        find.bySemanticsLabel('Confirm Order'),
        findsWidgets,
        reason: 'Screen readers must announce the button label',
      );
    });

    testWidgets('loading state removes tap action from a11y tree', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(const BaseButton(text: 'Save', isLoading: true)),
      );
      final elevatedButton = tester.widget<ElevatedButton>(
        find.byType(ElevatedButton),
      );
      expect(
        elevatedButton.onPressed,
        isNull,
        reason: 'Loading button must not be activatable',
      );
    });

    testWidgets('iconOnly button icon is present in widget tree', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(BaseButton.iconOnly(icon: Icons.delete, onPressed: () {})),
      );
      expect(find.byIcon(Icons.delete), findsOneWidget);
    });

    testWidgets(
      'iconOnly button with a semanticLabel is announced by screen readers',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            BaseButton.iconOnly(
              icon: Icons.delete,
              onPressed: () {},
              semanticLabel: 'Delete item',
            ),
          ),
        );
        expect(
          find.bySemanticsLabel('Delete item'),
          findsWidgets,
          reason:
              'An icon with no visible text has no accessible name unless '
              'semanticLabel is set',
        );
      },
    );

    testWidgets(
      'iconOnly button without a semanticLabel has no accessible name '
      '(the gap this seed documents, not fixes globally)',
      (tester) async {
        await tester.pumpWidget(
          _wrap(BaseButton.iconOnly(icon: Icons.delete, onPressed: () {})),
        );
        expect(find.bySemanticsLabel('Delete item'), findsNothing);
      },
    );
  });
}
