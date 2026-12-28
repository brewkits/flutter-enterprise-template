import 'dart:io';

import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/database_key_provider.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/old_database.dart';

class _Keys extends Fake implements DatabaseKeyProvider {
  @override
  Future<String> getMasterKey() async => 'k';
}

/// As the app opens it. Its own function, because drift sends what the
/// callback captures to another isolate.
QueryExecutor _encrypted(File file, DatabaseKeyProvider keys) =>
    openEncryptedConnection(keys, databaseFile: () async => file);

/// Copies the database's files after every statement that changes it. Each
/// copy is what a restarted app finds when it was killed at that moment: what
/// SQLite still held in memory is not in the files.
class _Snapshots extends QueryInterceptor {
  _Snapshots(this.source, this.into);

  final File source;
  final Directory into;
  int count = 0;

  Future<T> _after<T>(Future<T> statement) async {
    final result = await statement;
    final dir = await Directory('${into.path}/${count++}').create();
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final file = File('${source.path}$suffix');
      if (file.existsSync()) await file.copy('${dir.path}/db.sqlite$suffix');
    }
    return result;
  }

  /// Drift runs the upgrade on the connection below the interceptor.
  @override
  Future<bool> ensureOpen(QueryExecutor executor, QueryExecutorUser user) =>
      executor.ensureOpen(_UpgradeSeenBy(this, user));

  @override
  Future<void> runCustom(QueryExecutor executor, String statement, List<Object?> args) =>
      _after(executor.runCustom(statement, args));

  @override
  Future<void> commitTransaction(TransactionExecutor inner) => _after(inner.send());
}

class _UpgradeSeenBy implements QueryExecutorUser {
  _UpgradeSeenBy(this.interceptor, this.user);

  final QueryInterceptor interceptor;
  final QueryExecutorUser user;

  @override
  int get schemaVersion => user.schemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) =>
      user.beforeOpen(executor.interceptWith(interceptor), details);
}

/// An app that is killed while its database is being upgraded must still
/// open it at the next start: a step that ran is not run again.
void main() {
  for (final from in [1, 4, 8, 9]) {
    test('killed after any statement of the upgrade from v$from: the next start finishes it', () async {
      final dir = await Directory.systemTemp.createTemp('migration_killed');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/db.sqlite');
      await writeOldDatabase(file, version: from);

      final snapshots = _Snapshots(file, dir);
      final upgrading = LocalDatabase.forTesting(NativeDatabase(file).interceptWith(snapshots));
      await upgrading.customSelect('SELECT 1').get();
      await upgrading.close();
      expect(snapshots.count, greaterThan(3), reason: 'the upgrade was not seen');

      for (var i = 0; i < snapshots.count; i++) {
        final restarted = LocalDatabase.forTesting(NativeDatabase(File('${dir.path}/$i/db.sqlite')));
        try {
          expect(await userVersion(restarted), restarted.schemaVersion, reason: 'killed after statement $i');
          expect((await restarted.select(restarted.outboxItems).get()).single.path, '/v1/a');
          await restarted.select(restarted.isolateLeases).get();
        } finally {
          await restarted.close();
        }
      }
    });
  }

  test('the app and the background sync upgrade the same old file together: both end up working', () async {
    for (var round = 0; round < 10; round++) {
      final dir = await Directory.systemTemp.createTemp('migration_together');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/db.sqlite');
      final keys = _Keys();
      await writeOldDatabase(file, version: 1, open: () => _encrypted(file, keys));

      final both = [for (var i = 0; i < 2; i++) LocalDatabase.forTesting(_encrypted(file, keys))];
      await Future.wait(both.map((db) => db.customSelect('SELECT 1').get()));
      for (final db in both) {
        expect(await userVersion(db), db.schemaVersion);
        expect((await db.select(db.outboxItems).get()).single.path, '/v1/a');
        await db.close();
      }
    }
  });
}
