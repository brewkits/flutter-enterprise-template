import 'package:feature_cockpit/domain/cockpit_models.dart';
import 'package:flutter_base_core/storage/database/daos/outbox_dao.dart';
import 'package:injectable/injectable.dart';

/// Every row of the base outbox, live, as the cockpit shows it.
abstract class OutboxFeed {
  Stream<List<OutboxRow>> watch();
}

@LazySingleton(as: OutboxFeed)
class DaoOutboxFeed implements OutboxFeed {
  DaoOutboxFeed(this._dao);

  final OutboxDao _dao;

  static const statuses = ['pending', 'failed', 'syncing', 'rejected', 'dead_letter', 'cancelled'];

  @override
  Stream<List<OutboxRow>> watch() => _dao
      .watchByStatuses(statuses)
      .map(
        (items) => [
          for (final i in items)
            OutboxRow(
              id: i.id,
              method: i.method,
              path: i.path,
              status: i.status,
              retries: i.retryCount,
              group: i.groupKey,
              lastError: i.lastError,
              account: i.accountId,
            ),
        ],
      );
}
