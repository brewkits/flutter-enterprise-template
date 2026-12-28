import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LocalDatabase db;
  late OutboxDao dao;

  setUp(() {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
    dao = db.outboxDao;
  });
  tearDown(() => db.close());

  Future<int> add(String path, {String? purpose, String status = 'pending', String? group, String? account = 'a'}) =>
      dao.insertItem(
        OutboxItemsCompanion.insert(
          path: path,
          method: 'POST',
          purpose: Value(purpose),
          status: Value(status),
          groupKey: Value(group),
          accountId: Value(account),
        ),
      );

  Future<List<String>> rows() async => [
    for (final r in await db.select(db.outboxItems).get()) '${r.path} ${r.status}',
  ];

  test('turning a purpose off removes its rows in every state, of that account only', () async {
    for (final status in ['pending', 'failed', 'syncing', 'rejected', 'dead_letter', 'cancelled']) {
      await add('/$status', purpose: 'habits', status: status);
    }
    await add('/before-accounts', purpose: 'habits', account: null);
    await add('/other-purpose', purpose: 'location');
    await add('/no-purpose');
    await add('/other-account', purpose: 'habits', account: 'b');

    expect(await dao.turnOffPurpose('habits', account: 'a'), 7);

    expect(await rows(), ['/other-purpose pending', '/no-purpose pending', '/other-account pending']);
  });

  test('a claimed row that was removed can be neither finished nor given back', () async {
    final id = await add('/a', purpose: 'habits');
    await dao.claimNext(owner: 'w', lease: const Duration(minutes: 5), account: 'a');
    expect(await dao.holdsClaim(id, 'w'), isTrue);

    await dao.turnOffPurpose('habits', account: 'a');

    expect(await dao.holdsClaim(id, 'w'), isFalse);
    expect(await dao.releaseClaim(id, 'w', status: 'failed'), isFalse);
    expect(await rows(), isEmpty);
  });

  test('later rows of the same group are cancelled, unless the removed one had already ended', () async {
    await add('/first', purpose: 'habits', group: 'g');
    await add('/then', group: 'g');
    await add('/not-mine', group: 'g', account: 'b');
    await add('/ended', purpose: 'habits', group: 'h', status: 'cancelled');
    await add('/unrelated', group: 'h');

    await dao.turnOffPurpose('habits', account: 'a');

    expect(await rows(), ['/then cancelled', '/not-mine pending', '/unrelated pending']);
  });

  test('a refused insert leaves nothing behind', () async {
    await dao.turnOffPurpose('habits', account: 'a');
    await dao.turnOffPurpose('habits', account: 'a');

    await expectLater(add('/a', purpose: 'habits'), throwsA(isA<OutboxPurposeOffException>()));
    expect(await rows(), isEmpty);
    await add('/b', purpose: 'habits', account: 'b');

    await dao.turnOnPurpose('habits', account: 'a');
    await add('/c', purpose: 'habits');
    expect(await rows(), ['/b pending', '/c pending']);
  });

  test('logging out keeps what was turned off; clearing every table does not', () async {
    await dao.turnOffPurpose('habits', account: 'a');
    await db.clearSessionData();
    expect(await dao.isPurposeOff('habits', account: 'a'), isTrue);
    await db.clearAllTables();
    expect(await dao.isPurposeOff('habits', account: 'a'), isFalse);
  });
}
