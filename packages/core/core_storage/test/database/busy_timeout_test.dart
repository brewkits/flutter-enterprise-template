import 'dart:io';

import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/database_key_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _Keys extends Fake implements DatabaseKeyProvider {
  @override
  Future<String> getMasterKey() async => 'k';
}

void main() {
  test('the database waits for a lock held by another isolate instead of failing at once', () async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final row = await db.customSelect('PRAGMA busy_timeout').getSingle();

    expect(row.data.values.single, greaterThanOrEqualTo(5000));
  });

  test('it waits in real time, also while a profiler interrupts the pauses of SQLite', () async {
    final dir = await Directory.systemTemp.createTemp('busy');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    LocalDatabase open() => LocalDatabase.forTesting(openEncryptedConnection(_Keys(), databaseFile: () async => file));
    final (one, other) = (open(), open());
    addTearDown(one.close);
    addTearDown(other.close);
    await one.customSelect('SELECT 1').get();
    await other.customSelect('SELECT 1').get();

    late Future<void> waiting;
    await one.transaction(() async {
      await one.customStatement('PRAGMA user_version');
      waiting = other.customStatement('DELETE FROM outbox_items');
      // Far longer than the 65 ms that 5000 came to on Linux.
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await waiting;
  });
}
