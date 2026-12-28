import 'package:drift/drift.dart';

class Users extends Table {
  IntColumn get id => integer()();
  TextColumn get email => text().unique()();
  TextColumn get name => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
