import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/dialog/one_button_dialog.dart';
import 'package:flutter_base_ui/components/dialog/two_button_dialog.dart';
import 'package:flutter_base_ui/components/dialog/error_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

// Helper: renders the dialog widget inline (not via showDialog) at a fixed
// width so Alchemist can capture it without a navigator context.
Widget _dialogScaffold(Widget dialog, {ThemeData? theme}) => Theme(
  data: theme ?? ThemeData.light(),
  child: SizedBox(
    width: 320,
    child: dialog,
  ),
);

void main() {
  group('Dialog Golden Tests', () {
    // ── OneButtonDialog ───────────────────────────────────────────────────────
    goldenTest(
      'OneButtonDialog renders correctly',
      fileName: 'dialog_one_button',
      pumpBeforeTest: pumpOnce,
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light — Default',
            child: _dialogScaffold(
              const OneButtonDialog(
                title: 'Notice',
                content: 'Your session has been updated successfully.',
                buttonText: 'OK',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Light — Long Content',
            child: _dialogScaffold(
              const OneButtonDialog(
                title: 'Terms & Conditions',
                content:
                    'By continuing, you agree to our Terms of Service and '
                    'Privacy Policy. These documents govern your use of this '
                    'application and related services.',
                buttonText: 'I Agree',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Dark — Default',
            child: _dialogScaffold(
              const OneButtonDialog(
                title: 'Notice',
                content: 'Your session has been updated successfully.',
                buttonText: 'OK',
              ),
              theme: ThemeData.dark(),
            ),
          ),
          GoldenTestScenario(
            name: 'RTL',
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: _dialogScaffold(
                const OneButtonDialog(
                  title: 'إشعار',
                  content: 'تم تحديث جلستك بنجاح.',
                  buttonText: 'حسناً',
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // ── TwoButtonDialog ───────────────────────────────────────────────────────
    goldenTest(
      'TwoButtonDialog renders correctly',
      fileName: 'dialog_two_button',
      pumpBeforeTest: pumpOnce,
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light — Confirm',
            child: _dialogScaffold(
              const TwoButtonDialog(
                title: 'Confirm Action',
                content: 'Are you sure you want to proceed with this action?',
                leftButtonText: 'Cancel',
                rightButtonText: 'Confirm',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Light — Delete',
            child: _dialogScaffold(
              const TwoButtonDialog(
                title: 'Delete Account',
                content:
                    'This action cannot be undone. All your data will be '
                    'permanently removed.',
                leftButtonText: 'Cancel',
                rightButtonText: 'Delete',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Dark — Confirm',
            child: _dialogScaffold(
              const TwoButtonDialog(
                title: 'Confirm Action',
                content: 'Are you sure you want to proceed?',
                leftButtonText: 'Cancel',
                rightButtonText: 'Confirm',
              ),
              theme: ThemeData.dark(),
            ),
          ),
          GoldenTestScenario(
            name: 'RTL',
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: _dialogScaffold(
                const TwoButtonDialog(
                  title: 'تأكيد الإجراء',
                  content: 'هل أنت متأكد أنك تريد المتابعة؟',
                  leftButtonText: 'إلغاء',
                  rightButtonText: 'تأكيد',
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // ── ErrorDialog ───────────────────────────────────────────────────────────
    goldenTest(
      'ErrorDialog renders correctly',
      fileName: 'dialog_error',
      pumpBeforeTest: pumpOnce,
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light — Network Error',
            child: _dialogScaffold(
              const ErrorDialog(
                content:
                    'Unable to reach the server. Please check your '
                    'internet connection and try again.',
                buttonText: 'OK',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Light — Server Error',
            child: _dialogScaffold(
              const ErrorDialog(
                content:
                    'An unexpected error occurred on our end. '
                    'Our team has been notified.',
                buttonText: 'Close',
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Dark — Network Error',
            child: _dialogScaffold(
              const ErrorDialog(
                content: 'Unable to reach the server.',
                buttonText: 'OK',
              ),
              theme: ThemeData.dark(),
            ),
          ),
        ],
      ),
    );
  });
}
