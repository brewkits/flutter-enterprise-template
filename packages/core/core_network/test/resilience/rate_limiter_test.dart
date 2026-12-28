import 'package:core_network/resilience/rate_limiter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RateLimiter', () {
    test('allows attempts within limit', () {
      final limiter = RateLimiter(name: 'test', maxAttempts: 3);
      expect(limiter.checkAndRecord(), isTrue);
      expect(limiter.checkAndRecord(), isTrue);
      expect(limiter.checkAndRecord(), isTrue);
    });

    test('blocks attempts over limit', () {
      final limiter = RateLimiter(name: 'test', maxAttempts: 3);
      limiter.checkAndRecord();
      limiter.checkAndRecord();
      limiter.checkAndRecord();
      expect(limiter.checkAndRecord(), isFalse);
      expect(limiter.checkAndRecord(), isFalse);
    });

    test('remainingAttempts decreases correctly', () {
      final limiter = RateLimiter(name: 'test');
      expect(limiter.remainingAttempts, equals(5));
      limiter.checkAndRecord();
      expect(limiter.remainingAttempts, equals(4));
      limiter.checkAndRecord();
      limiter.checkAndRecord();
      expect(limiter.remainingAttempts, equals(2));
    });

    test('remainingCooldown is zero when limit not reached', () {
      final limiter = RateLimiter(name: 'test');
      limiter.checkAndRecord();
      expect(limiter.remainingCooldown, equals(Duration.zero));
    });

    test('remainingCooldown is positive when limit reached', () {
      final limiter = RateLimiter(
        name: 'test',
        maxAttempts: 2,
      );
      limiter.checkAndRecord();
      limiter.checkAndRecord();
      expect(limiter.remainingCooldown, isNot(equals(Duration.zero)));
      expect(limiter.remainingCooldown.inSeconds, greaterThan(0));
    });

    test('reset clears all attempts', () {
      final limiter = RateLimiter(name: 'test', maxAttempts: 2);
      limiter.checkAndRecord();
      limiter.checkAndRecord();
      expect(limiter.checkAndRecord(), isFalse);

      limiter.reset();
      expect(limiter.remainingAttempts, equals(2));
      expect(limiter.checkAndRecord(), isTrue);
    });

    test('sliding window expires old attempts', () async {
      final limiter = RateLimiter(
        name: 'test',
        maxAttempts: 2,
        window: const Duration(milliseconds: 100),
      );
      limiter.checkAndRecord();
      limiter.checkAndRecord();
      expect(limiter.checkAndRecord(), isFalse);

      // Wait for window to expire
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(limiter.checkAndRecord(), isTrue);
    });

    test('zero-window limiter resets immediately', () async {
      final limiter = RateLimiter(
        name: 'test',
        maxAttempts: 2,
        window: Duration.zero,
      );
      limiter.checkAndRecord();
      limiter.checkAndRecord();

      // With zero window, pruning should remove everything immediately
      await Future<void>.delayed(const Duration(milliseconds: 1));
      expect(limiter.checkAndRecord(), isTrue);
    });

    test('name is used for identification', () {
      final limiter = RateLimiter(name: 'login');
      expect(limiter.name, equals('login'));
    });
  });
}
