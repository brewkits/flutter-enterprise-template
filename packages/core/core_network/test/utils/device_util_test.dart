import 'package:core_network/interceptor/header_interceptor.dart';
import 'package:core_utils/device_util.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const udid = MethodChannel('flutter_udid');

  setUp(
    () => PackageInfo.setMockInitialValues(
      appName: 'a', packageName: 'b', version: '1.2.0', buildNumber: '34', buildSignature: '',
    ),
  );
  tearDown(() => messenger.setMockMethodCallHandler(udid, null));

  test('knows the device id and the app version', () async {
    messenger.setMockMethodCallHandler(udid, (_) async => 'the-device');
    final device = DeviceUtil();
    expect((device.deviceId, device.platform, device.deviceName, device.osVersion), ('', '', '', ''));
    await device.init();
    expect((device.deviceId, device.versionName, device.versionCode), ('the-device', '1.2.0', 34));
  });

  test('a device that gives no id still starts the app', () async {
    messenger.setMockMethodCallHandler(udid, (_) async => throw PlatformException(code: 'no'));
    final device = DeviceUtil();
    await device.init();
    expect((device.deviceId, device.versionName), ('', '1.2.0'));
  });

  test('a device name in any script fits in a header', () {
    expect(HeaderInterceptor.headerSafe('Pixel 7 (work)'), 'Pixel 7 (work)');
    expect(HeaderInterceptor.headerSafe('iPhone của Hoà'), 'iPhone c%E1%BB%A7a Ho%C3%A0');
    expect(HeaderInterceptor.headerSafe('a\r\nb'), 'a%0D%0Ab');
  });
}
