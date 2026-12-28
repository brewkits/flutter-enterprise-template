import 'dart:io';

import 'package:core_storage/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/old_database.dart';

Future<Map<String, List<String>>> _schema(LocalDatabase db) async {
  final tables = await db
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name")
      .get();
  return {
    for (final t in tables)
      t.read<String>('name'): [
        for (final c in await db.customSelect("PRAGMA table_info('${t.read<String>('name')}')").get())
          '${c.read<String>('name')} ${c.read<String>('type')} notnull=${c.read<int>('notnull')}',
      ]..sort(),
  };
}

void main() {
  late Map<String, List<String>> fresh;
  late int latest;

  setUpAll(() async {
    final db = LocalDatabase.forTesting(NativeDatabase.memory());
    fresh = await _schema(db);
    latest = db.schemaVersion;
    await db.close();
  });

  test('the steps above cover every version up to the current one', () {
    expect(schemaAdditions.keys.reduce((a, b) => a > b ? a : b), latest, reason: 'add the new step to schemaAdditions');
  });

  for (final from in schemaAdditions.keys.map((added) => added - 1)) {
    test('a v$from database upgrades to the same schema as a fresh one and keeps its queued rows', () async {
      final dir = await Directory.systemTemp.createTemp('migration_v$from');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/db.sqlite');

      await writeOldDatabase(file, version: from);

      final upgraded = LocalDatabase.forTesting(NativeDatabase(file));
      addTearDown(upgraded.close);

      expect(await _schema(upgraded), fresh);
      expect(await userVersion(upgraded), latest);
      final rows = await upgraded.select(upgraded.outboxItems).get();
      expect(rows.single.path, '/v1/a');
    });
  }
}
