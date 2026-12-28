import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/extension/loading_extension.dart';
import 'package:flutter_test/flutter_test.dart';

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> with LoadingExtension<_Page> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// Regression (L4): the loading overlay went on the ROOT overlay (covering
/// the whole app, other tabs included) and had no semantics.
void main() {
  testWidgets('overlay sits in the page navigator and is announced', (
    tester,
  ) async {
    final innerNavigatorKey = GlobalKey<NavigatorState>();
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootNavigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              const Text('outside'),
              Expanded(
                child: Navigator(
                  key: innerNavigatorKey,
                  onGenerateRoute: (_) =>
                      MaterialPageRoute<void>(builder: (_) => const _Page()),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final state = tester.state<_PageState>(find.byType(_Page));
    state.showLoading();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));

    final spinner = find.byType(CircularProgressIndicator);
    expect(spinner, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(innerNavigatorKey),
        matching: spinner,
      ),
      findsOneWidget,
      reason: 'the overlay belongs to the page navigator, not the root',
    );
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);

    state.hideLoading();
    await tester.pump();
    expect(spinner, findsNothing);
    handle.dispose();
  });
}
