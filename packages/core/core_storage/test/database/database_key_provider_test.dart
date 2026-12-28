import 'dart:convert';

import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage/database/database_key_provider.dart';
import 'package:core_storage_api/local_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends LocalStorage {
  final Map<StorageKey, Object?> values = <StorageKey, Object?>{};

  @override
  Future<LocalStorage> init() async => this;

  @override
  Future<void> write<T>(StorageKey key, T value) async => values[key] = value;

  @override
  Future<T?> read<T>(StorageKey key) async {
    final v = values[key];
    return v is T ? v : null;
  }

  @override
  Future<void> delete(StorageKey key) async => values.remove(key);

  @override
  Future<void> clearAll() async => values.clear();
}

void main() {
  late _MemoryStorage storage;

  setUp(() => storage = _MemoryStorage());

  test('calls made at the same time get the same key, and it is the stored one', () async {
    final provider = DatabaseKeyProvider(storage);
    final keys = await Future.wait([provider.getMasterKey(), provider.getMasterKey()]);
    expect(keys.first, keys.last);
    expect(await DatabaseKeyProvider(storage).getMasterKey(), keys.first);
  });

  test('a new key goes to its own slot, never the Secure Memo slot', () async {
    final key = await DatabaseKeyProvider(storage).getMasterKey();

    expect(storage.values[StorageKey.databaseMasterKey], key);
    expect(storage.values.containsKey(StorageKey.secureMemo), isFalse);
    expect(DatabaseKeyProvider.looksLikeGeneratedKey(key), isTrue);
  });

  test('saving a memo afterwards does not change the database key', () async {
    final key = await DatabaseKeyProvider(storage).getMasterKey();

    // What the Settings Secure Memo demo does.
    await storage.write(StorageKey.secureMemo, 'my shopping list');

    // A fresh provider, as on the next app launch.
    expect(await DatabaseKeyProvider(storage).getMasterKey(), key);
  });

  test('a key left in the memo slot by an older build is moved, not lost',
      () async {
    final legacy = base64Url.encode(List<int>.generate(32, (i) => i));
    await storage.write(StorageKey.secureMemo, legacy);

    final key = await DatabaseKeyProvider(storage).getMasterKey();

    expect(key, legacy);
    expect(storage.values[StorageKey.databaseMasterKey], legacy);
    expect(
      storage.values.containsKey(StorageKey.secureMemo),
      isFalse,
      reason: 'the memo screen must no longer show the key',
    );
  });

  test('a real memo in the memo slot is left alone and a new key is made',
      () async {
    await storage.write(StorageKey.secureMemo, 'remember the milk');

    final key = await DatabaseKeyProvider(storage).getMasterKey();

    expect(key, isNot('remember the milk'));
    expect(storage.values[StorageKey.secureMemo], 'remember the milk');
    expect(storage.values[StorageKey.databaseMasterKey], key);
  });

  test('resetMasterKey removes only the key slot', () async {
    final provider = DatabaseKeyProvider(storage);
    await provider.getMasterKey();
    await storage.write(StorageKey.secureMemo, 'memo');

    await provider.resetMasterKey();

    expect(storage.values.containsKey(StorageKey.databaseMasterKey), isFalse);
    expect(storage.values[StorageKey.secureMemo], 'memo');
  });

  test('looksLikeGeneratedKey rejects ordinary text', () {
    expect(DatabaseKeyProvider.looksLikeGeneratedKey('hello'), isFalse);
    expect(
      DatabaseKeyProvider.looksLikeGeneratedKey('x' * 43 + '='),
      isFalse,
    );
  });
}
