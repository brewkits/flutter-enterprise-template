import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/bottom_bar/badge_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BadgeIcon Golden Tests', () {
    goldenTest(
      'renders correctly in all badge states',
      fileName: 'badge_icon',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'No badge (count = 0)',
            child: const BadgeIcon(
              iconPath: 'assets/icons/ic_search.svg',
              badgeCount: 0,
            ),
          ),
          GoldenTestScenario(
            name: 'Single digit badge',
            child: const BadgeIcon(
              iconPath: 'assets/icons/ic_search.svg',
              badgeCount: 3,
            ),
          ),
          GoldenTestScenario(
            name: 'Double digit badge',
            child: const BadgeIcon(
              iconPath: 'assets/icons/ic_search.svg',
              badgeCount: 99,
            ),
          ),
          GoldenTestScenario(
            name: 'Custom badge color',
            child: const BadgeIcon(
              iconPath: 'assets/icons/ic_search.svg',
              badgeCount: 5,
              badgeColor: Colors.blue,
              badgeTextColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  });

  group('BadgeIcon unit tests', () {
    testWidgets('badge is hidden when badgeCount is 0', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BadgeIcon(
              iconPath: 'assets/icons/ic_search.svg',
              badgeCount: 0,
            ),
          ),
        ),
      );
      expect(find.text('0'), findsNothing);
    });

    testWidgets('badge displays count when badgeCount > 0', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BadgeIcon(
              iconPath: 'assets/icons/ic_search.svg',
              badgeCount: 7,
            ),
          ),
        ),
      );
      expect(find.text('7'), findsOneWidget);
    });
  });
}
