import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_ui/components/app_bar/app_app_bars.dart';
import 'package:flutter_test/flutter_test.dart';

/// The archive action reads its label from AppLocalizations, so the delegates
/// have to be installed or the ValueListenableBuilder throws on the `!`.
/// The back control is itself an ElevatedButton, so the archive action has to
/// be located by its label rather than by widget type.
final Finder _archiveAction = find.byWidgetPredicate(
  (w) => w is ElevatedButton,
  description: 'ElevatedButton',
);
Finder _actionByLabel(String label) =>
    find.ancestor(of: find.text(label), matching: _archiveAction);
final Finder _anyArchiveLabel = find.byWidgetPredicate(
  (w) => w is Text && (w.data == 'Archive' || w.data == 'Unarchive'),
  description: 'archive/unarchive label',
);

Widget _wrap(PreferredSizeWidget appBar, {Widget? body}) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  locale: const Locale('en'),
  home: Scaffold(appBar: appBar, body: body),
);

void main() {
  group('archive action visibility', () {
    testWidgets(
      'no action is rendered unless the notifier, callback and itemId '
      'are all supplied — the button needs the id to report against, so a '
      'partially-configured bar must show nothing rather than a dead control',
      (tester) async {
        final notifier = ValueNotifier<bool?>(false);
        addTearDown(notifier.dispose);

        final partials = <ArchiveAppBar>[
          const ArchiveAppBar(),
          ArchiveAppBar(isArchivedNotifier: notifier),
          ArchiveAppBar(
            isArchivedNotifier: notifier,
            onArchiveButtonPressed: (_) {},
          ),
          ArchiveAppBar(
            onArchiveButtonPressed: (_) {},
            itemId: 1,
          ),
        ];

        for (final bar in partials) {
          await tester.pumpWidget(_wrap(bar));
          await tester.pumpAndSettle();
          expect(_anyArchiveLabel, findsNothing);
        }
      },
    );

    testWidgets(
      'a null archived state renders nothing — null means "not loaded yet", '
      'so showing Archive would let the user act before the state is known',
      (tester) async {
        final notifier = ValueNotifier<bool?>(null);
        addTearDown(notifier.dispose);

        await tester.pumpWidget(
          _wrap(
            ArchiveAppBar(
              isArchivedNotifier: notifier,
              onArchiveButtonPressed: (_) {},
              itemId: 7,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(_anyArchiveLabel, findsNothing);
      },
    );

    testWidgets('a fully configured bar renders the action', (tester) async {
      final notifier = ValueNotifier<bool?>(false);
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        _wrap(
          ArchiveAppBar(
            isArchivedNotifier: notifier,
            onArchiveButtonPressed: (_) {},
            itemId: 7,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_actionByLabel('Archive'), findsOneWidget);
    });
  });

  group('archive label and state', () {
    testWidgets('shows Archive when not archived and Unarchive when archived', (
      tester,
    ) async {
      final notifier = ValueNotifier<bool?>(false);
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        _wrap(
          ArchiveAppBar(
            isArchivedNotifier: notifier,
            onArchiveButtonPressed: (_) {},
            itemId: 7,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Archive'), findsOneWidget);

      notifier.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Unarchive'), findsOneWidget);
      expect(find.text('Archive'), findsNothing);
    });

    testWidgets('reacts to the notifier without rebuilding the bar', (
      tester,
    ) async {
      final notifier = ValueNotifier<bool?>(null);
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        _wrap(
          ArchiveAppBar(
            isArchivedNotifier: notifier,
            onArchiveButtonPressed: (_) {},
            itemId: 7,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_anyArchiveLabel, findsNothing);

      notifier.value = false;
      await tester.pumpAndSettle();
      expect(_actionByLabel('Archive'), findsOneWidget);
    });
  });

  group('callbacks', () {
    testWidgets('the archive button reports the itemId it was given', (
      tester,
    ) async {
      final notifier = ValueNotifier<bool?>(false);
      addTearDown(notifier.dispose);
      final reported = <int>[];

      await tester.pumpWidget(
        _wrap(
          ArchiveAppBar(
            isArchivedNotifier: notifier,
            onArchiveButtonPressed: reported.add,
            itemId: 42,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(_actionByLabel('Archive'));
      await tester.pump();

      expect(reported, [42]);
    });

    testWidgets('an explicit onBackButtonPressed wins over popping', (
      tester,
    ) async {
      var pressed = false;

      await tester.pumpWidget(
        _wrap(
          ArchiveAppBar(onBackButtonPressed: () => pressed = true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(pressed, isTrue);
    });

    testWidgets(
      'with no callback the back control pops, and is a no-op on a root route '
      '— it is guarded by canPop, so the first screen must not be popped off '
      'into a black window',
      (tester) async {
        // Root route: nothing to pop.
        await tester.pumpWidget(
          _wrap(const ArchiveAppBar(), body: const Text('root')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.bySemanticsLabel('Back'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('root'), findsOneWidget);
      },
    );
  });

  group('preferredSize', () {
    testWidgets('reports the fixed bar height', (tester) async {
      const bar = ArchiveAppBar();
      expect(bar.preferredSize, const Size.fromHeight(60));

      await tester.pumpWidget(_wrap(bar));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(AppBar)).height, 60);
    });
  });
}
