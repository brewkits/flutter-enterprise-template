import 'package:core_domain/domain/session_signing_key.dart';
import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_base_mock_server/mock_server.dart' show ServerConfig;
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// S6: per-session request signing (HMAC v2) end to end, against a backend
/// that refuses the app-key signature on authenticated routes.
void main() {
  late ChaosHarness h;

  setUp(() async {
    h = await ChaosHarness.start(
      config: const ServerConfig(requireSessionSignature: true),
    );
    await h.login();
  });
  tearDown(() async => h.dispose());

  test('S6a: after login every API call is signed with the session key', () async {
    final accounts = await h.dio.get<dynamic>('/v1/wallet/accounts');
    final transfer = await h.postTransfer(extra: const <String, dynamic>{});
    expect(accounts.statusCode, 200);
    expect(transfer.statusCode, 201);
    expect(h.server.stats['signed_v2'], greaterThanOrEqualTo(2));
    expect(h.server.stats['hmac_failures'] ?? 0, 0);
  });

  test('S6b: a refresh rotates the key and the session keeps working', () async {
    final before = SessionSigningKey.decode(
      await h.storage.read<String>(StorageKey.sessionSigningKey),
    )!;
    h.server.auth.epoch++; // every access token is now rejected

    final r = await h.dio.get<dynamic>('/v1/wallet/accounts');

    expect(r.statusCode, 200);
    final after = SessionSigningKey.decode(
      await h.storage.read<String>(StorageKey.sessionSigningKey),
    )!;
    expect(after.id, isNot(before.id), reason: 'refresh must store the new key');
    expect(h.server.stats['hmac_failures'] ?? 0, 0);
  });

  test('S6c: a lost key is recovered with one refresh, no logout', () async {
    // E.g. the key could not be read from a locked keychain.
    h.tokenCache.setSigningKey(null);
    await h.storage.delete(StorageKey.sessionSigningKey);
    final refreshes = h.server.auth.refreshCalls;

    final r = await h.dio.get<dynamic>('/v1/wallet/accounts');

    expect(r.statusCode, 200);
    expect(h.server.auth.refreshCalls - refreshes, 1);
    expect(h.server.stats['hmac_failures'], 1, reason: 'the one v1 attempt');
    expect(
      await h.storage.read<String>(StorageKey.sessionSigningKey),
      isNotNull,
    );
  });
}
