import Flutter
import XCTest

@testable import Runner

final class StoreUpdatePluginTests: XCTestCase {
  func testConvertsStorefrontISOAlpha3ToAlpha2() {
    for (alpha3, alpha2) in [
      "TWN": "tw", "USA": "us", "GBR": "gb", "JPN": "jp", "DEU": "de",
      "CAN": "ca", "HKG": "hk", "KOR": "kr", "CHE": "ch", "CIV": "ci",
    ] {
      XCTAssertEqual(StoreUpdatePlugin.alpha2Country(alpha3), alpha2, alpha3)
    }
  }

  func testRejectsUnknownOrMalformedCountryWithoutGuessing() {
    for code in ["", "ZZZ", "TW", "twn", "123", "TWN "] {
      XCTAssertNil(StoreUpdatePlugin.alpha2Country(code), code)
    }
  }

  func testStorefrontReplyIsTheLookupCountry() {
    XCTAssertEqual(StoreUpdatePlugin.reply(alpha3: "TWN") as? String, "tw")
  }

  func testNoStorefrontIsTheSignedOutCode() {
    let reply = StoreUpdatePlugin.reply(alpha3: nil) as? FlutterError
    XCTAssertEqual(reply?.code, "storefront_unavailable")
  }

  func testStorefrontWithoutAlpha2IsItsOwnCode() {
    // Kosovo's storefront is XKS, which has no ISO alpha-2 region.
    let reply = StoreUpdatePlugin.reply(alpha3: "XKS") as? FlutterError
    XCTAssertEqual(reply?.code, "storefront_country_invalid")
    XCTAssertEqual(reply?.details as? String, "XKS")
  }

  func testUnknownMethodIsNotImplemented() {
    var called = false
    StoreUpdatePlugin().handle(FlutterMethodCall(methodName: "unknown", arguments: nil)) { value in
      called = true
      XCTAssertTrue(value as AnyObject === FlutterMethodNotImplemented)
    }
    XCTAssertTrue(called)
  }
}
