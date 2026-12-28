import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/app_bar/app_app_bars.dart';
import 'package:flutter_base_ui/components/search/base_search_view.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(PreferredSizeWidget appBar) =>
    MaterialApp(home: Scaffold(appBar: appBar));

void main() {
  group('SearchAppBar — collapsed state', () {
    testWidgets('shows the title alongside a collapsed search view', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(SearchAppBar(title: 'Candidates', onSearchChanged: (_) {})),
      );

      expect(find.text('Candidates'), findsOneWidget);
      expect(find.byType(BaseSearchView), findsOneWidget);
    });

    testWidgets('the title is truncated rather than wrapped', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SearchAppBar(
            title: 'A very long screen title that will not fit',
            onSearchChanged: (_) {},
          ),
        ),
      );

      final text = tester.widget<Text>(
        find.text('A very long screen title that will not fit'),
      );
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });
  });

  group('SearchAppBar — expansion', () {
    testWidgets('tapping the search view expands and hides the title', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(SearchAppBar(title: 'Candidates', onSearchChanged: (_) {})),
      );

      await tester.tap(find.byType(BaseSearchView));
      await tester.pumpAndSettle();

      expect(find.text('Candidates'), findsNothing);
      expect(find.byType(BaseSearchView), findsOneWidget);
    });

    testWidgets(
      'an initial value renders without a layout assertion — BaseSearchView '
      "opens itself when it starts with text, and in the bar's collapsed Row "
      'that slot is unbounded, so taking constraints.maxWidth set an infinite '
      'width and crashed during layout',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            SearchAppBar(
              title: 'Candidates',
              initialValue: 'alice',
              onSearchChanged: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          'alice',
        );
      },
    );

    testWidgets('an explicit expandedWidth is honoured', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                BaseSearchView(
                  onSearchChanged: (_) {},
                  initialValue: 'bob',
                  expandedWidth: 180,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(AnimatedContainer).first).width,
        180,
      );
    });

    testWidgets('the back control invokes onBackPressed', (tester) async {
      var backPressed = false;
      await tester.pumpWidget(
        _wrap(
          SearchAppBar(
            title: 'Candidates',
            onSearchChanged: (_) {},
            onBackPressed: () => backPressed = true,
          ),
        ),
      );

      await tester.tap(find.byType(BaseSearchView));
      await tester.pumpAndSettle();

      // style3's back control is an InkWell-wrapped SVG, not a BackButton,
      // and it is the first tappable in the expanded bar.
      await tester.tap(find.byType(InkWell).first);
      await tester.pumpAndSettle();

      expect(backPressed, isTrue);
    });
  });

  group('SearchAppBar — debounced search', () {
    testWidgets(
      'onSearchChanged fires once after the debounce window, not per keystroke '
      '— each call is a network request, so firing per character would '
      'multiply load and race the responses',
      (tester) async {
        final calls = <String>[];
        await tester.pumpWidget(
          _wrap(
            SearchAppBar(
              title: 'Candidates',
              debounceDuration: const Duration(milliseconds: 300),
              onSearchChanged: calls.add,
            ),
          ),
        );

        await tester.tap(find.byType(BaseSearchView));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'a');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'al');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'ali');

        // Still inside the window — nothing dispatched yet.
        expect(calls, isEmpty);

        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        expect(calls, ['ali']);
      },
    );

    testWidgets('a later edit dispatches again after its own window', (
      tester,
    ) async {
      final calls = <String>[];
      await tester.pumpWidget(
        _wrap(
          SearchAppBar(
            title: 'Candidates',
            debounceDuration: const Duration(milliseconds: 200),
            onSearchChanged: calls.add,
          ),
        ),
      );

      await tester.tap(find.byType(BaseSearchView));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'bob');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(find.byType(TextField), 'carol');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(calls, ['bob', 'carol']);
    });

    testWidgets(
      'the collapsed view renders no text field until it is opened — the '
      'collapsed state is an icon affordance, so a field there would be an '
      'invisible focus target',
      (tester) async {
        await tester.pumpWidget(
          _wrap(SearchAppBar(title: 'Candidates', onSearchChanged: (_) {})),
        );

        expect(find.byType(TextField), findsNothing);

        await tester.tap(find.byType(BaseSearchView));
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsOneWidget);
      },
    );
  });

  group('AppAppBars factories', () {
    testWidgets('style6 renders its title', (tester) async {
      await tester.pumpWidget(_wrap(BaseAppBarStyles.style6(title: 'Detail')));

      expect(find.text('Detail'), findsOneWidget);
    });

    testWidgets('style5 wires its back button to the callback', (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        _wrap(BaseAppBarStyles.style5(onBackButtonPressed: () => pressed = true)),
      );

      // style5 renders exactly one tappable: its back control.
      await tester.tap(find.byType(InkWell));
      await tester.pump();

      expect(pressed, isTrue);
    });
  });
}
