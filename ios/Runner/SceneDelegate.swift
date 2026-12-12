import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {

}

/// Flutter's default iOS delivery drops a launch URL when the first frame
/// takes over three seconds. Keep the imagery widget's launch URL until
/// Dart can use it as the first route, and claim only that scene connection.
final class ImageryWidgetLaunchLink: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private static let supportedURLs: Set<String> = [
    "dpip:///map?layer=satellite",
    "dpip:///map?layer=radar",
  ]
  private var pending: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let link = ImageryWidgetLaunchLink()
    let channel = FlutterMethodChannel(
      name: "com.exptech.dpip/satellite_widget_launch",
      binaryMessenger: registrar.messenger())
    registrar.addSceneDelegate(link)
    registrar.addMethodCallDelegate(link, channel: channel)
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard
      let contexts = connectionOptions?.urlContexts, contexts.count == 1,
      let url = contexts.first?.url.absoluteString,
      Self.supportedURLs.contains(url)
    else { return false }
    pending = url
    return true
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "take" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let url = pending
    pending = nil
    result(url)
  }
}
