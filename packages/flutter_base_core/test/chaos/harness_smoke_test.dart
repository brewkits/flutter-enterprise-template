import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// Proves the harness itself: the real client stack can log in, read, and move
/// money against the stateful backend. If this fails, no chaos result means
/// anything.
void main() {
  late ChaosHarness h;

  setUp(() async => h = await ChaosHarness.start());
  tearDown(() async => h.dispose());

  test('real RestClient signs, authenticates and commits a transfer', () async {
    await h.login();
    final accounts = await h.dio.get<dynamic>('/v1/wallet/accounts');
    expect(accounts.statusCode, 200);

    final r = await h.postTransfer(amountMinor: 1234);
    expect(r.statusCode, 201);
    expect(h.committedTransfers, 1);
    expect(h.balance('acc_alice_usd'), 100000 - 1234);
    expect(h.server.stats['hmac_failures'] ?? 0, 0, reason: 'client signature must verify');
  });
}
