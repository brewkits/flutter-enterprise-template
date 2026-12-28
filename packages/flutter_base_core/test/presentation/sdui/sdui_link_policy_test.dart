import 'package:flutter_base_core/presentation/sdui/sdui_link_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final saved = SduiLinkPolicy.allowedHosts;
  setUp(() => SduiLinkPolicy.allowedHosts = const ['example.com']);
  tearDown(() => SduiLinkPolicy.allowedHosts = saved);

  group('external links', () {
    test('https to an allowed host or its subdomain', () {
      expect(SduiLinkPolicy.allowsUrl('https://example.com/promo'), isTrue);
      expect(SduiLinkPolicy.allowsUrl('https://help.example.com/a?b=1'), isTrue);
    });

    test('other hosts, and look-alikes, are refused', () {
      expect(SduiLinkPolicy.allowsUrl('https://evil.com'), isFalse);
      expect(SduiLinkPolicy.allowsUrl('https://example.com.evil.com'), isFalse);
      expect(SduiLinkPolicy.allowsUrl('https://notexample.com'), isFalse);
    });

    // Before: any URL without a host passed, so file: and intent: links
    // were launched.
    test('schemes other than https are refused', () {
      expect(SduiLinkPolicy.allowsUrl('http://example.com'), isFalse);
      expect(SduiLinkPolicy.allowsUrl('file:///data/data/app/secret'), isFalse);
      expect(SduiLinkPolicy.allowsUrl('intent://scan#Intent;end'), isFalse);
      expect(SduiLinkPolicy.allowsUrl('javascript:alert(1)'), isFalse);
      expect(SduiLinkPolicy.allowsUrl('/relative/path'), isFalse);
    });

    test('credentials in the URL are refused', () {
      expect(SduiLinkPolicy.allowsUrl('https://user:pw@example.com'), isFalse);
    });

    test('no allowed hosts means no external links', () {
      SduiLinkPolicy.allowedHosts = const [];
      expect(SduiLinkPolicy.allowsUrl('https://example.com'), isFalse);
    });
  });

  group('in-app routes', () {
    test('follow the deep link policy', () {
      expect(SduiLinkPolicy.allowsRoute('/settings'), isTrue);
      expect(SduiLinkPolicy.allowsRoute('/debug-override'), isFalse);
      expect(SduiLinkPolicy.allowsRoute('https://evil.com'), isFalse);
      expect(SduiLinkPolicy.allowsRoute('//evil.com'), isFalse);
    });
  });
}
