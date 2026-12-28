import 'package:core_utils/device_util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an integer build number is read', () {
    expect(parseBuildNumber('42'), 42);
  });

  test("iOS's dotted CFBundleVersion (no +N in the pubspec) does not stop the app", () {
    expect(parseBuildNumber('1.0.0'), isNull);
    expect(parseBuildNumber(''), isNull);
  });
}
