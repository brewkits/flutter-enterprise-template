// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'outbox_dao.dart';

// ignore_for_file: type=lint
mixin _$OutboxDaoMixin on DatabaseAccessor<LocalDatabase> {
  $OutboxItemsTable get outboxItems => attachedDatabase.outboxItems;
  $OutboxPurposesOffTable get outboxPurposesOff =>
      attachedDatabase.outboxPurposesOff;
  OutboxDaoManager get managers => OutboxDaoManager(this);
}

class OutboxDaoManager {
  final _$OutboxDaoMixin _db;
  OutboxDaoManager(this._db);
  $$OutboxItemsTableTableManager get outboxItems =>
      $$OutboxItemsTableTableManager(_db.attachedDatabase, _db.outboxItems);
  $$OutboxPurposesOffTableTableManager get outboxPurposesOff =>
      $$OutboxPurposesOffTableTableManager(
        _db.attachedDatabase,
        _db.outboxPurposesOff,
      );
}
