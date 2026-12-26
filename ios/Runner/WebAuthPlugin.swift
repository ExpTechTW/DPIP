import AuthenticationServices
import Flutter
import UIKit

/// The iOS half of `core/platform/web_auth.dart`: shows a sign-in page in
/// `ASWebAuthenticationSession` and returns the callback URL it ends on.
///
/// The system sheet shares Safari's cookies, so someone already signed in on
/// the web only has to approve. It also routes the callback straight here,
/// which is why its scheme is not registered in Info.plist: no other app, and
/// no link in Safari, can deliver one.
public class WebAuthPlugin: NSObject, FlutterPlugin {
  /// Held for as long as the sheet is up; the system does not retain it.
  private var session: ASWebAuthenticationSession?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.exptech.dpip/web_auth",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(WebAuthPlugin(), channel: channel)
  }

  public func handle(
    _ call: FlutterMethodCall, result: @escaping FlutterResult
  ) {
    switch call.method {
    case "authenticate":
      guard let args = call.arguments as? [String: Any],
        let url = (args["url"] as? String).flatMap(URL.init(string:)),
        let scheme = args["callbackScheme"] as? String
      else {
        result(FlutterError(code: "bad_args", message: nil, details: nil))
        return
      }
      authenticate(url, scheme: scheme, result: result)
    case "takeLaunchCallback":
      // The sheet belongs to this process: if the app ends, so does the
      // sign-in, and no callback can start the app.
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func authenticate(
    _ url: URL, scheme: String, result: @escaping FlutterResult
  ) {
    guard session == nil else {
      result(FlutterError(code: "busy", message: nil, details: nil))
      return
    }
    // A refused start may or may not also call the completion handler; Flutter
    // allows one reply.
    var reply: FlutterResult? = result
    let finish: (Any?) -> Void = { [weak self] value in
      self?.session = nil
      reply?(value)
      reply = nil
    }
    let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) {
      callback, error in
      if let callback {
        finish(callback.absoluteString)
      } else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
        finish(nil)
      } else {
        let error = error as NSError?
        finish(
          FlutterError(
            code: "failed", message: "\(error?.domain ?? "none") \(error?.code ?? 0)",
            details: nil))
      }
    }
    session.presentationContextProvider = self
    self.session = session
    if !session.start() {
      finish(FlutterError(code: "not_started", message: nil, details: nil))
    }
  }
}

extension WebAuthPlugin: ASWebAuthenticationPresentationContextProviding {
  public func presentationAnchor(
    for session: ASWebAuthenticationSession
  ) -> ASPresentationAnchor {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    return scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first ?? ASPresentationAnchor()
  }
}
