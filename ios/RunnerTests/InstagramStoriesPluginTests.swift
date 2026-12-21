import Flutter
import ImageIO
import UIKit
import UniformTypeIdentifiers
import XCTest
import zlib

@testable import Runner

@MainActor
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

  private func prepare(_ mode: String, dark: Any = false, png: Data? = nil) -> FlutterMethodCall {
    FlutterMethodCall(
      methodName: "preparePng",
      arguments: [
        "mode": mode,
        "png": FlutterStandardTypedData(
          bytes: png ?? (mode == "background" ? background : sticker)),
        "dark": dark,
      ])
  }

  private func invoke(_ plugin: InstagramStoriesPlugin, _ call: FlutterMethodCall) async -> Any? {
    await withCheckedContinuation { continuation in
      plugin.handle(call) { continuation.resume(returning: $0) }
    }
  }

  private func finish(_ token: String, discard: Bool = false) -> FlutterMethodCall {
    FlutterMethodCall(methodName: discard ? "discardPng" : "sharePng", arguments: token)
  }

  private func preparedToken(_ plugin: InstagramStoriesPlugin, _ call: FlutterMethodCall)
    async throws -> String
  {
    let response = await invoke(plugin, call)
    return try XCTUnwrap(response as? String)
  }

  func testProductionRunnerEnablesStoriesWithoutAnOverride() {
    XCTAssertTrue(InstagramStoriesPlugin.isEnabled)
  }

  func testBackgroundWritesOnlyOriginalPNGAndExpiresBeforeLaunching() async throws {
    var wroteItems = false
    var reply: Any?
    let started = Date()
    let plugin = InstagramStoriesPlugin(
      canOpen: {
        XCTAssertEqual($0.absoluteString, self.storyURL)
        return true
      },
      canLaunch: { true },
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

    let token = try await preparedToken(plugin, prepare("background"))
    XCTAssertFalse(wroteItems)
    plugin.handle(finish(token)) { reply = $0 }
    XCTAssertEqual(reply as? Bool, true)
  }

  func testStickerWritesOriginalPNGAndThemeColorsAndReportsFailedLaunch() async throws {
    for (dark, top, bottom) in [(false, "#E8F1FB", "#CBDFF2"), (true, "#1B2635", "#101722")] {
      let plugin = InstagramStoriesPlugin(
        canOpen: { _ in true },
        canLaunch: { true },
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
      let token = try await preparedToken(plugin, prepare("sticker", dark: dark))
      let reply = await invoke(plugin, finish(token))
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
        canLaunch: { true },
        writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
        open: { _, _ in XCTFail("Unexpected URL launch") })
      var reply: Any?
      plugin.handle(FlutterMethodCall(methodName: "isAvailable", arguments: "sticker")) {
        reply = $0
      }
      XCTAssertEqual(reply as? Bool, available)
    }
  }

  func testUnavailableDoesNotTouchPasteboardOrAttemptLaunch() async {
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in false },
      canLaunch: { true },
      writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
      open: { _, _ in XCTFail("Unexpected URL launch") })
    let reply = await invoke(plugin, prepare("background"))
    XCTAssertEqual((reply as? FlutterError)?.code, "instagram_unavailable")
  }

  func testRejectsUnsupportedMethodAndInvalidArgumentsBeforeHandoff() async {
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in
        XCTFail("Unexpected URL query")
        return true
      },
      canLaunch: { true },
      writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
      open: { _, _ in XCTFail("Unexpected URL launch") })
    var reply: Any?
    plugin.handle(FlutterMethodCall(methodName: "unknown", arguments: nil)) { reply = $0 }
    XCTAssertTrue(reply as AnyObject === FlutterMethodNotImplemented)
    var badChecksum = sticker
    badChecksum[32] ^= 1
    let invalid = [
      prepare("unknown"), FlutterMethodCall(methodName: "preparePng", arguments: nil),
      prepare("sticker", dark: 1), prepare("sticker", png: background),
      prepare("background", png: sticker), prepare("sticker", png: makePng(width: 1, height: 1)),
      prepare("sticker", png: sticker.dropLast()), prepare("sticker", png: badChecksum),
      prepare("sticker", png: Data(count: 16 * 1024 * 1024 + 1)),
    ]
    for call in invalid {
      reply = await invoke(plugin, call)
      XCTAssertEqual((reply as? FlutterError)?.code, "invalid_args")
    }
  }

  func testUnknownAvailabilityAttemptsOpenAndFailureLeavesNewClipboardWriteAlone() async throws {
    var clipboard: [[String: Any]] = []
    var complete: (@MainActor @Sendable (Bool) -> Void)?
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in nil },
      canLaunch: { true },
      writeItems: { items, _ in clipboard = items },
      open: { _, completion in complete = completion })
    var first: Any?
    var second: Any?
    let token = try await preparedToken(plugin, prepare("sticker"))
    plugin.handle(finish(token)) { first = $0 }
    plugin.handle(prepare("background")) { second = $0 }
    XCTAssertEqual((second as? FlutterError)?.code, "launch_failed")
    XCTAssertEqual(clipboard.first?["com.instagram.sharedSticker.stickerImage"] as? Data, sticker)

    // Simulate a user's copy while UIKit is completing the launch.
    clipboard = [["public.utf8-plain-text": "user copy"]]
    complete?(false)
    XCTAssertEqual((first as? FlutterError)?.code, "launch_failed")
    XCTAssertEqual(clipboard.first?["public.utf8-plain-text"] as? String, "user copy")

    let nextToken = try await preparedToken(plugin, prepare("background"))
    let previous = complete
    plugin.handle(finish(nextToken)) { second = $0 }
    second = nil
    previous?(true)
    XCTAssertNil(second)
    complete?(true)
    XCTAssertEqual(second as? Bool, true)
    XCTAssertEqual(
      clipboard.first?["com.instagram.sharedSticker.backgroundImage"] as? Data, background)
  }

  func testDiscardAndInactiveHandoffConsumeTheTokenWithoutOpening() async throws {
    var active = true
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in true },
      canLaunch: { active },
      writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
      open: { _, _ in XCTFail("Unexpected URL launch") })
    let first = try await preparedToken(plugin, prepare("sticker"))
    let unknown = await invoke(plugin, finish("wrong-token"))
    XCTAssertEqual(unknown as? Bool, false)
    let discard = await invoke(plugin, finish(first, discard: true))
    XCTAssertEqual(discard as? Bool, false)
    let second = try await preparedToken(plugin, prepare("background"))
    let replay = await invoke(plugin, finish(first))
    XCTAssertEqual(replay as? Bool, false)
    active = false
    let inactive = await invoke(plugin, finish(second))
    XCTAssertEqual(inactive as? Bool, false)
    active = true
    let late = await invoke(plugin, finish(second))
    XCTAssertEqual(late as? Bool, false)
  }

  func testValidationRunsOffMainAndDetachCompletesThePendingCallOnce() async throws {
    let started = expectation(description: "validation started")
    let allowCompletion = DispatchSemaphore(value: 0)
    let expected = background
    var replies: [Any?] = []
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in
        XCTFail("Unexpected URL query")
        return true
      },
      canLaunch: { true },
      writeItems: { _, _ in XCTFail("Unexpected pasteboard write") },
      open: { _, _ in XCTFail("Unexpected URL launch") },
      validatePng: { png, height in
        XCTAssertFalse(Thread.isMainThread)
        XCTAssertEqual(png, expected)
        XCTAssertEqual(height, 1920)
        started.fulfill()
        return allowCompletion.wait(timeout: .now() + 5) == .success
      })
    XCTAssertTrue(plugin.responds(to: NSSelectorFromString("detachFromEngineForRegistrar:")))
    plugin.handle(prepare("background")) { replies.append($0) }
    await fulfillment(of: [started], timeout: 5)
    let overlapping = await invoke(plugin, prepare("sticker"))
    XCTAssertEqual((overlapping as? FlutterError)?.code, "launch_failed")
    XCTAssertTrue(replies.isEmpty)
    plugin.detach()
    plugin.detach()
    XCTAssertEqual(replies.count, 1)
    XCTAssertNil(replies[0])
    allowCompletion.signal()
  }

  func testValidAssetAtTheSizeLimitIsStagedWithoutReencoding() async throws {
    let length = 16 * 1024 * 1024 - sticker.count - 12
    var chunk = Data("prIv".utf8)
    chunk.append(Data(count: length))
    let checksum = chunk.withUnsafeBytes { bytes in
      crc32(0, bytes.bindMemory(to: UInt8.self).baseAddress, UInt32(bytes.count))
    }
    var png = Data(sticker.dropLast(12))
    withUnsafeBytes(of: UInt32(length).bigEndian) { png.append(contentsOf: $0) }
    png.append(chunk)
    withUnsafeBytes(of: UInt32(checksum).bigEndian) { png.append(contentsOf: $0) }
    png.append(sticker.suffix(12))
    XCTAssertEqual(png.count, 16 * 1024 * 1024)
    let plugin = InstagramStoriesPlugin(
      canOpen: { _ in true },
      canLaunch: { true },
      writeItems: { items, _ in
        XCTAssertTrue(Thread.isMainThread)
        XCTAssertEqual(items.first?["com.instagram.sharedSticker.stickerImage"] as? Data, png)
      },
      open: { _, completion in
        XCTAssertTrue(Thread.isMainThread)
        completion(true)
      })
    let token = try await preparedToken(plugin, prepare("sticker", png: png))
    let result = await invoke(plugin, finish(token))
    XCTAssertEqual(result as? Bool, true)
  }
}
