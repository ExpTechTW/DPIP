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

  func testUnknownMethodIsNotImplemented() {
    var called = false
    StoreUpdatePlugin().handle(FlutterMethodCall(methodName: "unknown", arguments: nil)) { value in
      called = true
      XCTAssertTrue(value as AnyObject === FlutterMethodNotImplemented)
    }
    XCTAssertTrue(called)
  }
}
