import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PrimaryButton Golden Tests', () {
    goldenTest(
      'renders correctly across states and themes',
      fileName: 'primary_button',
      pumpBeforeTest: (tester) async =>
          tester.pump(const Duration(milliseconds: 500)),
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light - Enabled',
            child: const PrimaryButton(text: 'Primary Button'),
          ),
          GoldenTestScenario(
            name: 'Light - Disabled',
            child: const PrimaryButton(text: 'Disabled', isDisabled: true),
          ),
          GoldenTestScenario(
            name: 'Light - Loading',
            child: const PrimaryButton(text: 'Loading', isLoading: true),
          ),
          GoldenTestScenario(
            name: 'Light - With Icon',
            child: const PrimaryButton(text: 'With Icon', icon: Icons.add),
          ),
          GoldenTestScenario(
            name: 'Dark - Enabled',
            child: Theme(
              data: ThemeData.dark(),
              child: const PrimaryButton(text: 'Dark Button'),
            ),
          ),
          GoldenTestScenario(
            name: 'Dark - Disabled',
            child: Theme(
              data: ThemeData.dark(),
              child: const PrimaryButton(
                text: 'Dark Disabled',
                isDisabled: true,
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'RTL Support',
            child: const Directionality(
              textDirection: TextDirection.rtl,
              child: PrimaryButton(
                text: 'زر الأساسي',
                icon: Icons.arrow_back,
              ),
            ),
          ),
        ],
      ),
    );
  });
}
