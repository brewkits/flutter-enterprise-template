import 'package:core_network/outbox_monitor.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockLocalDatabase extends Mock implements LocalDatabase {}
class MockOutboxDao extends Mock implements OutboxDao {}

void main() {
  late MockLocalDatabase mockDb;
  late MockOutboxDao mockOutboxDao;
  late OutboxMonitor outboxMonitor;

  setUpAll(() {
    registerFallbackValue(DateTime.now());
  });

  setUp(() {
    mockDb = MockLocalDatabase();
    mockOutboxDao = MockOutboxDao();
    when(() => mockDb.outboxDao).thenReturn(mockOutboxDao);
    outboxMonitor = OutboxMonitor(mockDb);
  });

  group('OutboxMonitor Tests —', () {
    final mockItem1 = OutboxItem(
      id: 1,
      path: '/v1/users',
      method: 'POST',
      payload: '{"name": "Alice"}',
      retryCount: 10,
      createdAt: DateTime.now(),
      status: 'dead_letter',
      idempotencyKey: 'key1',
      traceId: 'trace1',
    );

    final mockItem2 = OutboxItem(
      id: 2,
      path: '/v1/posts',
      method: 'POST',
      payload: '{"title": "Post"}',
      retryCount: 10,
      createdAt: DateTime.now(),
      status: 'dead_letter',
      idempotencyKey: 'key2',
      traceId: 'trace2',
    );

    test('getDeadLetters returns mapped items from DAO', () async {
      when(() => mockOutboxDao.getItemsByStatus('dead_letter'))
          .thenAnswer((_) async => [mockItem1, mockItem2]);

      final deadLetters = await outboxMonitor.getDeadLetters();

      expect(deadLetters, hasLength(2));
      expect(deadLetters[0].id, 1);
      expect(deadLetters[0].path, '/v1/users');
      expect(deadLetters[0].method, 'POST');
      expect(deadLetters[0].payload, '{"name": "Alice"}');
      expect(deadLetters[0].retryCount, 10);
      expect(deadLetters[0].idempotencyKey, 'key1');
      expect(deadLetters[0].traceId, 'trace1');

      expect(deadLetters[1].id, 2);
      expect(deadLetters[1].path, '/v1/posts');
    });

    test('getDeadLetterCount returns count of dead letters', () async {
      when(() => mockOutboxDao.getItemsByStatus('dead_letter'))
          .thenAnswer((_) async => [mockItem1]);

      final count = await outboxMonitor.getDeadLetterCount();

      expect(count, 1);
    });

    test('purge deletes item by ID via DAO', () async {
      when(() => mockOutboxDao.deleteItem(1)).thenAnswer((_) async => 1);

      await outboxMonitor.purge(1);

      verify(() => mockOutboxDao.deleteItem(1)).called(1);
    });

    test('purgeAll deletes all items returned by DAO', () async {
      when(() => mockOutboxDao.getItemsByStatus('dead_letter'))
          .thenAnswer((_) async => [mockItem1, mockItem2]);
      when(() => mockOutboxDao.deleteItem(any())).thenAnswer((_) async => 1);

      await outboxMonitor.purgeAll();

      verify(() => mockOutboxDao.deleteItem(1)).called(1);
      verify(() => mockOutboxDao.deleteItem(2)).called(1);
    });

    test('resubmit resets status and retryCount of item via DAO', () async {
      when(() => mockOutboxDao.updateStatus(
            any(),
            any(),
            retryCount: any(named: 'retryCount'),
            nextRetry: any(named: 'nextRetry'),
          )).thenAnswer((_) async {});

      await outboxMonitor.resubmit(1);

      verify(() => mockOutboxDao.updateStatus(
            1,
            'pending',
            retryCount: 0,
            nextRetry: any(named: 'nextRetry'),
          )).called(1);
    });

    test('resubmitAll resets status and retryCount of all items returned by DAO', () async {
      when(() => mockOutboxDao.getItemsByStatus('dead_letter'))
          .thenAnswer((_) async => [mockItem1, mockItem2]);
      when(() => mockOutboxDao.updateStatus(
            any(),
            any(),
            retryCount: any(named: 'retryCount'),
            nextRetry: any(named: 'nextRetry'),
          )).thenAnswer((_) async {});

      await outboxMonitor.resubmitAll();

      verify(() => mockOutboxDao.updateStatus(
            1,
            'pending',
            retryCount: 0,
            nextRetry: any(named: 'nextRetry'),
          )).called(1);
      verify(() => mockOutboxDao.updateStatus(
            2,
            'pending',
            retryCount: 0,
            nextRetry: any(named: 'nextRetry'),
          )).called(1);
    });
  });
}
