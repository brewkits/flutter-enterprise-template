import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_base_ui/components/dialog/two_button_dialog.dart';
import 'package:flutter_base_ui/components/error_view.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';

/// The shared components at 200% text size, the largest size most phones
/// offer in their accessibility settings (and what WCAG 1.4.4 asks to stay
/// readable). A change that clips or overlaps text at this size shows up
/// here.
Widget _at200(Widget child) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
    child: SizedBox(width: 360, child: child),
  ),
);

void main() {
  goldenTest(
    'Components at 200% text size',
    fileName: 'text_scale_200',
    pumpBeforeTest: (tester) async => tester.pump(const Duration(milliseconds: 500)),
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        GoldenTestScenario(
          name: 'Buttons',
          child: _at200(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrimaryButton(text: 'Save changes', onPressed: () {}),
                const SizedBox(height: 8),
                SecondaryButton(text: 'Cancel', onPressed: () {}),
                const SizedBox(height: 8),
                DestructiveButton(text: 'Delete account', onPressed: () {}),
              ],
            ),
          ),
        ),
        GoldenTestScenario(
          name: 'Input field',
          child: _at200(
            InputTextField(
              controller: TextEditingController(text: 'alice@example.com'),
              hintText: 'Enter email...',
              title: 'Email',
            ),
          ),
        ),
        GoldenTestScenario(
          name: 'Two-button dialog',
          child: _at200(
            TwoButtonDialog(
              title: 'Delete your account?',
              content: 'Your account and its data will be deleted permanently.',
              leftButtonText: 'Cancel',
              rightButtonText: 'Delete',
              onLeftButtonPressed: () {},
              onRightButtonPressed: () {},
            ),
          ),
        ),
        GoldenTestScenario(
          name: 'Error view',
          child: _at200(
            ErrorView(
              title: 'Connection error',
              message: 'Please check your internet connection.',
              onRetry: () {},
            ),
          ),
        ),
      ],
    ),
  );
}
