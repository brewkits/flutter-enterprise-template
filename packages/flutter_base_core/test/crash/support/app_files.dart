import 'dart:convert';
import 'dart:io';

import 'package:core_domain/storage/storage_key.dart';
import 'package:drift/drift.dart';
import 'package:flutter_base_core/storage/database/app_database.dart';
import 'package:flutter_base_core/storage/database/database_key_provider.dart';
import 'package:flutter_base_testing/flutter_base_testing.dart';
import 'package:mocktail/mocktail.dart';

/// [InMemoryLocalStorage] that is also on disk, as the Keychain is: what was
/// written survives the process.
class FileStorage extends InMemoryLocalStorage {
  FileStorage(this._file) {
    if (!_file.existsSync()) return;
    final saved = jsonDecode(_file.readAsStringSync()) as Map<String, dynamic>;
    for (final key in StorageKey.values) {
      if (saved[key.name] case final String value) super.write(key, value);
    }
  }

  final File _file;

  // Replaced in one step, so a kill never leaves half a file.
  void _save() => File('${_file.path}.new')
    ..writeAsStringSync(jsonEncode({for (final e in values.entries) e.key.name: e.value}), flush: true)
    ..renameSync(_file.path);

  @override
  Future<void> write<T>(StorageKey key, T value) async {
    await super.write(key, value);
    _save();
  }

  @override
  Future<void> delete(StorageKey key) async {
    await super.delete(key);
    _save();
  }
}

class _Keys extends Fake implements DatabaseKeyProvider {
  @override
  Future<String> getMasterKey() async => 'crash-test-key';
}

QueryExecutor _open(File file, DatabaseKeyProvider keys) =>
    openEncryptedConnection(keys, databaseFile: () async => file);

/// Everything the app keeps on the device, in one folder.
class AppFiles {
  AppFiles(this.dir);

  final Directory dir;

  FileStorage storage() => FileStorage(File('${dir.path}/storage.json'));
  File get databaseFile => File('${dir.path}/db.sqlite');
  QueryExecutor database() => _open(databaseFile, _Keys());
}
