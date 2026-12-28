import 'package:core_domain/storage/storage_key.dart';
import 'package:core_storage_api/local_storage.dart';

/// [LocalStorage] kept in a map, for tests.
class InMemoryLocalStorage extends LocalStorage {
  final Map<StorageKey, Object?> _values = {};

  /// What is stored now, for assertions.
  Map<StorageKey, Object?> get values => Map.unmodifiable(_values);

  @override
  Future<LocalStorage> init() async => this;

  @override
  Future<void> write<T>(StorageKey key, T value) async => _values[key] = value;

  @override
  Future<T?> read<T>(StorageKey key) async {
    final value = _values[key];
    return value is T ? value : null;
  }

  @override
  Future<void> delete(StorageKey key) async => _values.remove(key);

  @override
  Future<void> clearAll() async => _values.clear();
}
