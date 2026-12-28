import 'dart:io';

import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:core_storage/database/daos/outbox_dao.dart';
import 'package:core_storage/database/database_key_provider.dart';
import 'package:core_storage/database/tables/api_cache_entries.dart';
import 'package:core_storage/database/tables/isolate_leases.dart';
import 'package:core_storage/database/tables/outbox_items.dart';
import 'package:core_storage/database/tables/outbox_purposes_off.dart';
import 'package:core_storage/database/tables/users.dart';
import 'package:core_utils/log_util.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Users, OutboxItems, ApiCacheEntries, IsolateLeases, OutboxPurposesOff],
  daos: [OutboxDao, ApiCacheDao],
)
@singleton
class LocalDatabase extends _$LocalDatabase {
  LocalDatabase(DatabaseKeyProvider this._keyProvider)
    : super(openEncryptedConnection(_keyProvider));

  /// Opens the schema on an arbitrary [QueryExecutor] (e.g.
  /// `NativeDatabase.memory()`), bypassing SQLCipher and the key provider.
  /// Intended for tests that need the real DAOs without a device.
  @visibleForTesting
  LocalDatabase.forTesting(super.executor) : _keyProvider = null;

  final DatabaseKeyProvider? _keyProvider;

  /// Closes the connection when get_it resets (tests, a headless background
  /// isolate), so the SQLite file is not left open and locked.
  @disposeMethod
  @override
  Future<void> close() => super.close();

  @override
  int get schemaVersion => 10;

  /// Clears all tables in the database (account deletion, security breach).
  Future<void> clearAllTables() => transaction(() async {
        for (final table in allTables) {
          await delete(table).go();
        }
      });

  /// Clears everything a session left, except the outbox and the purposes
  /// turned off (used on logout).
  ///
  /// Queued writes carry the account that made them (`account_id`) and are
  /// only sent for that account, so they can wait for it to sign in again:
  /// a user who logs out with writes not yet synced no longer loses them.
  /// What a user turned off stays off when they sign in again.
  Future<void> clearSessionData() => transaction(() async {
        for (final table in allTables) {
          if (table == outboxItems || table == outboxPurposesOff) continue;
          await delete(table).go();
        }
      });

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) => m.createAll(),
      onUpgrade: (m, _, to) => upgradeAtomically(
        this,
        to: to,
        steps: (from) => _steps(m, from, to),
      ),
      beforeOpen: _beforeOpen,
    );
  }

  late final OnUpgrade _steps = stepByStep(
    from1To2: (m, schema) async {
      Log.d('Database Migration: Executing V1 to V2 steps');
      await m.database.customStatement(
        'ALTER TABLE outbox_items ADD COLUMN idempotency_key TEXT',
      );
    },
    from2To3: (m, schema) async {
      Log.d('Database Migration: Executing V2 to V3 steps');
      await m.createTable(apiCacheEntries);
    },
    from3To4: (m, schema) async {
      Log.d('Database Migration: Executing V3 to V4 steps');
      await m.addColumn(outboxItems, outboxItems.lastError);
    },
    from4To5: (m, schema) async {
      Log.d('Database Migration: Executing V4 to V5 steps');
      await m.addColumn(outboxItems, outboxItems.lockedBy);
      await m.addColumn(outboxItems, outboxItems.lockedUntil);
      await m.addColumn(outboxItems, outboxItems.queryParameters);
      await m.addColumn(outboxItems, outboxItems.headers);
    },
    from5To6: (m, schema) async {
      Log.d('Database Migration: Executing V5 to V6 steps');
      await m.addColumn(outboxItems, outboxItems.groupKey);
    },
    from6To7: (m, schema) async {
      Log.d('Database Migration: Executing V6 to V7 steps');
      await m.addColumn(outboxItems, outboxItems.notice);
    },
    from7To8: (m, schema) async {
      Log.d('Database Migration: Executing V7 to V8 steps');
      await m.addColumn(outboxItems, outboxItems.accountId);
    },
    from8To9: (m, schema) async {
      Log.d('Database Migration: Executing V8 to V9 steps');
      await m.createTable(isolateLeases);
    },
    from9To10: (m, schema) async {
      Log.d('Database Migration: Executing V9 to V10 steps');
      await m.addColumn(outboxItems, outboxItems.purpose);
      await m.createTable(outboxPurposesOff);
    },
    // Add from10To11, etc. as the schemaVersion increases, and the step to
    // schemaAdditions in test/storage/database/support/old_database.dart.
  );

  Future<void> _beforeOpen(OpeningDetails details) async {
    Log.d(
      'Database Opened: version ${details.versionNow} '
      '(was ${details.versionBefore}) using key provider: $_keyProvider',
    );
    try {
      // The app and the background sync task can open this file at the
      // same time. Without a busy timeout, a write that meets the other
      // isolate's lock fails at once with "database is locked"; with it,
      // SQLite waits up to 5 s for the lock.
      await customStatement('PRAGMA busy_timeout = $_busyTimeoutMs');
      await customStatement('PRAGMA journal_mode = WAL');
      await customStatement('PRAGMA foreign_keys = ON');
    } on Exception catch (e, s) {
      Log.e('Database: Failed to set PRAGMAs', error: e, stackTrace: s);
    }
  }

  /// A helper to execute migrations step-by-step.
  OnUpgrade stepByStep({
    required Future<void> Function(Migrator m, LocalDatabase schema) from1To2,
    required Future<void> Function(Migrator m, LocalDatabase schema) from2To3,
    required Future<void> Function(Migrator m, LocalDatabase schema) from3To4,
    required Future<void> Function(Migrator m, LocalDatabase schema) from4To5,
    required Future<void> Function(Migrator m, LocalDatabase schema) from5To6,
    required Future<void> Function(Migrator m, LocalDatabase schema) from6To7,
    required Future<void> Function(Migrator m, LocalDatabase schema) from7To8,
    required Future<void> Function(Migrator m, LocalDatabase schema) from8To9,
    required Future<void> Function(Migrator m, LocalDatabase schema) from9To10,
  }) {
    return (m, from, to) async {
      if (from < 2) {
        await from1To2(m, this);
      }
      if (from < 3) {
        await from2To3(m, this);
      }
      if (from < 4) {
        await from3To4(m, this);
      }
      if (from < 5) {
        await from4To5(m, this);
      }
      if (from < 6) {
        await from5To6(m, this);
      }
      if (from < 7) {
        await from6To7(m, this);
      }
      if (from < 8) {
        await from7To8(m, this);
      }
      if (from < 9) {
        await from8To9(m, this);
      }
      if (from < 10) {
        await from9To10(m, this);
      }
    };
  }
}

/// Runs an upgrade so that it happens completely or not at all.
///
/// Drift runs the steps one by one and records the new version only after the
/// last. An app killed in between (the system does it to a slow start, the
/// user by swiping it away) left the first steps done under the old version:
/// every later start ran them again, failed with "duplicate column name", and
/// the database never opened again. Here the steps and the version are one
/// transaction.
///
/// It also takes turns: when the app and the background sync open an old file
/// together, the second one waits, finds the upgrade done, and has nothing to
/// do. [steps] therefore gets the version found once it is its turn.
///
/// Use it in a feature database's `onUpgrade` too.
Future<void> upgradeAtomically(
  GeneratedDatabase db, {
  required int to,
  required Future<void> Function(int from) steps,
}) async {
  await db.transaction(() async {
    // Changes nothing in the end, but takes the write lock before anything is
    // read: what is read below cannot be out of date.
    await db.customStatement('CREATE TABLE IF NOT EXISTS upgrade_turn (x)');
    await db.customStatement('DROP TABLE upgrade_turn');
    final row = await db.customSelect('PRAGMA user_version').getSingle();
    final from = row.read<int>('user_version');
    if (from >= to) return;
    await steps(from);
    await db.customStatement('PRAGMA user_version = $to');
  });
}

/// The `PRAGMA busy_timeout` that makes a statement wait about 5 s for another
/// connection's lock.
///
/// SQLite adds up the pauses it asked for, not the time that went by. In debug
/// and profile builds on Linux and Android the profiler of the Dart VM
/// interrupts each pause after about a millisecond: 5000 was measured to wait
/// 65 ms there, and the app or the background sync failed with "database is
/// locked". Release builds have no profiler and wait the 5 s.
final int _busyTimeoutMs =
    !const bool.fromEnvironment('dart.vm.product') && (Platform.isLinux || Platform.isAndroid) ? 400000 : 5000;

Future<File> _defaultDatabaseFile() async {
  final dbFolder = await getApplicationSupportDirectory();
  return File(p.join(dbFolder.path, 'db.sqlite'));
}

/// Opens a feature package's own encrypted database, `<name>.sqlite` in the
/// application support directory, with the same master key as the base
/// database.
///
/// Use it for tables that belong to one feature (the base `LocalDatabase`
/// declares its tables at compile time, so `AppExtensions` cannot add any):
///
/// ```dart
/// @DriftDatabase(tables: [Orders, OrderLines])
/// class ShopDatabase extends _$ShopDatabase {
///   ShopDatabase(DatabaseKeyProvider keys) : super(openFeatureDatabase(keys, 'shop'));
/// }
/// ```
///
/// Unlike the base database, a feature database that cannot be decrypted is
/// recreated WITHOUT resetting the master key: resetting it would make the
/// base database (and its unsent outbox) unreadable.
QueryExecutor openFeatureDatabase(
  DatabaseKeyProvider keyProvider,
  String name, {
  Future<File> Function()? databaseFile,
  @visibleForTesting String? Function() encryptionVersion = sqlite3mcVersion,
}) {
  if (!RegExp(r'^[a-z0-9_]+$').hasMatch(name) || name == 'db') {
    throw ArgumentError.value(name, 'name', 'use lower_snake_case, not "db"');
  }
  return openEncryptedConnection(
    keyProvider,
    databaseFile: databaseFile ??
        () async {
          final dbFolder = await getApplicationSupportDirectory();
          return File(p.join(dbFolder.path, '$name.sqlite'));
        },
    encryptionVersion: encryptionVersion,
    resetKeyOnFailure: false,
  );
}

/// Opens the encrypted database lazily.
///
/// Encryption comes from `package:sqlite3` 3.x, which bundles its own SQLite
/// build through a native-assets hook. The root `pubspec.yaml` selects the
/// SQLite3 Multiple Ciphers build (`hooks: user_defines: sqlite3: source:
/// sqlite3mc`), and [applyDatabaseKey] puts it in SQLCipher 4 mode, so
/// databases written by the earlier `sqlcipher_flutter_libs` setup open
/// unchanged and new ones use the same format.
///
/// [databaseFile] defaults to `db.sqlite` in the application support
/// directory; tests pass a temporary file. [encryptionVersion] is replaceable
/// only so tests can simulate a build without encryption.
///
/// When the file cannot be decrypted or is corrupt it is deleted and
/// recreated. Any other failure (locked by another isolate, no file handle,
/// an I/O error) says nothing about its content: the open is tried again for
/// a few seconds, then fails and leaves the file and the key alone. With
/// [resetKeyOnFailure] (the base database) a new master key is generated
/// too; without it (feature databases sharing the key) the current key is
/// kept.
@visibleForTesting
LazyDatabase openEncryptedConnection(
  DatabaseKeyProvider keyProvider, {
  Future<File> Function() databaseFile = _defaultDatabaseFile,
  String? Function() encryptionVersion = sqlite3mcVersion,
  bool resetKeyOnFailure = true,
}) {
  return LazyDatabase(() async {
    final file = await databaseFile();

    const enableSqlcipher =
        bool.fromEnvironment('ENABLE_SQLCIPHER', defaultValue: true);
    if (!enableSqlcipher) {
      Log.d('Database: SQLCipher disabled, opening unencrypted database');
      return NativeDatabase.createInBackground(file);
    }

    // Dart can silently fall back to the operating system's plain SQLite when
    // the bundled library fails to load. `PRAGMA key` is then a no-op and the
    // database would be written unencrypted, or an existing encrypted file
    // would look corrupt and be deleted below. Refuse to open instead. This
    // check sits outside the recovery block on purpose.
    final version = encryptionVersion();
    if (version == null || version.isEmpty) {
      throw const DatabaseEncryptionUnavailableException();
    }

    // Read the key OUTSIDE the recovery block below. A failure here means the
    // keychain/keystore could not be read right now (for example an iOS
    // background task while the device is locked), not that the database is
    // corrupt. Recreating the database in that case would delete unsent
    // outbox items and generate a key that no longer matches; letting the
    // error surface makes the open fail and the caller try again later.
    final key = await keyProvider.getMasterKey();

    try {
      // Test opening the file with sqlite3 directly to verify decryption without deadlocks
      if (file.existsSync()) await _checkReadable(file, key);

      return NativeDatabase.createInBackground(
        file,
        setup: _keyedSetup(key),
      );
    } on sqlite3.SqliteException catch (e) {
      if (!_isUnreadable(e)) rethrow;
      Log.e(
        'Database: Decryption/Corruption error detected. Recreating database...',
        error: e,
      );

      // 1. Delete corrupted database file and journals
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } on Object catch (_) {}
      }
      final walFile = File('${file.path}-wal');
      if (walFile.existsSync()) {
        try {
          walFile.deleteSync();
        } on Object catch (_) {}
      }
      final shmFile = File('${file.path}-shm');
      if (shmFile.existsSync()) {
        try {
          shmFile.deleteSync();
        } on Object catch (_) {}
      }

      // 2. Reset the encryption key (base database only: feature databases
      // share it, and a new key would lock the base database out).
      if (resetKeyOnFailure) await keyProvider.resetMasterKey();

      // 3. Return a new database with the (possibly new) key
      final newKey = await keyProvider.getMasterKey();
      return NativeDatabase.createInBackground(
        file,
        setup: _keyedSetup(newKey),
      );
    }
  });
}

/// Whether [e] says that the file's content is unusable: not a database with
/// this key, or corrupt.
bool _isUnreadable(sqlite3.SqliteException e) =>
    e.resultCode == sqlite3.SqlError.SQLITE_NOTADB || e.resultCode == sqlite3.SqlError.SQLITE_CORRUPT;

/// Reads [file] with [key], and throws when that fails. Drift remembers a
/// failed open for the life of the database object, so a temporary failure is
/// tried again here rather than left to the next query.
Future<void> _checkReadable(File file, String key) async {
  const waits = [200, 400, 800, 1600];
  for (var attempt = 0; ; attempt++) {
    try {
      final testDb = sqlite3.sqlite3.open(file.path);
      try {
        applyDatabaseKey(testDb, key);
        testDb.execute('select count(*) from sqlite_master;');
      } finally {
        testDb.close();
      }
      return;
    } on sqlite3.SqliteException catch (e) {
      if (_isUnreadable(e) || attempt == waits.length) rethrow;
      Log.w('Database: cannot be opened right now (code ${e.extendedResultCode}); trying again');
      await Future<void>.delayed(Duration(milliseconds: waits[attempt]));
    }
  }
}

/// The setup callback for drift's background isolate. Built here so the
/// closure captures only [key]: everything it captures is sent to that
/// isolate.
void Function(sqlite3.Database) _keyedSetup(String key) => (database) {
  applyDatabaseKey(database, key);
  // From the first statement on: reading the version of a file the other
  // isolate is just opening or upgrading must wait, not fail.
  database.execute('PRAGMA busy_timeout = $_busyTimeoutMs;');
};

/// Unlocks [database] with [key] in SQLCipher 4 format.
///
/// SQLite3 Multiple Ciphers needs the cipher scheme before the key:
/// `cipher = 'sqlcipher'` with `legacy = 4` reads and writes the same file
/// format as SQLCipher 4 with its default settings, which is what
/// `sqlcipher_flutter_libs` produced.
@visibleForTesting
void applyDatabaseKey(sqlite3.Database database, String key) {
  final quoted = key.replaceAll("'", "''");
  database
    ..execute("PRAGMA cipher = 'sqlcipher';")
    ..execute('PRAGMA legacy = 4;')
    ..execute("PRAGMA key = '$quoted';");
}

/// The SQLite3 Multiple Ciphers version of the loaded SQLite library, or null
/// when the library is plain SQLite (no encryption).
String? sqlite3mcVersion() {
  final db = sqlite3.sqlite3.openInMemory();
  try {
    final rows = db.select('SELECT sqlite3mc_version() AS v;');
    return rows.isEmpty ? null : rows.first['v'] as String?;
  } on sqlite3.SqliteException {
    // "no such function": the library has no encryption support.
    return null;
  } finally {
    db.close();
  }
}

/// Thrown when the app runs without the bundled encrypting SQLite library,
/// so the local database cannot be encrypted. The database file is left
/// untouched.
class DatabaseEncryptionUnavailableException implements Exception {
  const DatabaseEncryptionUnavailableException();

  @override
  String toString() =>
      'DatabaseEncryptionUnavailableException: the loaded SQLite library has '
      'no encryption (sqlite3mc_version() is missing). Check the sqlite3 hook '
      'user_defines in the root pubspec.yaml.';
}
