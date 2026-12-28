import 'package:drift/drift.dart';

/// Work that only one isolate may do at a time (see `TokenRefreshLease`).
class IsolateLeases extends Table {
  TextColumn get name => text()();

  /// The holder; random per isolate.
  TextColumn get owner => text()();

  /// Epoch milliseconds after which anyone may take the lease.
  IntColumn get expiresAt => integer()();

  @override
  Set<Column> get primaryKey => {name};
}
