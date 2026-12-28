import 'dart:async';
import 'dart:io';

import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/database_key_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

class _MockKeyProvider extends Mock implements DatabaseKeyProvider {}

/// A file callback that captures nothing else from the test, since drift
/// sends the opener's closures to its background isolate.
Future<File> Function() _fileAt(File file) => () async => file;

void main() {
  late Directory tempDir;
  late File dbFile;
  late _MockKeyProvider keyProvider;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('open_encrypted_connection');
    dbFile = File('${tempDir.path}/db.sqlite')..writeAsStringSync('existing data');
    keyProvider = _MockKeyProvider();
    when(() => keyProvider.resetMasterKey()).thenAnswer((_) async {});
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test(
    'a keychain read failure fails the open and keeps the database file',
    () async {
      // Simulates an iOS background task while the device is locked: the
      // keychain item is unreadable, but the database itself is fine.
      when(() => keyProvider.getMasterKey()).thenAnswer(
        (_) async => throw PlatformException(code: 'keychain_locked'),
      );

      final db = LocalDatabase.forTesting(
        openEncryptedConnection(keyProvider, databaseFile: () async => dbFile),
      );

      await expectLater(
        db.customSelect('select 1').get(),
        throwsA(isA<PlatformException>()),
      );

      expect(dbFile.existsSync(), isTrue);
      expect(dbFile.readAsStringSync(), 'existing data');
      verifyNever(() => keyProvider.resetMasterKey());
    },
  );

  group('a file that cannot be opened right now is kept, with its key —', () {
    late File file;

    setUp(() async {
      file = File('${tempDir.path}/kept.sqlite');
      when(() => keyProvider.getMasterKey()).thenAnswer((_) async => 'k');
      final db = LocalDatabase.forTesting(openEncryptedConnection(keyProvider, databaseFile: _fileAt(file)));
      await db.customStatement('create table notes (body text)');
      await db.customStatement("insert into notes values ('unsent write')");
      await db.close();
    });

    Future<String> note() async {
      final db = LocalDatabase.forTesting(openEncryptedConnection(keyProvider, databaseFile: _fileAt(file)));
      try {
        return (await db.customSelect('select body from notes').getSingle()).read<String>('body');
      } finally {
        await db.close();
      }
    }

    sqlite3.Database lock() {
      final other = sqlite3.sqlite3.open(file.path);
      applyDatabaseKey(other, 'k');
      return other
        ..execute('PRAGMA journal_mode = DELETE')
        ..execute('BEGIN EXCLUSIVE');
    }

    test('locked for a moment: the open waits for it', () async {
      final other = lock();
      Timer(const Duration(milliseconds: 500), other.close);
      expect(await note(), 'unsent write');
      verifyNever(() => keyProvider.resetMasterKey());
    });

    test('locked for long: the open fails', () async {
      final other = lock();
      await expectLater(note(), throwsA(isA<sqlite3.SqliteException>()));
      other.close();
      expect(await note(), 'unsent write');
      verifyNever(() => keyProvider.resetMasterKey());
    });

    test('no permission to open it: the open fails', () async {
      Process.runSync('chmod', ['000', file.path]);
      await expectLater(note(), throwsA(isA<sqlite3.SqliteException>()));
      Process.runSync('chmod', ['600', file.path]);
      expect(await note(), 'unsent write');
      verifyNever(() => keyProvider.resetMasterKey());
    });

    test('the wrong key: the file is recreated', () async {
      when(() => keyProvider.getMasterKey()).thenAnswer((_) async => 'another key');
      await expectLater(note(), throwsA(anything)); // no such table
      verify(() => keyProvider.resetMasterKey()).called(1);
    });
  });

  test('the bundled SQLite library can encrypt', () {
    // Guards the hook user_defines in the root pubspec.yaml: without them the
    // build ships plain SQLite and every database is written unencrypted.
    expect(sqlite3mcVersion(), isNotNull);
    expect(sqlite3mcVersion(), isNotEmpty);
  });

  test('without encryption support the open fails and keeps the database file', () async {
    when(() => keyProvider.getMasterKey()).thenAnswer((_) async => 'k');

    final db = LocalDatabase.forTesting(
      openEncryptedConnection(
        keyProvider,
        databaseFile: () async => dbFile,
        encryptionVersion: () => null,
      ),
    );

    await expectLater(
      db.customSelect('select 1').get(),
      throwsA(isA<DatabaseEncryptionUnavailableException>()),
    );
    expect(dbFile.readAsStringSync(), 'existing data');
    verifyNever(() => keyProvider.getMasterKey());
    verifyNever(() => keyProvider.resetMasterKey());
  });

  test('data is encrypted on disk and reopens with the same key', () async {
    final file = File('${tempDir.path}/fresh.sqlite');
    when(() => keyProvider.getMasterKey()).thenAnswer((_) async => 'secret-1');

    final first = LocalDatabase.forTesting(
      openEncryptedConnection(keyProvider, databaseFile: _fileAt(file)),
    );
    await first.customStatement('create table notes (body text)');
    await first.customStatement("insert into notes values ('hello')");
    await first.close();

    // A plain open without the key cannot read the file.
    final raw = sqlite3.sqlite3.open(file.path);
    try {
      expect(
        () => raw.select('select count(*) from sqlite_master'),
        throwsA(isA<sqlite3.SqliteException>()),
      );
    } finally {
      raw.close();
    }
    expect(
      file.readAsBytesSync().take(16).toList(),
      isNot(equals('SQLite format 3\u0000'.codeUnits)),
    );

    // The same key opens it again, without recreating it.
    final second = LocalDatabase.forTesting(
      openEncryptedConnection(keyProvider, databaseFile: _fileAt(file)),
    );
    final rows = await second.customSelect('select body from notes').get();
    expect(rows.single.read<String>('body'), 'hello');
    await second.close();
    verifyNever(() => keyProvider.resetMasterKey());
  });

  test('the file uses the SQLCipher 4 format, not the sqlite3mc default', () {
    // Opening with only `PRAGMA key` uses sqlite3mc's own default scheme
    // (ChaCha20). A file written in SQLCipher 4 mode must not open that way,
    // and must open again in SQLCipher 4 mode.
    final file = File('${tempDir.path}/format.sqlite');
    final writer = sqlite3.sqlite3.open(file.path);
    applyDatabaseKey(writer, "it's-a-key");
    writer
      ..execute('create table t (x)')
      ..execute('insert into t values (1)')
      ..close();

    final defaultScheme = sqlite3.sqlite3.open(file.path)
      ..execute("PRAGMA key = 'it''s-a-key';");
    try {
      expect(
        () => defaultScheme.select('select count(*) from t'),
        throwsA(isA<sqlite3.SqliteException>()),
      );
    } finally {
      defaultScheme.close();
    }

    final reader = sqlite3.sqlite3.open(file.path);
    applyDatabaseKey(reader, "it's-a-key");
    try {
      expect(reader.select('select x from t').single['x'], 1);
      expect(
        reader.select('PRAGMA cipher').single.values.single,
        'sqlcipher',
      );
    } finally {
      reader.close();
    }
  });

  group('feature databases', () {
    test('an undecryptable feature database is recreated without resetting the shared key', () async {
      when(() => keyProvider.getMasterKey()).thenAnswer((_) async => 'shared-key');
      final featureFile = File('${tempDir.path}/quay.sqlite')..writeAsStringSync('not a database');

      final db = LocalDatabase.forTesting(
        openFeatureDatabase(keyProvider, 'quay', databaseFile: _fileAt(featureFile)),
      );
      await db.customStatement('create table t (x)');
      await db.close();
      verifyNever(() => keyProvider.resetMasterKey());

      // Recreated, encrypted with the shared key: it opens with that key.
      final reader = sqlite3.sqlite3.open(featureFile.path);
      applyDatabaseKey(reader, 'shared-key');
      try {
        expect(reader.select('select count(*) as n from t').single['n'], 0);
      } finally {
        reader.close();
      }
    });

    test('the base database still resets the key when it cannot be decrypted', () async {
      when(() => keyProvider.getMasterKey()).thenAnswer((_) async => 'k');
      dbFile.writeAsStringSync('not a database');

      final db = LocalDatabase.forTesting(
        openEncryptedConnection(keyProvider, databaseFile: () async => dbFile),
      );
      await db.customSelect('select 1').get();
      await db.close();

      verify(() => keyProvider.resetMasterKey()).called(1);
    });

    test('a feature database cannot take the base database file name', () {
      expect(() => openFeatureDatabase(keyProvider, 'db'), throwsArgumentError);
      expect(() => openFeatureDatabase(keyProvider, '../x'), throwsArgumentError);
    });
  });
}
