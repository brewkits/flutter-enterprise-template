import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_base_core/network/interceptor/hmac_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  late ChaosHarness h;

  setUp(() async {
    h = await ChaosHarness.start();
    await h.login();
  });
  tearDown(() async => h.dispose());

  test('S4: 10 concurrent requests hitting an expired token trigger ONE refresh', () async {
    h.server.auth.epoch++; // server revokes every access token issued so far
    final before = h.server.auth.refreshCalls;

    final results = await Future.wait(
      List.generate(10, (_) => h.dio.get<dynamic>('/v1/wallet/accounts')),
    );

    expect(results.map((r) => r.statusCode), everyElement(200));
    expect(
      h.server.auth.refreshCalls - before,
      1,
      reason: 'parallel refreshes would trip refresh-token reuse detection and log the user out',
    );
  });

  test('S4b: after the refresh the user keeps a valid session', () async {
    h.server.auth.epoch++;
    await h.dio.get<dynamic>('/v1/wallet/accounts');
    // A second wave uses the rotated tokens without another refresh.
    final refreshes = h.server.auth.refreshCalls;
    final r = await h.dio.get<dynamic>('/v1/wallet/accounts');
    expect(r.statusCode, 200);
    expect(h.server.auth.refreshCalls, refreshes);
  });

  test('S5: a device clock 10 minutes off self-corrects from the Date header', () async {
    // Server thinks it is 10 minutes ahead of the device.
    h.server.chaos.clockSkewMs = 10 * 60 * 1000;

    Object? firstAttempt;
    try {
      final r = await h.dio.get<dynamic>('/v1/wallet/accounts');
      firstAttempt = 'HTTP ${r.statusCode}';
    } on Object catch (e) {
      firstAttempt = e.runtimeType;
    }
    printOnFailure('S5 first attempt: $firstAttempt, offset=${HmacInterceptor.serverOffset}, '
        'refreshes=${h.server.auth.refreshCalls}, hmac_failures=${h.server.stats['hmac_failures']}');

    // Whatever happened first, the client must have learned the offset...
    expect(
      HmacInterceptor.serverOffset.inMinutes.abs(),
      inInclusiveRange(9, 11),
      reason: 'clock offset must be synced from the Date header',
    );
    // ...and the next request must simply work, without signing the user out.
    final next = await h.dio.get<dynamic>('/v1/wallet/accounts');
    expect(next.statusCode, 200);
    expect(
      await h.storage.read<String>(StorageKey.userAccessToken),
      isNotNull,
      reason: 'session must survive a clock problem',
    );
  });
}
