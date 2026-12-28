import 'dart:io';

import 'package:core_domain/storage/storage_key.dart';
import 'package:flutter_base_core/network/outbox_account.dart';
import 'package:flutter_base_core/network/outbox_sync_worker.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../chaos/support/harness.dart';
import 'app_files.dart';

/// The app in a process of its own, which app_killed_test.dart kills. Not a
/// test by itself, hence no `_test` in the name.
void main() {
  test('runs until it is killed', () async {
    final env = Platform.environment;
    final files = AppFiles(Directory(env['CRASH_DIR']!));
    final app = await ChaosHarness.start(
      remoteServer: Uri.parse(env['CRASH_SERVER']!),
      database: files.database(),
      storage: files.storage(),
    );
    final token = await app.storage.read<String>(StorageKey.userAccessToken);
    if (token != null) app.tokenCache.set(token);
    // Tells the parent which process to kill: `flutter test` is only its
    // launcher.
    stdout.writeln('APP_PID:$pid');

    switch (env['CRASH_SCENARIO']) {
      case 'request':
        await app.dio.get<dynamic>('/v1/wallet/accounts');
      case 'outbox':
        await OutboxSyncWorker(
          app.db,
          app.client,
          app.connectivity,
          account: OutboxAccount(app.storage, app.tokenCache),
        ).processOutbox();
    }
    fail('still running: nobody killed this process');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
