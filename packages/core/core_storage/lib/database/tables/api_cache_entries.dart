import 'package:drift/drift.dart';

/// Local cache of successful GET responses, used by [OfflineCacheInterceptor]
/// to serve reads while offline. Backed by the same encrypted Drift database
/// as [OutboxItems], instead of a separate Hive box, so the app has a single
/// local-persistence stack.
class ApiCacheEntries extends Table {
  /// Cache key built from method + host + path + sorted query params.
  TextColumn get cacheKey => text()();

  /// JSON-encoded response body.
  TextColumn get value => text()();

  DateTimeColumn get cachedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {cacheKey};
}
