import 'dart:io';

import 'package:core_storage/database/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/old_database.dart';

/// v6 -> v7 adds `outbox_items.notice` and keeps the rows already queued.
void main() {
  test('a v6 database keeps its queued rows and gains the notice column', () async {
    final dir = await Directory.systemTemp.createTemp('migration_v7');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    await writeOldDatabase(file, version: 6);

    final upgraded = LocalDatabase.forTesting(NativeDatabase(file));
    addTearDown(upgraded.close);
    final columns = await upgraded.customSelect('PRAGMA table_info(outbox_items)').get();
    expect(columns.map((c) => c.data['name']), contains('notice'));
    final rows = await upgraded.select(upgraded.outboxItems).get();
    expect(rows.single.path, '/v1/a');
    expect(rows.single.notice, isNull);
    expect((await upgraded.customSelect('PRAGMA user_version').getSingle()).data.values.single, upgraded.schemaVersion);
  });
}
