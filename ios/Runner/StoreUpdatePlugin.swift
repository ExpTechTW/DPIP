import Flutter
import Foundation
import StoreKit

/// Reads the Apple account's storefront, never the device's language or region.
public final class StoreUpdatePlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.exptech.dpip/store_update", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(StoreUpdatePlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "getStoreCountry" else {
      result(FlutterMethodNotImplemented)
      return
    }
    // StoreKit 2's storefront: `SKPaymentQueue.storefront` is deprecated as of
    // iOS 18. It answers asynchronously, so the reply is sent from the main
    // actor, the thread Flutter expects every channel reply on.
    Task { @MainActor in
      let storefront = await Storefront.current
      result(Self.reply(alpha3: storefront?.countryCode))
    }
  }

  /// The channel's answer for a storefront's ISO alpha-3 country: the alpha-2
  /// code Apple's lookup takes, or an error code Dart reads as "no update" —
  /// no storefront means no App Store account is signed in.
  static func reply(alpha3: String?) -> Any {
    guard let alpha3 else {
      return FlutterError(
        code: "storefront_unavailable", message: "StoreKit has no current storefront.", details: nil)
    }
    guard let country = alpha2Country(alpha3) else {
      return FlutterError(
        code: "storefront_country_invalid", message: "Cannot map the StoreKit country to ISO alpha-2.",
        details: alpha3)
    }
    return country
  }

  static func alpha2Country(_ alpha3: String) -> String? {
    guard alpha3.count == 3,
      alpha3.utf8.allSatisfy({ (65...90).contains($0) })
    else { return nil }
    // Foundation's ICU canonicalization resolves ISO alpha-3 region aliases
    // (TWN -> TW, USA -> US). Validate the result rather than guessing a region.
    let canonical = Locale.canonicalIdentifier(from: "und_\(alpha3)")
    guard let region = Locale(identifier: canonical).regionCode,
      region.count == 2,
      Locale.isoRegionCodes.contains(region)
    else { return nil }
    return region.lowercased()
  }
}
