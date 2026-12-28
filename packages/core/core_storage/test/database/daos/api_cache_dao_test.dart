import 'package:core_storage/database/daos/api_cache_dao.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isCacheEntryExpired', () {
    test('never expires when maxAge is null', () {
      final ancientEntry = DateTime(2000);
      expect(
        isCacheEntryExpired(ancientEntry, null, now: DateTime(2026)),
        isFalse,
      );
    });

    test('is not expired when younger than maxAge', () {
      final cachedAt = DateTime(2026);
      final now = cachedAt.add(const Duration(days: 6));

      expect(
        isCacheEntryExpired(cachedAt, const Duration(days: 7), now: now),
        isFalse,
      );
    });

    test('is expired once older than maxAge', () {
      final cachedAt = DateTime(2026);
      final now = cachedAt.add(const Duration(days: 8));

      expect(
        isCacheEntryExpired(cachedAt, const Duration(days: 7), now: now),
        isTrue,
      );
    });

    test('exactly maxAge old is not yet expired (strictly greater-than)', () {
      final cachedAt = DateTime(2026);
      final now = cachedAt.add(const Duration(days: 7));

      expect(
        isCacheEntryExpired(cachedAt, const Duration(days: 7), now: now),
        isFalse,
      );
    });

    test('one moment past exactly maxAge is expired', () {
      final cachedAt = DateTime(2026);
      final now = cachedAt.add(
        const Duration(days: 7) + const Duration(milliseconds: 1),
      );

      expect(
        isCacheEntryExpired(cachedAt, const Duration(days: 7), now: now),
        isTrue,
      );
    });

    test('defaults now to DateTime.now() when not provided', () {
      final justCached = DateTime.now();
      expect(
        isCacheEntryExpired(justCached, const Duration(days: 7)),
        isFalse,
      );
    });
  });
}
