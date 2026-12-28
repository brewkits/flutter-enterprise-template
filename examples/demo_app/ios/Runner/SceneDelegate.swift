import Flutter
import UIKit

/// The same as apps/flutter_base_app's: the screen protection channel that
/// Quầy's payment sheet uses (ScreenProtector).
///
/// Owns the window and everything that depends on it.
///
/// Under UIScene, `UIApplicationDelegate.window` is never populated — the
/// window belongs to the scene — so the screen-protection feature that used to
/// live in AppDelegate had to move here. `FlutterSceneDelegate` creates the
/// window and the FlutterViewController from Main.storyboard; this subclass
/// adds the `com.flutter.base/screen_protection` channel and the
/// blur/shield/alert behaviour on top.
class SceneDelegate: FlutterSceneDelegate {
    private var isProtectionEnabled = false
    private var screenShieldView: UIView?
    private var blurEffectView: UIVisualEffectView?

    override func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        super.scene(scene, willConnectTo: session, options: connectionOptions)

        // Lifecycle is observed through notifications rather than by overriding
        // sceneWillResignActive/sceneDidBecomeActive: FlutterSceneDelegate may
        // implement those itself for engine lifecycle, and overriding without
        // being able to guarantee a super call would silently break it.
        // UIApplicationSupportsMultipleScenes is false, so these app-wide
        // notifications map 1:1 onto this scene.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyBlur),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(removeBlur),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )

        guard let controller = window?.rootViewController as? FlutterViewController else {
            // Deliberately not a force cast: a failed cast here used to crash
            // the app at launch. Without the channel the Dart side's
            // setScreenProtection call just goes unanswered.
            NSLog("SceneDelegate: root view controller is not a FlutterViewController; "
                + "screen protection channel not registered")
            return
        }

        let channel = FlutterMethodChannel(
            name: "com.flutter.base/screen_protection",
            binaryMessenger: controller.binaryMessenger
        )
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { return }
            guard call.method == "setScreenProtection" else {
                result(FlutterMethodNotImplemented)
                return
            }
            guard let args = call.arguments as? [String: Any],
                  let enable = args["enable"] as? Bool
            else {
                result(
                    FlutterError(
                        code: "INVALID_ARGUMENTS",
                        message: "Arguments must contain enable",
                        details: nil
                    )
                )
                return
            }
            self.isProtectionEnabled = enable
            self.toggleScreenProtection(enable)
            result(nil)
        }
    }

    // MARK: - Background blur

    @objc private func applyBlur() {
        guard let window = window else { return }
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
        view.frame = window.bounds
        window.addSubview(view)
        blurEffectView = view
    }

    @objc private func removeBlur() {
        blurEffectView?.removeFromSuperview()
        blurEffectView = nil
    }

    // MARK: - Screenshot / recording protection

    private func toggleScreenProtection(_ enable: Bool) {
        if enable {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(didDetectScreenshot),
                name: UIApplication.userDidTakeScreenshotNotification,
                object: nil
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(didDetectScreenCapture),
                name: UIScreen.capturedDidChangeNotification,
                object: nil
            )
            checkScreenCaptureStatus()
        } else {
            NotificationCenter.default.removeObserver(
                self,
                name: UIApplication.userDidTakeScreenshotNotification,
                object: nil
            )
            NotificationCenter.default.removeObserver(
                self,
                name: UIScreen.capturedDidChangeNotification,
                object: nil
            )
            removeShieldView()
        }
    }

    @objc private func didDetectScreenshot() {
        let alert = UIAlertController(
            title: "Security Alert",
            message: "Screenshots are disabled for security reasons.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        window?.rootViewController?.present(alert, animated: true, completion: nil)
    }

    @objc private func didDetectScreenCapture() {
        checkScreenCaptureStatus()
    }

    private func checkScreenCaptureStatus() {
        if (window?.windowScene?.screen ?? UIScreen.main).isCaptured {
            showShieldView()
        } else {
            removeShieldView()
        }
    }

    private func showShieldView() {
        guard screenShieldView == nil, let window = window else { return }
        let shield = UIView(frame: window.bounds)
        shield.backgroundColor = .black

        let label = UILabel()
        label.text = "Screen Recording Disabled"
        label.textColor = .white
        label.font = UIFont.boldSystemFont(ofSize: 18)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false

        shield.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: shield.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: shield.centerYAnchor),
        ])

        window.addSubview(shield)
        screenShieldView = shield
    }

    private func removeShieldView() {
        screenShieldView?.removeFromSuperview()
        screenShieldView = nil
    }
}
