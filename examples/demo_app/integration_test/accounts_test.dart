import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_base_demo_app/demo_extensions.dart';
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_base_purchases/flutter_base_purchases.dart';
import 'package:flutter_base_runtime/app_extensions.dart';
import 'package:flutter_base_runtime/run_flutter_base.dart' show runFlutterBase;
import 'package:flutter_base_social_login/flutter_base_social_login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/fakes.dart';
import 'support/on_device.dart';

/// Two people on one phone, on the real runtime: the real secure storage,
/// databases and request chain. Only Google's sheet and the store's are
/// fake. One long test, because the app starts once per run.
///
///   `fvm flutter test integration_test/accounts_test.dart -d <simulator id>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Alice signs in with Google, subscribes, sells; her session ends; Bob sees none of it; she finds it all',
    (
      tester,
    ) async {
      HttpOverrides.global = null;
      final server = await MockServer.start(port: 8787);
      addTearDown(server.close);
      final google = FakeGoogle(server, 'alice@example.com');
      final store = FakeStore(server.billing);
      final device = OnDevice(tester);

      runFlutterBase(
        extensions: AppExtensions(
          registerDependencies: demoExtensions.registerDependencies,
          overrideDependencies: demoExtensions.overrideDependencies,
          localizationsDelegates: demoExtensions.localizationsDelegates,
          extraConsentPurposes: demoExtensions.extraConsentPurposes,
          routes: [...demoExtensions.routes, ...purchasesRoutes],
          integrations: [
            SocialLoginIntegration(apple: null, others: [google]),
            PurchasesIntegration(
              const PurchasesConfig(
                productIds: ['pro_month'],
                termsUrl: 'https://example.com/terms',
                privacyUrl: 'https://example.com/privacy',
              ),
              store: () => store,
            ),
          ],
          homeShortcuts: [
            HomeShortcut(title: (_) => 'Pro', subtitle: (_) => 'Subscription', icon: Icons.star, route: paywallPath),
            ...demoExtensions.homeShortcuts,
          ],
        ),
      );
      await device.tap(find.text("Don't allow"), 'the consent sheet');

      // Alice, through Google: the account she already had.
      await device.tap(find.byKey(const Key('login.social.google')), 'the Google button');
      await device.see(find.text('Quầy'), 'home');
      expect(server.auth.allUsers, hasLength(AuthService.users.length), reason: 'no second account');

      final subscribe = find.byKey(const Key('paywall.subscribe'));
      final manage = find.byKey(const Key('paywall.manage'));
      await device.tap(find.text('Pro'), 'the paywall shortcut');
      await device.see(find.textContaining(r'$4.99'), 'the plan');
      await device.tap(subscribe, 'the subscribe button');
      await device.see(manage, 'the active subscription');
      await device.until(() => store.finished.length == 1, 'the purchase to be finished');
      await device.back();

      await device.openCounter();
      await device.sell();
      await device.until(() => server.shop.orders.values.any((o) => o.paymentTxnId != null), 'the paid order');

      // The server ends her session: the next request finds out.
      server.auth.revokeAll();
      await device.tap(find.byKey(const Key('quay.newSale')), 'the receipt');
      await tester.tap(find.byKey(const Key('quay.item.tra_dao')));
      await device.tap(find.byKey(const Key('quay.charge')), 'the charge button');
      await device.tap(find.byKey(const Key('quay.confirmPay')), 'the payment sheet');
      await device.see(find.byKey(const Key('login.submit')), 'the login page after the session ended');
      await device.until(() => google.signOuts > 0, 'Google to be signed out too');

      // Bob. Nothing of Alice's: no subscription, no shift, no sale.
      await device.signIn('bob@example.com');
      await device.tap(find.text('Pro'), 'the paywall shortcut');
      await device.see(subscribe, 'the plans, for Bob');
      expect(manage, findsNothing);
      await device.back();
      await device.tap(find.text('Quầy'), 'the Quầy shortcut');
      await device.see(find.byKey(const Key('quay.openShift')), "no shift open, although Alice's is");
      // The sale she made while signed out must not go out in Bob's name.
      await tester.pump(const Duration(seconds: 3));
      expect(server.shop.orders, hasLength(1));
      await device.back();
      await device.signOut();

      // Alice again: her subscription, her shift, and the second sale is sent.
      await device.signIn('alice@example.com');
      await device.tap(find.text('Pro'), 'the paywall shortcut');
      await device.see(manage, "Alice's subscription");
      await device.back();
      await device.tap(find.text('Quầy'), 'the Quầy shortcut');
      await device.see(find.byKey(const Key('quay.item.tra_dao')), "Alice's open shift");
      await device.until(
        () => server.shop.orders.values.where((o) => o.paymentTxnId != null).length == 2,
        'the sale made while signed out, sent once she is back',
        seconds: 120,
      );
      expect(server.ledger.accounts['acc_alice_vnd']!.balanceMinor, 70000);
    },
  );
}
