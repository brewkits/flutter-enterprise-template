import 'dart:async';

import 'package:flutter_base_core/services/app_link_handler.dart';
import 'package:flutter_base_core/services/deep_link_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = DeepLinkPolicy.standard;

  test('accepts plain in-app paths with a query', () {
    expect(policy.allows('/orders/123?tab=2'), isTrue);
    expect(policy.allows('/'), isTrue);
    expect(policy.allows('/campaign/summer'), isTrue);
  });

  test('refuses other hosts, schemes and path tricks', () {
    for (final bad in [
      '',
      'orders/1',
      '//evil.example/x',
      'https://evil.example/x',
      r'/x\..\y',
      '/a/../debug-override',
      '/a/./b',
      '/a/%2e%2e/debug-override',
      '/x\u0000y',
      '/${'a' * 3000}',
    ]) {
      expect(policy.allows(bad), isFalse, reason: bad);
    }
  });

  test('refuses the debug menu and remote federated modules', () {
    expect(policy.allows('/debug-override'), isFalse);
    expect(policy.allows('/federated/promo'), isFalse);
    expect(policy.allows('/federatedx'), isTrue, reason: 'prefix boundary');
  });

  test('an allow-list limits links to the listed routes', () {
    const strict = DeepLinkPolicy(allowedPrefixes: ['/orders']);
    expect(strict.allows('/orders/1'), isTrue);
    expect(strict.allows('/settings'), isFalse);
  });

  test('deepLinkRouteStream drops refused links', () async {
    final live = StreamController<Uri>();
    final out = <String>[];
    final sub = deepLinkRouteStream(
      initialUri: Uri.parse('flutterbase://debug-override'),
      liveLinks: live.stream,
    ).listen(out.add);
    live
      ..add(Uri.parse('https://app.example.com/orders/7'))
      ..add(Uri.parse('flutterbase://federated/x'));
    await live.close();
    await sub.asFuture<void>();
    await sub.cancel();
    expect(out, ['/orders/7']);
  });
}
