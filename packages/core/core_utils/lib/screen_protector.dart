import 'package:core_utils/log_util.dart';
import 'package:flutter/services.dart';

/// Utility to control anti-screenshot and screen recording protection.
///
/// Communicates with native platforms via MethodChannel to apply secure window flags.
class ScreenProtector {
  ScreenProtector._();

  static const MethodChannel _channel =
      MethodChannel('com.flutter.base/screen_protection');

  /// Enables or disables screen protection (screenshot / screen recording blocking).
  static Future<void> setScreenProtection(bool enable) async {
    try {
      await _channel.invokeMethod<void>('setScreenProtection', {'enable': enable});
      Log.d('ScreenProtector: setScreenProtection($enable) success');
    } on PlatformException catch (e, s) {
      Log.e('ScreenProtector: failed to set screen protection', error: e, stackTrace: s);
    }
  }
}
