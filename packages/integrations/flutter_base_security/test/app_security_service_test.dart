import 'package:flutter_base_security/src/app_security_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseCommaSeparatedList', () {
    test('splits a comma-separated string', () {
      expect(parseCommaSeparatedList('abc,def,ghi'), ['abc', 'def', 'ghi']);
    });

    test('trims whitespace around each entry', () {
      expect(parseCommaSeparatedList(' abc , def ,ghi '), ['abc', 'def', 'ghi']);
    });

    test('drops empty entries from consecutive commas', () {
      expect(parseCommaSeparatedList('abc,,def'), ['abc', 'def']);
    });

    test('drops empty entries from leading/trailing commas', () {
      expect(parseCommaSeparatedList(',abc,def,'), ['abc', 'def']);
    });

    test('returns an empty list for an empty string', () {
      expect(parseCommaSeparatedList(''), <String>[]);
    });

    test('returns an empty list for whitespace-only input', () {
      expect(parseCommaSeparatedList('   '), <String>[]);
    });

    test('returns a single-element list for a single value with no commas', () {
      expect(parseCommaSeparatedList('abc'), ['abc']);
    });
  });

  group('AppSecurityService.initialize', () {
    test('does nothing when ENABLE_RASP is not set (compile-time default)', () {
      // ENABLE_RASP defaults to false via bool.fromEnvironment, and this test
      // binary is compiled without that flag, so initialize() must return
      // immediately without touching the real Talsec plugin.
      expect(
        () => AppSecurityService().initialize(),
        returnsNormally,
      );
    });
  });
}
