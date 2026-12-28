import 'dart:io';

import 'package:core_storage/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// What each schema version added, newest last. A database at version N is
/// rebuilt from a fresh one by undoing every step above N, which is how the
/// old app left it.
const schemaAdditions = <int, List<String>>{
  2: ['ALTER TABLE outbox_items DROP COLUMN idempotency_key'],
  3: ['DROP TABLE api_cache_entries'],
  4: ['ALTER TABLE outbox_items DROP COLUMN last_error'],
  5: [
    'ALTER TABLE outbox_items DROP COLUMN locked_by',
    'ALTER TABLE outbox_items DROP COLUMN locked_until',
    'ALTER TABLE outbox_items DROP COLUMN query_parameters',
    'ALTER TABLE outbox_items DROP COLUMN headers',
  ],
  6: ['ALTER TABLE outbox_items DROP COLUMN group_key'],
  7: ['ALTER TABLE outbox_items DROP COLUMN notice'],
  8: ['ALTER TABLE outbox_items DROP COLUMN account_id'],
  9: ['DROP TABLE isolate_leases'],
  10: ['ALTER TABLE outbox_items DROP COLUMN purpose', 'DROP TABLE outbox_purposes_off'],
};

Future<int> userVersion(LocalDatabase db) async =>
    (await db.customSelect('PRAGMA user_version').getSingle()).read<int>('user_version');

/// Writes to [file] the database an app at schema [version] left behind, with
/// one queued write (`/v1/a`) in it. [open] opens it encrypted, for example.
Future<void> writeOldDatabase(File file, {required int version, QueryExecutor Function()? open}) async {
  final old = LocalDatabase.forTesting(open?.call() ?? NativeDatabase(file));
  await old.customStatement(
    "INSERT INTO outbox_items (path, method, status, created_at) VALUES ('/v1/a', 'POST', 'pending', 0)",
  );
  for (var v = old.schemaVersion; v > version; v--) {
    for (final statement in schemaAdditions[v]!) {
      await old.customStatement(statement);
    }
  }
  await old.customStatement('PRAGMA user_version = $version');
  await old.close();
}
