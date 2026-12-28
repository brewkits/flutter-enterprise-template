import 'dart:io';

import 'package:flutter_base_app/main.dart' show referenceExtensions;
import 'package:flutter_test/flutter_test.dart';

/// Links reach the router only through AppLinkHandler, which applies
/// DeepLinkPolicy. Flutter's own deep linking (on by default) would hand the
/// link's path straight to GoRouter, around the policy: a link to
/// /debug-override or /federated/... would open it.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  test("Flutter's own deep linking is off on Android", () {
    expect(
      RegExp(r'android:name="flutter_deeplinking_enabled"\s+android:value="false"').hasMatch(manifest),
      isTrue,
    );
  });

  test("Flutter's own deep linking is off on iOS", () {
    expect(RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<false/>').hasMatch(plist), isTrue);
  });

  test('the flutterbase:// scheme opens the app on both platforms', () {
    expect(manifest, contains('android:scheme="flutterbase"'));
    expect(RegExp(r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>flutterbase</string>').hasMatch(plist), isTrue);
  });

  test('App Tracking Transparency is asked only with its usage text (iOS terminates the app otherwise)', () {
    if (referenceExtensions.requestsTracking) expect(plist, contains('NSUserTrackingUsageDescription'));
  });
}
