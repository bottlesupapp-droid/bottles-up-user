import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {

  // Keep the window key whenever the scene becomes active.
  // This guards against any system event (CallKit, notification banner, etc.)
  // that temporarily steals key-window status from our Flutter window.
  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    window?.makeKeyAndVisible()
  }

  // Called when the app is already running and a URL opens it (deep link).
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    guard let url = URLContexts.first?.url else { return }
    print("🔗 [SceneDelegate] openURLContexts: \(url)")

    if let flutterVC = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "app_links",
        binaryMessenger: flutterVC.binaryMessenger
      )
      channel.invokeMethod("onAppLink", arguments: url.absoluteString)
    }
    NotificationCenter.default.post(
      name: NSNotification.Name("com.llfbandit.app_links.deeplink"),
      object: nil,
      userInfo: ["url": url.absoluteString]
    )
  }
}
