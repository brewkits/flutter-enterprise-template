import 'package:drift/drift.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_core/storage/database/database_key_provider.dart';
import 'package:injectable/injectable.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

part 'quay_database.g.dart';

@DataClassName('ShiftRow')
class Shifts extends Table {
  TextColumn get id => text()();
  TextColumn get stallId => text()();
  DateTimeColumn get openedAt => dateTime()();
  DateTimeColumn get closedAt => dateTime().nullable()();

  /// Whose shift it is (`OutboxAccount`): a till shared by two cashiers
  /// shows each only their own. Null for shifts from before schema 2, until
  /// the next account to open Quầy takes them.
  TextColumn get accountId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The menu as last read from the server, so the stall can sell offline.
@DataClassName('MenuItemRow')
class MenuItems extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get priceMinor => integer()();
  IntColumn get stock => integer()();
  IntColumn get version => integer()();
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('OrderRow')
class Orders extends Table {
  /// Created on the device (UUID), so it exists before the server knows it.
  TextColumn get id => text()();
  TextColumn get shiftId => text()();
  TextColumn get stallId => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get totalMinor => integer()();

  /// `OrderStatus.name`.
  TextColumn get status => text()();
  TextColumn get reason => text().nullable()();

  /// Whose sale it is; see [Shifts.accountId].
  TextColumn get accountId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('OrderLineRow')
class OrderLines extends Table {
  TextColumn get orderId => text()();
  TextColumn get itemId => text()();
  TextColumn get name => text()();
  IntColumn get qty => integer()();
  IntColumn get unitPriceMinor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {orderId, itemId};
}

/// Quầy's own tables, in their own encrypted file (`quay.sqlite`), with the
/// base master key (`openFeatureDatabase`). The outbox stays in the base
/// database: Quầy only adds the order records it shows at the counter.
@DriftDatabase(tables: [Shifts, MenuItems, Orders, OrderLines])
@lazySingleton
class QuayDatabase extends _$QuayDatabase {
  QuayDatabase(DatabaseKeyProvider keys) : super(openFeatureDatabase(keys, 'quay'));

  @visibleForTesting
  QuayDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, _, to) => upgradeAtomically(
      this,
      to: to,
      steps: (from) async {
        if (from < 2) {
          await m.addColumn(shifts, shifts.accountId);
          await m.addColumn(orders, orders.accountId);
        }
      },
    ),
  );

  @disposeMethod
  Future<void> dispose() => close();
}
