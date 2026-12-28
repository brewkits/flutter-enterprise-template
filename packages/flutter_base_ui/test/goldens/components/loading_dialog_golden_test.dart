import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/loading_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LoadingDialog Golden Tests', () {
    goldenTest(
      'renders correctly',
      fileName: 'loading_dialog',
      pumpBeforeTest: (tester) async =>
          tester.pump(const Duration(milliseconds: 500)),
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Default Loading State',
            child: const LoadingDialog(),
          ),
          GoldenTestScenario(
            name: 'Dark Mode',
            child: Theme(
              data: ThemeData.dark(),
              child: const LoadingDialog(),
            ),
          ),
        ],
      ),
    );
  });
}
