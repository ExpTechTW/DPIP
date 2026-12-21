@preconcurrency import Flutter
import ImageIO
import UIKit
import zlib

// Flutter's default platform channel invokes its delegate on the main thread.
@MainActor
final class InstagramStoriesPlugin: NSObject, @preconcurrency FlutterPlugin {
  private enum Mode: String {
    case background, sticker

    var height: UInt32 { self == .background ? 1920 : 1350 }
  }

  private struct Prepared {
    let token = UUID().uuidString
    let png: Data
    let mode: Mode
    let dark: Bool
  }

  private enum Handoff {
    case idle
    case preparing(FlutterResult)
    case prepared(Prepared)
    case opening(String, FlutterResult)
    case detached
  }

  private static let storyURL = URL(
    string: "instagram-stories://share?source_application=1623967455663952")!

  private let canOpen: (URL) -> Bool?
  private let canLaunch: () -> Bool
  private let writeItems: ([[String: Any]], [UIPasteboard.OptionsKey: Any]) -> Void
  private let open: (URL, @escaping @MainActor @Sendable (Bool) -> Void) -> Void
  private let validatePng: @Sendable (Data, UInt32) -> Bool
  private var handoff = Handoff.idle

  init(
    canOpen: @escaping (URL) -> Bool?,
    canLaunch: @escaping () -> Bool,
    writeItems: @escaping ([[String: Any]], [UIPasteboard.OptionsKey: Any]) -> Void,
    open: @escaping (URL, @escaping @MainActor @Sendable (Bool) -> Void) -> Void,
    validatePng: @escaping @Sendable (Data, UInt32) -> Bool = {
      InstagramStoriesPlugin.isReportPng($0, height: $1)
    }
  ) {
    self.canOpen = canOpen
    self.canLaunch = canLaunch
    self.writeItems = writeItems
    self.open = open
    self.validatePng = validatePng
  }

  static var isEnabled: Bool {
    // Use the production bundle ID in every build mode, excluding storyqa.
    Bundle.main.bundleIdentifier == "com.exptech.dpip.dpip"
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.exptech.dpip/instagram_stories", binaryMessenger: registrar.messenger())
    let plugin = InstagramStoriesPlugin(
      canOpen: { url in
        // iOS 27 deprecates preflighting custom schemes. Its supported path
        // is to attempt the open and handle completion.
        if #available(iOS 27, *) { return nil }
        return UIApplication.shared.canOpenURL(url)
      },
      canLaunch: { UIApplication.shared.applicationState == .active },
      writeItems: { UIPasteboard.general.setItems($0, options: $1) },
      open: { UIApplication.shared.open($0, options: [:], completionHandler: $1) })
    registrar.addMethodCallDelegate(plugin, channel: channel)
    registrar.publish(plugin)
  }

  func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    detach()
  }

  func detach() {
    let previous = handoff
    handoff = .detached
    switch previous {
    case .preparing(let result): result(nil)
    case .opening(_, let result): result(false)
    default: break
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if case .detached = handoff {
      result(nil)
      return
    }
    switch call.method {
    case "isAvailable":
      guard let name = call.arguments as? String, Mode(rawValue: name) != nil else {
        result(Self.invalidArguments)
        return
      }
      result(canOpen(Self.storyURL))
    case "preparePng":
      prepare(call.arguments, result: result)
    case "sharePng", "discardPng":
      finish(call.arguments, discard: call.method == "discardPng", result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func prepare(_ arguments: Any?, result: @escaping FlutterResult) {
    guard case .idle = handoff else {
      result(Self.launchFailed("A Stories handoff is in progress"))
      return
    }
    guard let args = arguments as? [String: Any],
      let name = args["mode"] as? String,
      let mode = Mode(rawValue: name),
      let png = args["png"] as? FlutterStandardTypedData,
      png.type == .uInt8,
      let dark = args["dark"] as? NSNumber,
      CFGetTypeID(dark) == CFBooleanGetTypeID()
    else {
      result(Self.invalidArguments)
      return
    }

    let prepared = Prepared(png: png.data, mode: mode, dark: dark.boolValue)
    handoff = .preparing(result)
    Task { [weak self, validatePng] in
      let valid = await Self.validateReportPng(prepared.png, height: mode.height, using: validatePng)
      self?.didValidate(prepared, valid: valid)
    }
  }

  private func didValidate(_ prepared: Prepared, valid: Bool) {
    guard case .preparing(let result) = handoff else { return }
    handoff = .idle
    guard valid else {
      result(Self.invalidArguments)
      return
    }
    guard canOpen(Self.storyURL) != false else {
      result(
        FlutterError(
          code: "instagram_unavailable", message: "Instagram Stories URL is unavailable",
          details: nil))
      return
    }
    handoff = .prepared(prepared)
    // Release abandoned bytes if the Dart isolate exits before it sends a decision.
    let token = prepared.token
    DispatchQueue.main.asyncAfter(deadline: .now() + 300) { [weak self] in
      guard let self, case .prepared(let pending) = self.handoff, pending.token == token else {
        return
      }
      self.handoff = .idle
    }
    result(token)
  }

  private func finish(_ argument: Any?, discard: Bool, result: @escaping FlutterResult) {
    guard let token = argument as? String, case .prepared(let prepared) = handoff,
      prepared.token == token
    else {
      result(false)
      return
    }
    handoff = .idle
    guard !discard, canLaunch() else {
      result(false)
      return
    }

    let item: [String: Any]
    switch prepared.mode {
    case .background:
      item = ["com.instagram.sharedSticker.backgroundImage": prepared.png]
    case .sticker:
      item = [
        "com.instagram.sharedSticker.stickerImage": prepared.png,
        "com.instagram.sharedSticker.backgroundTopColor": prepared.dark ? "#1B2635" : "#E8F1FB",
        "com.instagram.sharedSticker.backgroundBottomColor": prepared.dark ? "#101722" : "#CBDFF2",
      ]
    }

    handoff = .opening(token, result)
    // Expiration applies to these items, including when opening fails or the
    // process exits. Never read, restore or clear the shared pasteboard in the
    // completion: another writer can replace it even after a changeCount check.
    writeItems([item], [.localOnly: true, .expirationDate: Date().addingTimeInterval(5 * 60)])
    open(Self.storyURL) { [weak self] opened in
      guard let self, case .opening(let pending, let result) = self.handoff, pending == token else {
        return
      }
      self.handoff = .idle
      if opened {
        result(true)
      } else {
        result(Self.launchFailed("iOS could not open Instagram Stories"))
      }
    }
  }

  private static func launchFailed(_ message: String) -> FlutterError {
    FlutterError(code: "launch_failed", message: message, details: nil)
  }

  private static var invalidArguments: FlutterError {
    FlutterError(
      code: "invalid_args", message: "Expected a supported report PNG and mode", details: nil)
  }

  @concurrent
  nonisolated private static func validateReportPng(
    _ data: Data, height: UInt32, using validate: @Sendable (Data, UInt32) -> Bool
  ) async -> Bool {
    autoreleasepool { validate(data, height) }
  }

  nonisolated private static func isReportPng(_ data: Data, height: UInt32) -> Bool {
    guard (45...(16 * 1024 * 1024)).contains(data.count) else { return false }
    let hasValidChunks = data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> Bool in
      func word(at offset: Int) -> UInt32 {
        UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
      }
      guard word(at: 0) == 0x8950_4E47, word(at: 4) == 0x0D0A_1A0A,
        word(at: 8) == 13, word(at: 12) == 0x4948_4452,
        word(at: 16) == 1080, word(at: 20) == height
      else { return false }

      var offset = 8
      var hasImageData = false
      while bytes.count - offset >= 12 {
        let length = Int(word(at: offset))
        guard length <= bytes.count - offset - 12 else { return false }
        let type = word(at: offset + 4)
        let checksum = crc32(
          0, bytes.baseAddress!.assumingMemoryBound(to: UInt8.self) + offset + 4,
          UInt32(length + 4))
        guard checksum == word(at: offset + 8 + length) else { return false }
        switch type {
        case 0x4948_4452 where offset != 8, 0x6163_544C: return false  // IHDR, acTL
        case 0x4944_4154: hasImageData = true  // IDAT
        case 0x4945_4E44:  // IEND
          return length == 0 && offset + 12 == bytes.count && hasImageData
        default: break
        }
        offset += 12 + length
      }
      return false
    }
    guard hasValidChunks, let source = CGImageSourceCreateWithData(data as CFData, nil),
      CGImageSourceGetCount(source) == 1
    else { return false }
    let image = CGImageSourceCreateImageAtIndex(
      source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    return image != nil && CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
  }
}
