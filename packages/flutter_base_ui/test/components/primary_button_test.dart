import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/primary_button.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PrimaryButton Golden Tests', () {
    goldenTest(
      'renders correctly in different states',
      fileName: 'primary_button',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Default State',
            child: PrimaryButton(
              title: 'Primary Button',
              onPressed: () {},
            ),
          ),
          GoldenTestScenario(
            name: 'Disabled State',
            child: PrimaryButton(
              title: 'Disabled Button',
              enabled: false,
              onPressed: () {},
            ),
          ),
          GoldenTestScenario(
            name: 'Custom Colors',
            child: PrimaryButton(
              title: 'Custom Button',
              backgroundColor: Colors.orange,
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        ],
      ),
    );
  });
}
