import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS only runs BGTaskScheduler tasks whose identifiers are listed in
/// Info.plist. native_workmanager (BackgroundSyncScheduler) registers these
/// two; without them background outbox sync is silently unavailable on iOS,
/// which no unit test or Android run would show.
const _identifiers = <String>[
  'dev.brewkits.native_workmanager.refresh',
  'dev.brewkits.native_workmanager.task',
];

/// Values of the `<array>` that follows `<key>name</key>`.
List<String> _plistArray(String plist, String name) {
  final match = RegExp(
    '<key>${RegExp.escape(name)}</key>\\s*<array>(.*?)</array>',
    dotAll: true,
  ).firstMatch(plist);
  if (match == null) return const <String>[];
  return RegExp('<string>(.*?)</string>')
      .allMatches(match.group(1)!)
      .map((m) => m.group(1)!)
      .toList();
}

void main() {
  for (final path in <String>[
    'ios/Runner/Info.plist',
    '../../examples/demo_app/ios/Runner/Info.plist',
  ]) {
    group(path, () {
      late String plist;
      setUpAll(() => plist = File(path).readAsStringSync());

      test('permits the background sync task identifiers', () {
        expect(
          _plistArray(plist, 'BGTaskSchedulerPermittedIdentifiers'),
          containsAll(_identifiers),
        );
      });

      test('enables the fetch and processing background modes', () {
        expect(
          _plistArray(plist, 'UIBackgroundModes'),
          containsAll(<String>['fetch', 'processing']),
        );
      });
    });
  }
}
