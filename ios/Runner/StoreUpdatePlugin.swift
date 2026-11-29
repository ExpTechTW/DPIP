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
    guard let storefront = SKPaymentQueue.default().storefront else {
      result(FlutterError(
        code: "storefront_unavailable", message: "StoreKit has no current storefront.", details: nil))
      return
    }
    guard let country = Self.alpha2Country(storefront.countryCode) else {
      result(FlutterError(
        code: "storefront_country_invalid", message: "Cannot map the StoreKit country to ISO alpha-2.",
        details: storefront.countryCode))
      return
    }
    result(country)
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
