import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

/// Drives the running app in the tests of this folder. Every wait ends, with
/// what was on the screen.
class OnDevice {
  OnDevice(this.tester) : _onFlutterError = FlutterError.onError, _errorWidget = ErrorWidget.builder {
    // Without this the phone's own keyboard empties the fields again.
    tester.testTextInput.register();
    addTearDown(tester.testTextInput.unregister);
    addTearDown(_restore);
  }

  final WidgetTester tester;
  final FlutterExceptionHandler? _onFlutterError;
  final ErrorWidgetBuilder _errorWidget;

  /// The app installs its own handlers; the test framework wants its own.
  void _restore() {
    FlutterError.onError = _onFlutterError;
    ErrorWidget.builder = _errorWidget;
  }

  Future<void> until(bool Function() done, String what, {int seconds = 60}) async {
    for (var i = 0; i < seconds * 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      _restore();
      if (done()) return;
    }
    fail('Timed out waiting for $what. On screen: $onScreen');
  }

  String get onScreen => tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).nonNulls.take(25).join(' | ');

  bool isShown(Finder f) => f.evaluate().isNotEmpty;

  Future<void> see(Finder f, String what) => until(() => isShown(f), what);

  Future<void> tap(Finder f, String what) async {
    await see(f, what);
    // Let sheets and page transitions finish before tapping.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      _restore();
    }
    await tester.ensureVisible(f.last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f.last);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> back() => tap(find.byType(BackButtonIcon), 'the back button');

  Future<void> signIn(String email) async {
    await until(() => tester.widgetList(find.byType(InputTextField)).length >= 2, 'the login page');
    await tester.enterText(find.byType(InputTextField).first, email);
    await tester.enterText(find.byType(InputTextField).last, 'password123');
    await tap(find.byKey(const Key('login.submit')), 'the login button');
    await see(find.text('Quầy'), 'home');
  }

  Future<void> signOut() async {
    await tap(find.byIcon(Icons.settings), 'the settings button on home');
    await tap(find.byIcon(Icons.logout), 'the logout entry');
    await see(find.byKey(const Key('login.submit')), 'the login page after signing out');
  }

  /// From home: opens a shift at the counter if none is open.
  Future<void> openCounter() async {
    await tap(find.text('Quầy'), 'the Quầy shortcut on home');
    final open = find.byKey(const Key('quay.openShift'));
    final item = find.byKey(const Key('quay.item.tra_dao'));
    await until(() => isShown(open) || isShown(item), 'the counter');
    if (isShown(open)) await tap(open, 'the open-shift button');
    await see(item, 'the menu');
  }

  Future<void> sell() async {
    await tap(find.byKey(const Key('quay.item.tra_dao')), 'the menu');
    await tap(find.byKey(const Key('quay.charge')), 'the charge button');
    await tap(find.byKey(const Key('quay.confirmPay')), 'the payment sheet');
    await see(find.byKey(const Key('quay.newSale')), 'the receipt');
  }
}
