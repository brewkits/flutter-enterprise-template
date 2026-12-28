import 'package:core_network/outbox_monitor.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LocalDatabase db;
  late OutboxDao dao;

  setUp(() {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    dao = OutboxDao(db);
  });
  tearDown(() => db.close());

  Future<int> add(String path, {String status = 'pending', String? group, String? account}) => dao.insertItem(
    OutboxItemsCompanion.insert(path: path, method: 'POST', status: Value(status), groupKey: Value(group), accountId: Value(account)),
  );

  test('a group is watched in order while it changes', () async {
    final seen = <List<String>>[];
    final sub = dao.watchGroup('order-1').listen((rows) => seen.add([for (final r in rows) '${r.path} ${r.status}']));
    await pumpEventQueue();
    final id = await add('/a', group: 'order-1');
    await add('/other', group: 'order-2');
    await add('/b', group: 'order-1');
    await dao.updateStatus(id, 'failed', retryCount: 2, nextRetry: DateTime(2030), lastError: 'HTTP 500');
    await pumpEventQueue();
    expect(seen.first, isEmpty);
    expect(seen.last, ['/a failed', '/b pending']);
    final row = (await dao.getItemsByStatus('failed')).single;
    expect((row.retryCount, row.lastError), (2, 'HTTP 500'));

    // What is not given stays.
    await dao.updateStatus(id, 'pending');
    expect((await dao.getItemsByStatuses(['pending'])).first.retryCount, 2);
    await sub.cancel();
  });

  test('the monitor watches what needs attention', () async {
    final monitor = OutboxMonitor(db);
    final counts = <int>[];
    final sub = monitor.watchAttention().listen((items) => counts.add(items.length));
    await pumpEventQueue();
    await add('/lost', status: 'dead_letter');
    await add('/refused', status: 'rejected');
    await add('/waiting');
    await pumpEventQueue();
    expect(counts.last, 2);
    final refused = (await monitor.getRejected()).single;
    expect(refused.path, '/refused');
    expect('$refused', allOf(contains('/refused'), contains('rejected')));
    await sub.cancel();
  });

  test('clearing every table leaves nothing', () async {
    await add('/a');
    await ApiCacheDao(db).put('k', 'v');
    await db.clearAllTables();
    expect(await dao.getItemsByStatus('pending'), isEmpty);
    expect(await ApiCacheDao(db).get('k'), isNull);
  });
}
