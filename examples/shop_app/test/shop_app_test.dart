import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_app/cart_cubit.dart';
import 'package:shop_app/shop_extensions.dart';
import 'package:shop_app/shop_pages.dart';

import '../../../packages/flutter_base_runtime/test/support/whole_app.dart';

/// The shop as `main()` starts it, against the mock server.
void main() {
  final app = WholeApp()..install();

  setUp(() {
    app.server.resetAll();
    appExtensions = shopExtensions..applyStaticSettings();
  });
  tearDown(() => const AppExtensions().applyStaticSettings());

  Future<void> tap(WidgetTester tester, Finder what) async {
    await app.until(tester, () => what.evaluate().isNotEmpty, '$what');
    await tester.ensureVisible(what);
    await tester.tap(what);
    await tester.pump();
  }

  Future<void> see(WidgetTester tester, String text) =>
      app.until(tester, () => find.textContaining(text).evaluate().isNotEmpty, '"$text"');

  testWidgets('a guest fills a cart, signs up at the checkout, and orders', (tester) async {
    await app.start(tester);
    await see(tester, 'Stoneware mug');
    expect(di<AuthenticationCubit>().state, isA<UnAuthenticationState>());

    await tap(tester, find.byKey(const Key('shop.add.mug')));
    await tap(tester, find.byKey(const Key('shop.add.print')));
    await tap(tester, find.byKey(const Key('shop.checkout')));
    await see(tester, 'New here?');
    await tap(tester, find.textContaining('New here?'));
    await see(tester, 'Create the account');

    final fields = find.byType(EditableText).hitTestable();
    await tester.enterText(fields.at(0), 'Carol');
    await tester.enterText(fields.at(1), 'alice@example.com');
    await tester.enterText(fields.at(2), 'Secret123');
    await tap(tester, find.byKey(const Key('signUp.submit')));
    await see(tester, 'This email already has an account');

    await tester.enterText(fields.at(1), 'carol@example.com');
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, find.byKey(const Key('signUp.submit')));

    // Signed in, on the page they wanted, with the cart they filled.
    await app.until(tester, () => app.location() == checkoutPath, 'the checkout');
    await see(tester, '2 item(s)');
    await tap(tester, find.byKey(const Key('checkout.order')));
    await see(tester, 'Your order is');
    final carol = (di<AuthenticationCubit>().state as AuthenticatedState).user;
    expect(app.server.store.ordersOf(carol.id).single['total_minor'], 1800 + 9500);

    await tap(tester, find.text('Back to the shop'));
    await app.until(tester, () => app.location() == AppPageRoute.home, 'the shop');
    expect(di<CartCubit>().count, 0);
    await app.stop(tester);
  });

  testWidgets('the last one was sold meanwhile: the shop says so in its own words', (tester) async {
    await app.start(tester);
    await tap(tester, find.byKey(const Key('shop.add.print')));
    app.server.store.order(1, {
      'lines': [
        {'product_id': 'print', 'quantity': 1},
      ],
    });
    await tap(tester, find.byKey(const Key('shop.checkout')));
    await app.signInHere(tester);
    await tap(tester, find.byKey(const Key('checkout.order')));
    await see(tester, 'Somebody was faster');
    expect(di<CartCubit>().count, 1, reason: 'the cart is kept');
    await app.stop(tester);
  });

  testWidgets('the answer was lost: ordering again, even after a restart, orders once', (tester) async {
    await app.start(tester);
    await tap(tester, find.byKey(const Key('shop.add.mug')));
    await tap(tester, find.byKey(const Key('shop.checkout')));
    await app.signInHere(tester);
    await see(tester, '1 item(s)');
    app.server.chaos.dropAfterCommitNext = 100;
    await tap(tester, find.byKey(const Key('checkout.order')));
    await app.until(tester, () => app.server.store.ordersOf(1).isNotEmpty, 'the order at the server');
    await app.stop(tester);
    app.server.chaos.dropAfterCommitNext = 0;

    await app.start(tester);
    await app.until(tester, () => di.isRegistered<CartCubit>() && di<CartCubit>().count == 1, 'the cart');
    await tap(tester, find.byKey(const Key('shop.checkout')));
    await tap(tester, find.byKey(const Key('checkout.order')));
    await see(tester, 'Your order is');
    expect(app.server.store.ordersOf(1), hasLength(1));
    await app.stop(tester);
  });

  testWidgets("a cart outlives a restart, but not its owner's sign-out", (tester) async {
    await app.start(tester);
    await tap(tester, find.byKey(const Key('shop.add.mug')));
    await app.stop(tester);

    await app.start(tester);
    await app.until(tester, () => di.isRegistered<CartCubit>() && di<CartCubit>().count == 1, 'the cart');
    await tap(tester, find.byKey(const Key('shop.checkout')));
    await app.signInHere(tester);
    await see(tester, '1 item(s)');

    await app.endSession(tester);
    await app.until(tester, () => app.location() == AppPageRoute.home, 'the shop, as a guest');
    expect(di<CartCubit>().count, 0);
    await app.stop(tester);

    await app.start(tester);
    await see(tester, 'Stoneware mug');
    expect(di<CartCubit>().count, 0, reason: 'nothing left for the next person');
    await app.stop(tester);
  });

  testWidgets('the account tab follows the session', (tester) async {
    await app.start(tester);
    await tap(tester, find.text('Account'));
    await tap(tester, find.byKey(const Key('account.signIn')));
    await app.signInHere(tester);
    await app.until(tester, () => app.location() == AppPageRoute.home, 'the shop');
    await tap(tester, find.text('Account'));
    await see(tester, 'Alice Nguyen');
    await app.stop(tester);
  });
}
