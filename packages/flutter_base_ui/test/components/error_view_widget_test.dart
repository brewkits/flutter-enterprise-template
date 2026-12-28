import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/error_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ErrorViewWidget Golden Tests', () {
    goldenTest(
      'renders correctly',
      fileName: 'error_view_widget',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'With retry button',
            child: ErrorViewWidget(
              message: 'Something went wrong',
              onRetry: () {},
            ),
          ),
          GoldenTestScenario(
            name: 'Long error message',
            child: ErrorViewWidget(
              message:
                  'Unable to connect to server. Please check your internet connection and try again.',
              onRetry: () {},
            ),
          ),
        ],
      ),
    );
  });

  group('ErrorViewWidget unit tests', () {
    testWidgets('renders error message', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ErrorViewWidget(
              message: 'Network error',
              onRetry: () {},
            ),
          ),
        ),
      );
      expect(find.text('Network error'), findsOneWidget);
    });

    testWidgets('retry button calls onRetry', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ErrorViewWidget(
              message: 'Error',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(ElevatedButton).first);
      await tester.pump();
      expect(retried, isTrue);
    });
  });
}
