import 'package:flutter_base_core/infrastructure/analytics/analytics_taxonomy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AnalyticsEvent', () {
    test('every event name is unique', () {
      final names = AnalyticsEvent.values.map((e) => e.eventName).toList();
      expect(names.toSet().length, names.length);
    });

    test('every event name follows Firebase naming rules', () {
      // Max 40 chars, snake_case, no reserved prefix.
      const reservedPrefixes = ['firebase_', 'google_', 'ga_'];
      for (final event in AnalyticsEvent.values) {
        final name = event.eventName;
        expect(
          name.length,
          lessThanOrEqualTo(40),
          reason: "$name exceeds Firebase's 40-char event name limit",
        );
        expect(
          name,
          matches(RegExp(r'^[a-z][a-z0-9_]*$')),
          reason: '$name is not snake_case',
        );
        for (final prefix in reservedPrefixes) {
          expect(
            name.startsWith(prefix),
            isFalse,
            reason: '$name uses the reserved prefix "$prefix"',
          );
        }
      }
    });

    test('enum value name and eventName stay in sync (spot check)', () {
      expect(AnalyticsEvent.loginSuccess.eventName, 'login_success');
      expect(AnalyticsEvent.sessionExpired.eventName, 'session_expired');
    });
  });
}
