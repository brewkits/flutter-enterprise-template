import Flutter
import UIKit
import UserNotifications

/// App-level setup only.
///
/// Everything that needs the window — the screen-protection channel, the
/// background blur and the recording shield — lives in SceneDelegate now:
/// under UIScene the window belongs to the scene and
/// `UIApplicationDelegate.window` is never set.
///
/// Plugin registration goes through FlutterImplicitEngineDelegate rather than
/// `GeneratedPluginRegistrant.register(with: self)`. With scenes, the implicit
/// engine is created by the scene, so registering against the app delegate
/// would run before any engine exists.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // Needed for foreground notification presentation.
        UNUserNotificationCenter.current().delegate = self

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    }
}
