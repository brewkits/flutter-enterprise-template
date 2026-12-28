import 'package:core_network/outbox_account.dart';
import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:core_utils/log_util.dart';
import 'package:injectable/injectable.dart';

/// Lightweight monitor for inspecting and managing outbox items that need a
/// human: `rejected` (the server permanently refused them), `dead_letter`
/// (they exceeded the maximum retry count — 10 attempts — and were parked by
/// [OutboxSyncWorker]) and `cancelled` (never sent, because an earlier
/// request of their dependency group was rejected or dead-lettered).
///
/// Usage:
/// ```dart
/// final monitor = di<OutboxMonitor>();
/// final deadLetters = await monitor.getDeadLetters();
/// for (final item in deadLetters) {
///   Log.d('Dead letter: ${item.path} (${item.retryCount} retries)');
///   await monitor.purge(item.id);
/// }
/// ```
@lazySingleton
class OutboxMonitor {
  OutboxMonitor(this._db, {OutboxAccount? account}) : _account = account {
    _outboxDao = _db.outboxDao;
  }

  final LocalDatabase _db;
  late final OutboxDao _outboxDao;

  /// When given, only the signed-in account's rows are listed (none while
  /// nobody is signed in): another account's failed writes, payloads
  /// included, are neither shown nor purged nor resubmitted.
  final OutboxAccount? _account;

  /// The account to filter by, [_noAccount] when nobody is signed in, or
  /// null for no filter (no [OutboxAccount] given).
  Future<String?> _scope() async {
    final account = _account;
    if (account == null) return null;
    return await account.active() ?? _noAccount;
  }

  /// Matches no row: rows are stamped `user:` or `session:`.
  static const _noAccount = 'none:signed-out';

  /// Returns all outbox items with `status = 'dead_letter'` (retries exhausted).
  Future<List<OutboxDeadLetterItem>> getDeadLetters() async {
    final items = await _outboxDao.getItemsByStatus('dead_letter', account: await _scope());
    return items.map(_map).toList();
  }

  /// Items the server permanently refused (`status = 'rejected'`, HTTP 4xx).
  /// These were previously deleted silently; they are now kept so the user and
  /// support can see that an action (e.g. a transfer) did NOT go through.
  Future<List<OutboxDeadLetterItem>> getRejected() async {
    final items = await _outboxDao.getItemsByStatus('rejected', account: await _scope());
    return items.map(_map).toList();
  }

  /// Everything that needs a human: rejected, dead-letter and cancelled,
  /// oldest first.
  Future<List<OutboxDeadLetterItem>> getAttention() async {
    final items = await _outboxDao.getItemsByStatuses(
      _attentionStatuses,
      account: await _scope(),
    );
    return items.map(_map).toList();
  }

  /// Live view of [getAttention] for a support / "failed actions" screen.
  /// The account is read when the stream is listened to.
  Stream<List<OutboxDeadLetterItem>> watchAttention() =>
      Stream.fromFuture(_scope()).asyncExpand(
        (account) => _outboxDao
            .watchByStatuses(_attentionStatuses, account: account)
            .map((items) => items.map(_map).toList()),
      );

  static const List<String> _attentionStatuses = [
    'rejected',
    'dead_letter',
    'cancelled',
  ];

  OutboxDeadLetterItem _map(OutboxItem item) => OutboxDeadLetterItem(
    id: item.id,
    path: item.path,
    method: item.method,
    payload: item.payload,
    retryCount: item.retryCount,
    createdAt: item.createdAt,
    idempotencyKey: item.idempotencyKey,
    traceId: item.traceId,
    status: item.status,
    lastError: item.lastError,
    groupKey: item.groupKey,
  );

  /// Returns the current count of dead-letter items.
  Future<int> getDeadLetterCount() async {
    final items = await getDeadLetters();
    return items.length;
  }

  /// Removes a dead-letter item by [id] after it has been reviewed/handled.
  Future<void> purge(int id) async {
    await _outboxDao.deleteItem(id);
    Log.d('OutboxMonitor: Purged dead-letter item $id');
  }

  /// Removes all dead-letter items. Use with caution.
  Future<void> purgeAll() async {
    final items = await getDeadLetters();
    for (final item in items) {
      await _outboxDao.deleteItem(item.id);
    }
    Log.d('OutboxMonitor: Purged ${items.length} dead-letter items');
  }

  /// Resubmits a dead-letter item by resetting its retry count and status.
  Future<void> resubmit(int id) async {
    await _outboxDao.updateStatus(
      id,
      'pending',
      retryCount: 0,
      nextRetry: DateTime.now(),
    );
    Log.d('OutboxMonitor: Resubmitted dead-letter item $id');
  }

  /// Resubmits all dead-letter items to allow retry processing.
  Future<void> resubmitAll() async {
    final items = await getDeadLetters();
    for (final item in items) {
      await resubmit(item.id);
    }
    Log.d('OutboxMonitor: Resubmitted ${items.length} dead-letter items');
  }
}

/// Immutable representation of a dead-letter outbox item for external
/// consumption (e.g., developer dashboards, support tooling).
class OutboxDeadLetterItem {
  const OutboxDeadLetterItem({
    required this.id,
    required this.path,
    required this.method,
    required this.retryCount,
    required this.createdAt,
    this.payload,
    this.idempotencyKey,
    this.traceId,
    this.status = 'dead_letter',
    this.lastError,
    this.groupKey,
  });

  final int id;
  final String path;
  final String method;
  final String? payload;
  final int retryCount;
  final DateTime createdAt;
  final String? idempotencyKey;
  final String? traceId;

  /// `rejected`, `dead_letter` or `cancelled`.
  final String status;

  /// Short reason of the last failure, e.g. `HTTP 422 wall.001 Insufficient funds`.
  final String? lastError;

  /// Dependency group of the request, if it had one.
  final String? groupKey;

  @override
  String toString() =>
      'OutboxDeadLetterItem(id=$id, path=$path, method=$method, '
      'status=$status, retries=$retryCount, created=$createdAt, '
      'lastError=$lastError)';
}
