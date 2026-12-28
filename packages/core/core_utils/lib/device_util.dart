import 'dart:io';

import 'package:core_utils/log_util.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_udid/flutter_udid.dart';
import 'package:injectable/injectable.dart';
import 'package:package_info_plus/package_info_plus.dart';

@singleton
class DeviceUtil {
  String? _deviceId;
  String? _platform;
  String? _deviceName;
  String? _versionName;
  int? _versionCode;
  String? _osVersion;

  String get deviceId => _deviceId ?? '';

  String get platform => _platform ?? '';

  String get deviceName => _deviceName ?? '';

  String get versionName => _versionName ?? '';

  int get versionCode => _versionCode ?? 0;

  String get osVersion => _osVersion ?? '';

  @postConstruct
  Future<void> init() async {
    final deviceInfoPlugin = DeviceInfoPlugin();
    // None of these is worth not starting the app for: a missing value is
    // sent empty, and HmacInterceptor has its own stand-in for the id.
    // At the same time: the app's start waits for all of them.
    final (_, _, info) = await (
      _read('device id', () async {
        _deviceId = await FlutterUdid.udid.timeout(const Duration(seconds: 5));
      }),
      _read('device', () => _readDevice(deviceInfoPlugin)),
      PackageInfo.fromPlatform(),
    ).wait;
    _versionName = info.version;
    _versionCode = parseBuildNumber(info.buildNumber);
  }

  static Future<void> _read(String what, Future<void> Function() read) async {
    try {
      await read();
    } on Object catch (e) {
      Log.w('DeviceUtil: $what unavailable', error: e);
    }
  }

  Future<void> _readDevice(DeviceInfoPlugin deviceInfoPlugin) async {
    if (Platform.isAndroid) {
      final build = await deviceInfoPlugin.androidInfo;
      _deviceName = build.model;
      _platform = 'Android';
      _osVersion = build.version.release;
    } else if (Platform.isIOS) {
      final data = await deviceInfoPlugin.iosInfo;
      _deviceName = data.name;
      _platform = 'Ios';
      _osVersion = data.systemVersion;
    }
  }
}

/// The build number as an integer, or null when it is not one.
///
/// On iOS it is `CFBundleVersion`, which may be any dotted version: an app
/// whose pubspec version has no `+N` gets its version name there
/// (`1.0.0`). `int.parse` threw on that, and the app stopped at start-up.
int? parseBuildNumber(String buildNumber) {
  final number = int.tryParse(buildNumber.trim());
  if (number == null && buildNumber.isNotEmpty) {
    Log.w('DeviceUtil: build number "$buildNumber" is not an integer; versionCode is 0');
  }
  return number;
}
