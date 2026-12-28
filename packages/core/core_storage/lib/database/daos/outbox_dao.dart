import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/tables/outbox_items.dart';
import 'package:core_storage/database/tables/outbox_purposes_off.dart';
import 'package:drift/drift.dart';
import 'package:injectable/injectable.dart';

part 'outbox_dao.g.dart';

@DriftAccessor(tables: [OutboxItems, OutboxPurposesOff])
@singleton
class OutboxDao extends DatabaseAccessor<LocalDatabase> with _$OutboxDaoMixin {
  OutboxDao(super.db);

  /// Adds a request to the outbox. Throws an [OutboxPurposeOffException], and
  /// adds nothing, when its purpose is turned off.
  Future<int> insertItem(OutboxItemsCompanion item) {
    final purpose = item.purpose.present ? item.purpose.value : null;
    if (purpose == null) return into(outboxItems).insert(item);
    return transaction(() async {
      // Written before the check, to hold the write lock: another connection
      // cannot turn the purpose off in between.
      final id = await into(outboxItems).insert(item);
      final account = item.accountId.present ? item.accountId.value : null;
      if (await isPurposeOff(purpose, account: account)) throw OutboxPurposeOffException(purpose);
      return id;
    });
  }

  /// Whether [account] turned [purpose] off. Without an account it is not
  /// known who asks, so it is off as soon as anyone on this device did it.
  Future<bool> isPurposeOff(String purpose, {String? account}) async {
    final off = await (select(outboxPurposesOff)
          ..where((t) => t.purpose.equals(purpose) & _offFor(t, account))
          ..limit(1))
        .getSingleOrNull();
    return off != null;
  }

  static Expression<bool> _offFor($OutboxPurposesOffTable t, String? account) =>
      account == null ? const Constant(true) : t.accountId.equals(account);

  /// Turns [purpose] off for [account] and deletes its rows, all at once.
  /// Returns how many rows were deleted.
  ///
  /// Every status goes: a `syncing` row, so that the worker sending it cannot
  /// put it back when the request fails, and a `dead_letter` one, which could
  /// be resubmitted. Later rows of the same groups are `cancelled`.
  Future<int> turnOffPurpose(String purpose, {String? account}) => transaction(() async {
        await into(outboxPurposesOff).insertOnConflictUpdate(
          OutboxPurposesOffCompanion.insert(accountId: account ?? '', purpose: purpose),
        );
        final removed = await (delete(outboxItems)
              ..where((t) => t.purpose.equals(purpose) & _ofAccount(t, account)))
            .goAndReturn();
        for (final row in removed) {
          final group = row.groupKey;
          if (group == null || !_openStatuses.contains(row.status)) continue;
          await cancelGroupAfter(
            afterId: row.id,
            groupKey: group,
            account: account,
            reason: 'Cancelled: "$purpose", which an earlier request of group $group was for, was turned off',
          );
        }
        return removed.length;
      });

  /// Accepts requests of [purpose] for [account] again.
  Future<void> turnOnPurpose(String purpose, {String? account}) =>
      (delete(outboxPurposesOff)..where((t) => t.purpose.equals(purpose) & _offFor(t, account))).go();

  /// Whether row [id] still exists and [owner] still has it claimed.
  Future<bool> holdsClaim(int id, String owner) async => await _claim(id, owner).getSingleOrNull() != null;

  /// Emits when [owner] no longer holds row [id]. Only changes made
  /// through this database object are noticed, not those of another isolate.
  Stream<void> claimLost(int id, String owner) =>
      _claim(id, owner).watchSingleOrNull().where((row) => row == null);

  SimpleSelectStatement<$OutboxItemsTable, OutboxItem> _claim(int id, String owner) =>
      select(outboxItems)..where((t) => t.id.equals(id) & t.lockedBy.equals(owner));

  /// Statuses a worker may still act on. `rejected` and `dead_letter` are
  /// final and wait for the user (see OutboxMonitor).
  static const _openStatuses = ['pending', 'failed', 'syncing'];

  /// Claims the oldest open row for [owner], if it may be sent now, and
  /// returns it. Returns `null` when the queue is empty or its oldest row must
  /// not be sent yet:
  ///
  /// - a `failed` row whose `nextRetryAt` is still in the future, or
  /// - a `syncing` row whose lease, held by another worker, has not run out.
  ///
  /// Only the oldest open row is ever claimed, so rows are delivered in the
  /// order the user created them: a later write never overtakes an earlier
  /// one that is waiting to be retried.
  ///
  /// The claim is a conditional update inside a transaction, so when the app
  /// and the background task both run a worker on the same database, only one
  /// of them gets the row. A `syncing` row whose lease expired (its worker was
  /// killed), or that has no lease at all (left by an app version before
  /// leases), is claimed again.
  ///
  /// With [account], only rows of that account (and rows queued before
  /// accounts were recorded) are considered: another account's rows wait,
  /// untouched, until that account signs in again.
  Future<OutboxItem?> claimNext({
    required String owner,
    required Duration lease,
    String? account,
    DateTime? now,
  }) {
    return transaction(() async {
      final at = now ?? DateTime.now();
      final head = await (select(outboxItems)
            ..where(
              (t) => t.status.isIn(_openStatuses) & _ofAccount(t, account),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.id)])
            ..limit(1))
          .getSingleOrNull();
      if (head == null || !_mayClaim(head, at)) return null;

      final expectedOwner = head.lockedBy;
      final claimed = await (update(outboxItems)
            ..where(
              (t) =>
                  t.id.equals(head.id) &
                  t.status.equals(head.status) &
                  (expectedOwner == null
                      ? t.lockedBy.isNull()
                      : t.lockedBy.equals(expectedOwner)),
            ))
          .write(
            OutboxItemsCompanion(
              status: const Value('syncing'),
              lockedBy: Value(owner),
              lockedUntil: Value(at.add(lease)),
            ),
          );
      if (claimed != 1) return null;

      return (select(outboxItems)..where((t) => t.id.equals(head.id)))
          .getSingle();
    });
  }

  /// Rows of [account], plus rows that predate accounts (null). No filter
  /// when [account] is null.
  static Expression<bool> _ofAccount($OutboxItemsTable t, String? account) =>
      account == null
          ? const Constant(true)
          : t.accountId.isNull() | t.accountId.equals(account);

  static bool _mayClaim(OutboxItem item, DateTime at) {
    switch (item.status) {
      case 'pending':
        return true;
      case 'failed':
        final next = item.nextRetryAt;
        return next == null || !next.isAfter(at);
      case 'syncing':
        final until = item.lockedUntil;
        return until == null || until.isBefore(at);
      default:
        return false;
    }
  }

  /// Deletes a row this worker sent successfully. Does nothing, and returns
  /// `false`, if [owner] no longer holds the claim.
  /// Makes rows that wait for a retry due now. Called when the network comes
  /// back: their last failure was most likely the missing network, and they
  /// should not sit out a backoff of up to ten minutes. Their retry count is
  /// kept, so the dead-letter budget still holds. Returns how many rows.
  Future<int> retryFailedNow() => (update(outboxItems)
        ..where((t) => t.status.equals('failed') & t.nextRetryAt.isNotNull()))
      .write(const OutboxItemsCompanion(nextRetryAt: Value(null)));

  Future<bool> completeClaim(int id, String owner) async {
    final deleted = await (delete(outboxItems)
          ..where((t) => t.id.equals(id) & t.lockedBy.equals(owner)))
        .go();
    return deleted == 1;
  }

  /// Ends [owner]'s claim on a row and records the outcome. Does nothing, and
  /// returns `false`, if [owner] no longer holds the claim (its lease ran out
  /// and another worker took the row over).
  Future<bool> releaseClaim(
    int id,
    String owner, {
    required String status,
    int? retryCount,
    DateTime? nextRetry,
    String? lastError,
  }) async {
    final updated = await (update(outboxItems)
          ..where((t) => t.id.equals(id) & t.lockedBy.equals(owner)))
        .write(
          OutboxItemsCompanion(
            status: Value(status),
            lockedBy: const Value(null),
            lockedUntil: const Value(null),
            retryCount:
                retryCount != null ? Value(retryCount) : const Value.absent(),
            nextRetryAt:
                nextRetry != null ? Value(nextRetry) : const Value.absent(),
            lastError:
                lastError != null ? Value(lastError) : const Value.absent(),
          ),
        );
    return updated == 1;
  }

  /// Cancels the open rows of [groupKey] created after row [afterId], because
  /// that row will never be delivered. Returns how many rows were cancelled.
  ///
  /// Rows are claimed strictly oldest first, so no later row of the group can
  /// be `syncing` while [afterId] is still being handled.
  ///
  /// With [account], another account's rows under the same key are left alone.
  Future<int> cancelGroupAfter({
    required int afterId,
    required String groupKey,
    required String reason,
    String? account,
  }) {
    return (update(outboxItems)
          ..where(
            (t) =>
                t.groupKey.equals(groupKey) &
                t.id.isBiggerThanValue(afterId) &
                _ofAccount(t, account) &
                t.status.isIn(const ['pending', 'failed']),
          ))
        .write(
          OutboxItemsCompanion(
            status: const Value('cancelled'),
            lastError: Value(reason),
          ),
        );
  }

  /// Gives rows queued before accounts were recorded (no `account_id`) to
  /// [account], so a later session of another account does not send them.
  /// Returns how many rows it took.
  Future<int> assignUnowned(String account) =>
      (update(outboxItems)..where((t) => t.accountId.isNull()))
          .write(OutboxItemsCompanion(accountId: Value(account)));

  /// Whether [groupKey] still has rows waiting to be sent.
  Future<bool> hasOpenInGroup(String groupKey, {String? account}) async {
    final row = await (select(outboxItems)
          ..where(
            (t) =>
                t.groupKey.equals(groupKey) &
                t.status.isIn(_openStatuses) &
                // Another account's held rows must not hold this one back.
                _ofAccount(t, account),
          )
          ..limit(1))
        .getSingleOrNull();
    return row != null;
  }

  /// Whose rows of [groupKey] wait to be sent. Null when there are none, or
  /// when they are not all of one account.
  Future<String?> accountOfOpenGroup(String groupKey) async {
    final owner = outboxItems.accountId;
    final rows =
        await (selectOnly(outboxItems, distinct: true)
              ..addColumns([owner])
              ..where(outboxItems.groupKey.equals(groupKey) & outboxItems.status.isIn(_openStatuses)))
            .get();
    return rows.length == 1 ? rows.single.read(owner) : null;
  }

  /// All rows of [groupKey], oldest first (any status).
  Stream<List<OutboxItem>> watchGroup(String groupKey) {
    return (select(outboxItems)
          ..where((t) => t.groupKey.equals(groupKey))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  Future<void> updateStatus(
    int id,
    String status, {
    int? retryCount,
    DateTime? nextRetry,
    String? lastError,
  }) {
    return (update(outboxItems)..where((t) => t.id.equals(id))).write(
      OutboxItemsCompanion(
        status: Value(status),
        retryCount: retryCount != null
            ? Value(retryCount)
            : const Value.absent(),
        nextRetryAt: nextRetry != null
            ? Value(nextRetry)
            : const Value.absent(),
        lastError: lastError != null
            ? Value(lastError)
            : const Value.absent(),
      ),
    );
  }

  Future<void> deleteItem(int id) =>
      (delete(outboxItems)..where((t) => t.id.equals(id))).go();

  Future<List<OutboxItem>> getItemsByStatuses(
    List<String> statuses, {
    String? account,
  }) {
    return (select(outboxItems)
          ..where((t) => t.status.isIn(statuses) & _ofAccount(t, account))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  Stream<List<OutboxItem>> watchByStatuses(
    List<String> statuses, {
    String? account,
  }) {
    return (select(outboxItems)
          ..where((t) => t.status.isIn(statuses) & _ofAccount(t, account))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  /// The items with [status], of [account] if given.
  Future<List<OutboxItem>> getItemsByStatus(String status, {String? account}) {
    return (select(outboxItems)
          ..where((t) => t.status.equals(status) & _ofAccount(t, account)))
        .get();
  }
}

/// A request was not queued or sent, because the user turned its purpose off.
class OutboxPurposeOffException implements Exception {
  const OutboxPurposeOffException(this.purpose);

  final String purpose;

  @override
  String toString() => 'OutboxPurposeOffException: "$purpose" is turned off';
}
