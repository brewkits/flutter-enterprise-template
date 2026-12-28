import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_purchases/flutter_base_purchases.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/integration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:news_app/news_extensions.dart';

import '../../../packages/flutter_base_runtime/test/support/whole_app.dart';

/// The newspaper as `main()` starts it, against the mock server.
void main() {
  final app = WholeApp()..install();

  setUp(() {
    app.server.resetAll();
    appExtensions = newsExtensions..applyStaticSettings();
    activeIntegrations = newsExtensions.integrations;
  });
  tearDown(() {
    activeIntegrations = const [];
    const AppExtensions().applyStaticSettings();
  });

  Future<void> tap(WidgetTester tester, Finder what) async {
    await app.until(tester, () => what.evaluate().isNotEmpty, '$what');
    await tester.ensureVisible(what);
    await tester.tap(what);
    await tester.pump();
  }

  Future<void> see(WidgetTester tester, String text) =>
      app.until(tester, () => find.textContaining(text).evaluate().isNotEmpty, '"$text"');

  Future<void> signIn(WidgetTester tester, String email) async {
    await tester.enterText(find.byType(EditableText).hitTestable(), email);
    await tap(tester, find.byKey(const Key('email.submit')));
    await see(tester, 'We sent a code to $email');
    await tester.enterText(find.byType(EditableText).hitTestable(), '111111');
    await tap(tester, find.byKey(const Key('code.submit')));
    await app.until(tester, () => app.log.lines.join().contains('auth.006'), 'the wrong code refused');
    expect(di<AuthenticationCubit>().state, isA<UnAuthenticationState>());
    await tester.enterText(find.byType(EditableText).hitTestable(), '123456');
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, find.byKey(const Key('code.submit')));
    await app.until(tester, () => di<AuthenticationCubit>().state is AuthenticatedState, 'signed in');
  }

  testWidgets('a guest reads, meets the paywall, signs in with a code, subscribes, and reads on', (tester) async {
    await app.start(tester);
    await tap(tester, find.byKey(const Key('news.rain')));
    await see(tester, 'forty days');

    di<GoRouter>().go(AppPageRoute.home);
    await tap(tester, find.byKey(const Key('news.bridge')));
    await see(tester, 'for subscribers');
    await tap(tester, find.byKey(const Key('news.subscribe')));
    await see(tester, 'Send me a code');
    await signIn(tester, 'dan@example.com');

    await see(tester, r'$2.99');
    await tap(tester, find.byKey(const Key('paywall.subscribe')));
    await app.until(tester, () => di<SubscriptionCubit>().state.isActive, 'subscribed');

    // Back the way a reader goes, not by a jump in the test.
    await app.until(tester, () => find.byType(BackButton).hitTestable().evaluate().isNotEmpty, 'a way back');
    await tap(tester, find.byType(BackButton).hitTestable());
    await tap(tester, find.byKey(const Key('news.bridge')).hitTestable());
    await see(tester, 'Drawn in 1926');

    // Signed out, the article closes again: the server decides.
    await app.endSession(tester);
    await app.until(tester, () => app.location() == AppPageRoute.home, 'the headlines');
    await tap(tester, find.byKey(const Key('news.bridge')));
    await see(tester, 'for subscribers');
    await app.stop(tester);
  });

  testWidgets('closing the sign-in leads back to the article', (tester) async {
    await app.start(tester);
    await tap(tester, find.byKey(const Key('news.bakers')));
    await tap(tester, find.byKey(const Key('news.subscribe')));
    await see(tester, 'Send me a code');
    await tap(tester, find.byType(CloseButton));
    await see(tester, 'for subscribers');
    await app.stop(tester);
  });
}
