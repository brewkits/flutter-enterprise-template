import 'package:core_global_states/session_repository.dart';
import 'package:flutter_base_core/app/app_status_repository.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/harness.dart';

/// Two ways the backend ends what the app may do, mid-shift, with writes
/// still queued: it stops supporting the release (426), or it revokes every
/// session. Neither may lose or duplicate a write.
void main() {
  late ChaosHarness h;

  setUp(() async => h = await ChaosHarness.start());
  tearDown(() async => h.dispose());

  int usd(String id) => h.server.ledger.accounts[id]!.balanceMinor;

  test(
    'S13: the API stops supporting this release -> update screen; the write is kept, '
    'and sent once by the updated app',
    () async {
      await h.login();
      h.server.chaos.minAppVersion = '2.0.0';
      final before = usd('acc_alice_usd');

      final r = await h.postTransfer();
      expect(r.statusCode, 202, reason: 'queued, not refused for good');
      expect(h.appStatus.currentStatus, AppStatus.forceUpdate);

      await h.worker.processOutbox();
      final rows = await h.db.outboxDao.getItemsByStatuses(const ['pending', 'failed', 'rejected', 'dead_letter']);
      expect(rows.single.status, 'pending', reason: 'kept for the updated app');
      expect(rows.single.retryCount, 0, reason: 'no retry spent');
      expect(h.server.ledger.txns, isEmpty);

      // The update: same device, a version the server supports.
      when(() => h.device.versionName).thenReturn('2.0.0');
      await h.worker.processOutbox();
      expect(await h.db.outboxDao.getItemsByStatuses(const ['pending', 'failed']), isEmpty);
      expect(h.server.ledger.txns, hasLength(1));
      expect(usd('acc_alice_usd'), before - 1000);
    },
  );

  test(
    'S14: the server revokes every session -> the app signs out; the write waits '
    'for its account and is sent once after it signs in again',
    () async {
      final account = OutboxAccount(h.storage, h.tokenCache);
      final worker = OutboxSyncWorker(
        h.db,
        h.client,
        h.connectivity,
        account: account,
        tokenCache: h.tokenCache,
      );
      addTearDown(worker.dispose);
      final statuses = <AuthenticationStatus>[];
      h.session.status.listen(statuses.add);
      await h.login('alice@example.com', 'user:1');

      h.connectivity.setOnline(online: false);
      expect((await h.postTransfer()).statusCode, 202);
      h.server.auth.revokeAll();
      h.connectivity.setOnline(online: true);

      await worker.processOutbox();
      // The refresh fails the waiting request first, then ends the session.
      await pumpEventQueue();
      await h.session.sessionEndSettled;
      expect(statuses, contains(AuthenticationStatus.unauthenticated));
      expect(await account.active(), isNull, reason: 'signed out');
      final waiting = await h.db.outboxDao.getItemsByStatuses(const ['pending', 'failed']);
      expect(waiting, hasLength(1), reason: 'not dropped, not dead');
      expect(h.server.ledger.txns, isEmpty);

      await worker.processOutbox();
      expect(h.server.ledger.txns, isEmpty, reason: 'nothing goes out while nobody is signed in');

      // Signing in is enough: the worker sends the waiting write at once,
      // without waiting for its backoff or the one-minute timer.
      await h.login('alice@example.com', 'user:1');
      for (var i = 0; i < 100 && h.server.ledger.txns.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(h.server.ledger.txns, hasLength(1));
      expect(await h.db.outboxDao.getItemsByStatuses(const ['pending', 'failed']), isEmpty);
    },
  );
}
