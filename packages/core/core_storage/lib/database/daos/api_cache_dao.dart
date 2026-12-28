import 'dart:async';

import 'package:core_storage/database/app_database.dart';
import 'package:core_storage/database/tables/api_cache_entries.dart';
import 'package:drift/drift.dart';
import 'package:injectable/injectable.dart';

part 'api_cache_dao.g.dart';

@DriftAccessor(tables: [ApiCacheEntries])
@singleton
class ApiCacheDao extends DatabaseAccessor<LocalDatabase>
    with _$ApiCacheDaoMixin {
  ApiCacheDao(super.db);

  /// Returns the cached value for [key], or `null` if there is no entry, or
  /// the entry is older than [maxAge] — an entry found to be expired is also
  /// opportunistically deleted (best-effort; not awaited) so a hot cache key
  /// doesn't need [deleteExpired] to ever run for its own stale row to go
  /// away.
  Future<String?> get(String key, {Duration? maxAge}) async {
    final row = await (select(
      apiCacheEntries,
    )..where((t) => t.cacheKey.equals(key))).getSingleOrNull();
    if (row == null) return null;

    if (isCacheEntryExpired(row.cachedAt, maxAge)) {
      unawaited(deleteEntry(key));
      return null;
    }
    return row.value;
  }

  Future<void> put(String key, String value) {
    return into(apiCacheEntries).insertOnConflictUpdate(
      ApiCacheEntriesCompanion.insert(
        cacheKey: key,
        value: value,
        cachedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Removes every cached response (end of a session).
  Future<int> clearAll() => delete(apiCacheEntries).go();

  Future<void> deleteEntry(String key) =>
      (delete(apiCacheEntries)..where((t) => t.cacheKey.equals(key))).go();

  /// Deletes every cache entry last written before [olderThan].
  ///
  /// Without this, the table grows unbounded over the life of an install:
  /// [get]'s per-key opportunistic eviction only fires for a key someone
  /// actually reads again — an endpoint with variable path/query params
  /// (item detail by ID, search, pagination) produces a distinct,
  /// permanent row per unique combination that's never read a second time
  /// with the exact same params, so nothing else would ever clean it up.
  /// Call this periodically/at startup — see `_cleanUpExpiredApiCache` in
  /// app_bootstrap.dart.
  Future<int> deleteExpired(DateTime olderThan) {
    return (delete(
      apiCacheEntries,
    )..where((t) => t.cachedAt.isSmallerThanValue(olderThan))).go();
  }
}

/// Whether a row cached at [cachedAt] should be treated as expired given
/// [maxAge] (`null` means "never expires"). Top-level and pure — no Drift
/// dependency — so it's directly testable without a real database
/// connection, unlike the rest of [ApiCacheDao] which needs the encrypted
/// SQLCipher connection [LocalDatabase] provides.
bool isCacheEntryExpired(DateTime cachedAt, Duration? maxAge, {DateTime? now}) {
  if (maxAge == null) return false;
  return (now ?? DateTime.now()).difference(cachedAt) > maxAge;
}
