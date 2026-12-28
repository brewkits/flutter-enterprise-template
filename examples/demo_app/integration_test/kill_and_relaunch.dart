import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_base_demo_app/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/on_device.dart';

/// Half of `tools/test_kill_and_relaunch.sh`, which starts this app twice and
/// kills it in between. Not named `_test`: alone it proves nothing.
///
/// First start: sells while the server cannot be reached. Second start: the
/// user is still signed in, the shift is still open, the sale goes out.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> tell(String path, Map<String, Object?> body) async {
    final client = HttpClient();
    final request = await client.postUrl(Uri.parse('http://127.0.0.1:8787$path'));
    request.write(jsonEncode(body));
    await (await request.close()).drain<void>();
    client.close();
  }

  testWidgets('kill and relaunch', timeout: Timeout.none, (tester) async {
    HttpOverrides.global = null;
    try {
      final device = OnDevice(tester);
      app.main();
      final home = find.text('Quầy');
      final consent = find.text("Don't allow");
      await device.until(() => device.isShown(home) || device.isShown(consent), 'the first screen');
      final first = device.isShown(consent);
      if (first) {
        await device.tap(consent, 'the consent sheet');
        await device.signIn('alice@example.com');
      }
      await device.openCounter();
      if (first) {
        await tell('/__chaos', {'close_next': 100000});
        await device.sell();
        await device.tap(find.byKey(const Key('quay.newSale')), 'the receipt');
        await device.see(find.byKey(const Key('quay.pending')), 'the sale waiting to be sent');
        await tell('/__telemetry', {'name': 'e2e.sold'});
        // Now the script kills the process.
        await device.until(() => false, 'the kill', seconds: 300);
      }
      await tell('/__telemetry', {'name': 'e2e.restored'});
      await device.until(
        () => !device.isShown(find.byKey(const Key('quay.pending'))),
        'the sale to be sent',
        seconds: 120,
      );
      await tell('/__telemetry', {'name': 'e2e.delivered'});
    } on Object catch (e) {
      await tell('/__telemetry', {
        'name': 'e2e.failed',
        'parameters': {'why': '$e'},
      });
      rethrow;
    }
  });
}
