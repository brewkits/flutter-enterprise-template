import 'package:drift/drift.dart';

/// Purposes a user turned off (see `OutboxItems.purpose`). In the same
/// database as the outbox, so turning one off and removing its waiting rows
/// is one transaction.
@DataClassName('OutboxPurposeOff')
class OutboxPurposesOff extends Table {
  /// The account that turned it off (`OutboxItems.accountId`); empty in an
  /// app that does not record accounts.
  TextColumn get accountId => text()();

  TextColumn get purpose => text()();

  @override
  Set<Column> get primaryKey => {accountId, purpose};
}
