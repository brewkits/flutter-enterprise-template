import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

/// Robot Pattern for Authentication flows.
///
/// Decouples the "What" (Business logic test) from the "How" (UI Implementation).
class AuthRobot {
  AuthRobot(this.tester, {required this.afterPump});
  final WidgetTester tester;

  /// Runs after every pumped frame while waiting.
  final void Function() afterPump;

  // Finders
  final Finder emailFieldFinder = find.byType(InputTextField).first;
  final Finder passwordFieldFinder = find.byType(InputTextField).last;
  final Finder loginButtonFinder = find.byType(BaseButton);

  // Actions
  Future<void> enterEmail(String email) async {
    await tester.enterText(emailFieldFinder, email);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> enterPassword(String password) async {
    await tester.enterText(passwordFieldFinder, password);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> tapLoginButton() async {
    await tester.tap(loginButtonFinder);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> refuseAnalytics() async {
    final refuse = find.text("Don't allow");
    await _pumpUntil(() => refuse.evaluate().isNotEmpty, 'the consent sheet to open');
    // Its opening animation.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(refuse);
    await _pumpUntil(() => refuse.evaluate().isEmpty, 'the consent sheet to close');
  }

  // Waits. Bounded, so a stuck screen fails in seconds with a clear message.
  Future<void> waitForLoginPage() => _pumpUntil(
    () => tester.widgetList(find.byType(InputTextField)).length >= 2,
    'the login page to appear',
  );

  Future<void> waitForLoginPageToClose() => _pumpUntil(
    () => tester.widgetList(find.byType(InputTextField)).isEmpty,
    'the login page to close',
  );

  Future<void> _pumpUntil(bool Function() done, String what) async {
    const step = Duration(milliseconds: 200);
    for (var i = 0; i < 300; i++) {
      await tester.pump(step);
      afterPump();
      if (done()) return;
    }
    final onScreen = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .nonNulls
        .take(20)
        .join(' | ');
    fail('Timed out after 60s waiting for $what. On screen: $onScreen');
  }

  // Assertions
  void expectLoginPageIsShown() {
    expect(find.byType(InputTextField), findsAtLeastNWidgets(2));
  }

  void expectUserIsLoggedIn() {
    // After login, InputTextFields (from login page) should be gone
    expect(find.byType(InputTextField), findsNothing);
  }
}
