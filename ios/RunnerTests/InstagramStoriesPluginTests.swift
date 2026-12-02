import Flutter
import ImageIO
import UIKit
import UniformTypeIdentifiers
import XCTest

@testable import Runner

final class InstagramStoriesPluginTests: XCTestCase {
  private let storyURL = "instagram-stories://share?source_application=1623967455663952"
  private lazy var background = makePng(width: 1080, height: 1920)
  private lazy var sticker = makePng(width: 1080, height: 1350)

  private func makePng(width: Int, height: Int) -> Data {
    let context = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let data = NSMutableData()
    let encoder = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(encoder, context.makeImage()!, nil)
    XCTAssertTrue(CGImageDestinationFinalize(encoder))
    return data as Data
  }

  private func share(_ mode: String, dark: Any = false, png: Data? = nil) -> FlutterMethodCall {
    FlutterMethodCall(
      methodName: "sharePng",
      arguments: [
        "mode": mode,
        "png": FlutterStandardTypedData(
          bytes: png ?? (mode == "background" ? background : sticker)),
        "dark": dark,
      ])
  }

  func testBackgroundWritesOnlyOriginalPNGAndExpiresBeforeLaunching() {
    var wroteItems = false
    var reply: Any?
    let started = Date()
    let plugin = InstagramStoriesPlugin(
      canOpen: {
        XCTAssertEqual($0.absoluteString, self.storyURL)
        return true
      },
      writeItems: { items, options in
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(
          items.first?["com.instagram.sharedSticker.backgroundImage"] as? Data, self.background)
        XCTAssertEqual(items.first?.count, 1)
        XCTAssertEqual(options[.localOnly] as? Bool, true)
        guard let expiration = options[.expirationDate] as? Date else {
          return XCTFail("Expected a pasteboard expiration")
        }
        XCTAssertGreaterThanOrEqual(expiration, started.addingTimeInterval(300))
        XCTAssertLessThanOrEqual(expiration, Date().addingTimeInterval(300))
        wroteItems = true
      },
      open: { url, completion in
        XCTAssertTrue(wroteItems)
        XCTAssertNil(reply)
        XCTAssertEqual(url.absoluteString, self.storyURL)
        completion(true)
      })

    plugin.handle(share("background")) { reply = $0 }
    XCTAssertEqual(reply as? Bool, true)
  }

  func testStickerWritesOriginalPNGAndThemeColorsAndReportsFailedLaunch() {
    for (dark, top, bottom) in [(false, "#E8F1FB", "#CBDFF2"), (true, "#1B2635", "#101722")] {
      let plugin = InstagramStoriesPlugin(
        canOpen: { _ in true },
        writeItems: { items, _ in
          XCTAssertEqual(items.count, 1)
          XCTAssertEqual(items.first?.count, 3)
          XCTAssertEqual(
            items.first?["com.instagram.sharedSticker.stickerImage"] as? Data, self.sticker)
          XCTAssertEqual(
            items.first?["com.instagram.sharedSticker.backgroundTopColor"] as? String, top)
          XCTAssertEqual(
            items.first?["com.instagram.sharedSticker.backgroundBottomColor"] as? String, bottom)
        },
        open: { _, completion in completion(false) })
      var reply: Any?
      plugin.handle(share("sticker", dark: dark)) { reply = $0 }
      XCTAssertEqual((reply as? FlutterError)?.code, "launch_failed")
    }
  }

  func testAvailabilityOnlyChecksTheStoriesURL() {
    let states: [Bool?] = [true, false, nil]
    for available in states {
      let plugin = InstagramStoriesPlugin(
        canOpen: {
          XCTAssertEqual($0.absoluteString, self.storyURL)
          return available
        },
        writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
        open: { _, _ in XCTFail("Unexpected URL launch") })
      var reply: Any?
      plugin.handle(FlutterMethodCall(methodName: "isAvailable", arguments: "sticker")) {
        reply = $0
      }
      XCTAssertEqual(reply as? Bool, available)
    }
  }

  func testUnavailableDoesNotTouchPasteboardOrAttemptLaunch() {
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in false },
      writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
      open: { _, _ in XCTFail("Unexpected URL launch") })
    var reply: Any?
    plugin.handle(share("background")) { reply = $0 }
    XCTAssertEqual((reply as? FlutterError)?.code, "instagram_unavailable")
  }

  func testRejectsUnsupportedMethodAndInvalidArgumentsBeforeHandoff() {
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in
        XCTFail("Unexpected URL query")
        return true
      },
      writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
      open: { _, _ in XCTFail("Unexpected URL launch") })
    var reply: Any?
    plugin.handle(FlutterMethodCall(methodName: "unknown", arguments: nil)) { reply = $0 }
    XCTAssertTrue(reply as AnyObject === FlutterMethodNotImplemented)
    var badChecksum = sticker
    badChecksum[32] ^= 1
    let invalid = [
      share("unknown"), FlutterMethodCall(methodName: "sharePng", arguments: nil),
      share("sticker", dark: 1), share("sticker", png: background),
      share("background", png: sticker), share("sticker", png: makePng(width: 1, height: 1)),
      share("sticker", png: sticker.dropLast()), share("sticker", png: badChecksum),
      share("sticker", png: Data(count: 16 * 1024 * 1024 + 1)),
    ]
    for call in invalid {
      plugin.handle(call) { reply = $0 }
      XCTAssertEqual((reply as? FlutterError)?.code, "invalid_args")
    }
  }

  func testUnknownAvailabilityAttemptsOpenAndFailureLeavesNewClipboardWriteAlone() {
    var clipboard: [[String: Any]] = []
    var complete: ((Bool) -> Void)?
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in nil },
      writeItems: { items, _ in clipboard = items },
      open: { _, completion in complete = completion })
    var first: Any?
    var second: Any?
    plugin.handle(share("sticker")) { first = $0 }
    plugin.handle(share("background")) { second = $0 }
    XCTAssertEqual((second as? FlutterError)?.code, "launch_failed")
    XCTAssertEqual(clipboard.first?["com.instagram.sharedSticker.stickerImage"] as? Data, sticker)

    // Simulate a user's copy while UIKit is completing the launch.
    clipboard = [["public.utf8-plain-text": "user copy"]]
    complete?(false)
    XCTAssertEqual((first as? FlutterError)?.code, "launch_failed")
    XCTAssertEqual(clipboard.first?["public.utf8-plain-text"] as? String, "user copy")

    plugin.handle(share("background")) { second = $0 }
    complete?(true)
    XCTAssertEqual(second as? Bool, true)
    XCTAssertEqual(
      clipboard.first?["com.instagram.sharedSticker.backgroundImage"] as? Data, background)
  }
}
