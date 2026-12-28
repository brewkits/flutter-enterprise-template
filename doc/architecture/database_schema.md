# Local Database and Schema Changes

The Drift database implementation lives in `packages/core/core_storage/lib/database/app_database.dart`; table and DAO definitions live beside it. This page records the migration workflow. The Dart source is authoritative for the current schema.

## Database configuration

The application opens its local database through the database provider and configured migration strategy. Review `app_database.dart` and `database_key_provider.dart` before changing connection, encryption, or key-management behavior.

## Add or change a table

1. Define the table in the database package and register it in `@DriftDatabase`.
2. Update DAOs and repository mappings that use the table.
3. Increment `schemaVersion` and add an upgrade migration for existing installations.
4. Preserve existing migration behavior; do not edit a released migration in place.
5. Regenerate Drift code with the repository's code-generation command.
6. Add tests for fresh creation, upgrade from supported versions, and data preservation.

## Migration safety

Migrations run on user data. Review destructive operations, defaults for new non-null columns, index changes, and rollback expectations. Test each supported upgrade path using representative schema snapshots. A successful fresh-install test does not validate an upgrade.

## Testing

Use an in-memory database for isolated DAO tests where possible. Keep schema snapshots under the database package's migration test resources if the repository uses them. Verify that test fixtures match the current `schemaVersion`.

## References

- [`app_database.dart`](../../packages/core/core_storage/lib/database/app_database.dart)
- [`database_key_provider.dart`](../../packages/core/core_storage/lib/database/database_key_provider.dart)
- [Drift documentation](https://drift.simonbinder.eu/)
