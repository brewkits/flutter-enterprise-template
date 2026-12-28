import 'package:core_domain/privacy/telemetry_consent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_runtime/error_screens/error_screens.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_test/flutter_test.dart';

class _Reporter extends FlutterBaseIntegration {
  final feedback = <String>[];

  @override
  String get name => 'reporter';

  @override
  Set<ConsentPurpose> get consentPurposes => {ConsentPurpose.crashReports};

  @override
  Future<void> recordUserFeedback(String message) async => feedback.add(message);
}

TelemetryConsent _crashReports(ConsentChoice choice) =>
    const TelemetryConsent().withChoice(ConsentPurpose.crashReports, choice);

void main() {
  tearDown(() {
    activeIntegrations = const [];
    currentConsent = null;
  });

  group('CrashFeedbackScreen', () {
    late _Reporter reporter;

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        CrashFeedbackScreen(details: FlutterErrorDetails(exception: StateError('boom'))),
      );
    }

    setUp(() {
      reporter = _Reporter();
      activeIntegrations = [reporter];
    });

    testWidgets("the user's description goes to the crash reporter they allowed", (tester) async {
      currentConsent = _crashReports(ConsentChoice.granted);
      await pump(tester);
      expect(find.text('Something went wrong'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '  tapped pay twice  ');
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();

      expect(reporter.feedback, ['tapped pay twice']);
      expect(find.text('Thank you!'), findsOneWidget);
    });

    testWidgets('nothing goes to a crash reporter the user refused', (tester) async {
      currentConsent = _crashReports(ConsentChoice.denied);
      await pump(tester);

      await tester.enterText(find.byType(TextField), 'private details');
      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();

      expect(reporter.feedback, isEmpty);
      expect(find.text('Thank you!'), findsOneWidget);
    });

    testWidgets('an empty description sends nothing; skip just thanks', (tester) async {
      currentConsent = _crashReports(ConsentChoice.granted);
      await pump(tester);

      await tester.tap(find.text('Send report'));
      await tester.pumpAndSettle();
      expect(reporter.feedback, isEmpty);

      await tester.pumpWidget(const SizedBox()); // a fresh screen
      await pump(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Thank you!'), findsOneWidget);
    });
  });

  group('CrashFeedbackScreen as ErrorWidget.builder, wherever the error is', () {
    testWidgets('above MaterialApp (no localizations, no MediaQuery) it still works', (tester) async {
      // The tests above already pump it at the root, as when MyApp itself
      // fails to build; this one makes the point explicitly.
      await tester.pumpWidget(
        CrashFeedbackScreen(details: FlutterErrorDetails(exception: StateError('boom'))),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('in a small slot (a list item) it shows a short notice, not the form', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                SizedBox(
                  height: 72,
                  child: CrashFeedbackScreen(
                    details: FlutterErrorDetails(exception: StateError('one item failed')),
                  ),
                ),
                const ListTile(title: Text('the other items still show')),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('the other items still show'), findsOneWidget);
    });
  });

  testWidgets('SslPinningErrorApp asks for an update', (tester) async {
    await tester.pumpWidget(const SslPinningErrorApp());
    expect(find.text('Update required'), findsOneWidget);
  });

  testWidgets('EnvErrorApp shows what is wrong with the configuration', (tester) async {
    await tester.pumpWidget(const EnvErrorApp(message: 'API_URL is missing'));
    expect(find.text('Configuration Error'), findsOneWidget);
    expect(find.text('API_URL is missing'), findsOneWidget);
  });
}
