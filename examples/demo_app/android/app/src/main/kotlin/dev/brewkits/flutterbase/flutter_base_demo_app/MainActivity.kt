package dev.brewkits.flutterbase.flutter_base_demo_app

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// The same native side as apps/flutter_base_app: a FragmentActivity for
// local_auth (BiometricGate on Quầy's shift report) and the screen protection
// channel (ScreenProtector on Quầy's payment sheet).
class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.flutter.base/screen_protection"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "setScreenProtection") {
                val enable = call.argument<Boolean>("enable") ?: false
                runOnUiThread {
                    if (enable) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }
}
