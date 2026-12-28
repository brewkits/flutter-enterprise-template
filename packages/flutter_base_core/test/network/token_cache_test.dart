import 'dart:async';
import 'package:flutter_base_core/network/token_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late TokenCache tokenCache;

  setUp(() {
    tokenCache = TokenCache();
  });

  group('TokenCache Cold-Start Gate (Security & Performance)', () {
    test(
      'should only call loader ONCE even if multiple requests arrive simultaneously',
      () async {
        var loadCount = 0;
        final completer = Completer<String?>();

        // Mock loader function that takes 100ms
        Future<String?> mockLoader() async {
          loadCount++;
          return completer.future;
        }

        // 1. Fire 10 concurrent requests
        final futures = List.generate(
          10,
          (_) => tokenCache.loadOnce(mockLoader),
        );

        // 2. Complete the loader after some time
        await Future.delayed(const Duration(milliseconds: 50));
        completer.complete('secure_token_123');

        // 3. Wait for all futures to resolve
        final results = await Future.wait(futures);

        // ASSERTIONS
        expect(
          loadCount,
          1,
          reason: 'Loader must be called exactly once for cold start',
        );
        for (final res in results) {
          expect(
            res,
            'secure_token_123',
            reason: 'Every concurrent caller must receive the same token',
          );
        }
        expect(
          tokenCache.accessToken,
          'secure_token_123',
          reason: 'Token must be cached after resolution',
        );
      },
    );

    test(
      'should allow a second load if the first one fails (Resilience)',
      () async {
        var loadCount = 0;

        Future<String?> failLoader() async {
          loadCount++;
          throw Exception('Storage Busy');
        }

        // First attempt fails
        try {
          await tokenCache.loadOnce(failLoader);
          fail('Should throw Exception');
        } on Exception catch (e) {
          expect(e.toString(), contains('Storage Busy'));
        }
        expect(loadCount, 1);

        // Second attempt should be allowed because _initCompleter was cleared in finally block
        Future<String?> successLoader() async {
          loadCount++;
          return 'new_token';
        }

        final result = await tokenCache.loadOnce(successLoader);
        expect(result, 'new_token');
        expect(loadCount, 2);
      },
    );
  });
}
