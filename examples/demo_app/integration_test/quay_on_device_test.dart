import 'dart:io';

import 'package:flutter_base_demo_app/main.dart' as app;
import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/on_device.dart';

/// The demo on a real runtime (simulator or device): the real plugins
/// (secure storage, the encrypted databases, connectivity, notifications),
/// the full interceptor chain with HMAC, against the mock server started
/// here on the port the staging build points at (127.0.0.1:8787).
///
///   `fvm flutter test integration_test -d <simulator id>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('consent, login, a sale at the counter: the server has it, and the analytics the user allowed', (
    tester,
  ) async {
    HttpOverrides.global = null;
    final server = await MockServer.start(port: 8787);
    addTearDown(server.close);

    final device = OnDevice(tester);
    app.main();

    // First start: the consent sheet, over the login screen.
    await device.tap(find.text('Allow all'), 'the consent sheet');

    // Sign in.
    await device.signIn('alice@example.com');
    await device.until(() => server.auth.loginCalls == 1, 'the login to reach the server');

    // The counter.
    await device.openCounter();
    await device.sell();

    await device.until(
      () => server.shop.orders.values.any((o) => o.paymentTxnId != null),
      'a paid order on the server',
    );
    expect(server.shop.orders, hasLength(1));
    expect(server.ledger.accounts['acc_alice_vnd']!.balanceMinor, 35000);

    // The user allowed analytics: the sale's event left the device.
    await device.until(() => server.analyticsEvents.any((e) => e['name'] == 'quay_sale'), 'the sale event');
  });
}
