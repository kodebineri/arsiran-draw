import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // UIScene registers Flutter plugins after this returns; configure the
    // notification center delegate early so FCM alerts work on iOS.
    FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()
    NotificationCenter.default.addObserver(
      forName: UIScene.didActivateNotification,
      object: nil,
      queue: .main
    ) { notification in
      guard let windowScene = notification.object as? UIWindowScene else { return }
      for window in windowScene.windows {
        if let view = window.rootViewController?.view {
          DragDropBridge.shared.attach(to: view)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "com.kodebineri.arsiran.draw/drag_drop",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    DragDropBridge.shared.channel = channel
  }
}
