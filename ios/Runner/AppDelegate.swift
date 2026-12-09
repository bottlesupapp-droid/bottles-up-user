import Flutter
import UIKit
#if canImport(DeclaredAgeRange)
import DeclaredAgeRange
#endif

// Plugin registration for a full Flutter app that uses FlutterSceneDelegate.
// FlutterSceneDelegate.scene(_:willConnectTo:options:) creates the implicit engine;
// FlutterImplicitEngineDelegate.didInitializeImplicitFlutterEngine is then called
// so we can register plugins into the correct plugin registry.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    AgeSignal.register(messenger: engineBridge.applicationRegistrar.messenger())
  }
}

/// "Is this person at least this old?", answered by iOS (Declared Age Range, iOS 26 and later) for lib/core/age/age_signal.dart.
/// Only the answer goes to the app: never an age or a birth date.
enum AgeSignal {
  static func register(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "com.btlup.pop/age_signal", binaryMessenger: messenger).setMethodCallHandler { call, result in
      guard call.method == "ask", let minimumAge = (call.arguments as? [String: Any])?["minimumAge"] as? Int else {
        result(FlutterMethodNotImplemented)
        return
      }
      ask(minimumAge, result)
    }
  }

  private static func ask(_ minimumAge: Int, _ result: @escaping FlutterResult) {
    #if canImport(DeclaredAgeRange)
    if #available(iOS 26.0, *) {
      Task { @MainActor in
        guard let screen = topScreen() else {
          result("failed")
          return
        }
        do {
          switch try await AgeRangeService.shared.requestAgeRange(ageGates: minimumAge, in: screen) {
          case .sharing(let range):
            result((range.lowerBound ?? 0) >= minimumAge ? "adult" : "underage")
          case .declinedSharing:
            result("notShared")
          @unknown default:
            result("failed")
          }
        } catch AgeRangeService.Error.notAvailable {
          result("unavailable")
        } catch {
          result("failed")
        }
      }
      return
    }
    #endif
    result("unavailable")
  }

  /// The screen the system's question is shown over.
  @MainActor
  private static func topScreen() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}
