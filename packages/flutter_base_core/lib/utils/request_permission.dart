import 'dart:io';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_base_core/utils/log_util.dart';
import 'package:permission_handler/permission_handler.dart';

/// Requests storage permission on Android devices.
///
/// - Returns `true` immediately for iOS.
/// - Returns `true` for Android 13+ (SDK 33) as they don't require `WRITE_EXTERNAL_STORAGE` for public directories.
/// - Requests `Permission.storage` for Android 12 and below.
Future<bool> requestStoragePermission() async {
  if (!Platform.isAndroid) return true;

  try {
    final androidInfo = await DeviceInfoPlugin().androidInfo;
    if (androidInfo.version.sdkInt <= 32) {
      // Android 12 and below need explicit storage permission
      final status = await Permission.storage.request();
      return status.isGranted;
    }
    // Android 13+ does not need granular permission for the Downloads folder
    return true;
  } on Exception catch (e) {
    Log.e('Permission check error', error: e);
    return false;
  }
}

/// Requests App Tracking Transparency (ATT) permission on iOS devices.
/// - No action is taken on non-iOS platforms.
Future<void> requestAttPermission() async {
  // ATT is an iOS-only feature (iOS 14.5+)
  if (!Platform.isIOS) {
    Log.d('ATT permission is not required on this platform (not iOS).');
    return;
  }
  final status = await AppTrackingTransparency.trackingAuthorizationStatus;
  if (status == TrackingStatus.notDetermined) {
    Log.d('ATT status is notDetermined. Requesting authorization dialog...');
    await AppTrackingTransparency.requestTrackingAuthorization();
  }
}
