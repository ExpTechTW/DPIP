import Flutter
import ImageIO
import UIKit
import zlib

final class InstagramStoriesPlugin: NSObject, FlutterPlugin {
  private enum Mode: String {
    case background, sticker

    var height: UInt32 { self == .background ? 1920 : 1350 }
  }

  private static let storyURL = URL(
    string: "instagram-stories://share?source_application=1623967455663952")!

  private let canOpen: (URL) -> Bool?
  private let writeItems: ([[String: Any]], [UIPasteboard.OptionsKey: Any]) -> Void
  private let open: (URL, @escaping (Bool) -> Void) -> Void
  private var opening = false

  init(
    canOpen: @escaping (URL) -> Bool?,
    writeItems: @escaping ([[String: Any]], [UIPasteboard.OptionsKey: Any]) -> Void,
    open: @escaping (URL, @escaping (Bool) -> Void) -> Void
  ) {
    self.canOpen = canOpen
    self.writeItems = writeItems
    self.open = open
  }

  static var isEnabled: Bool {
    Bundle.main.object(forInfoDictionaryKey: "DPIPInstagramStoriesEnabled") as? String == "true"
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
      writeItems: { UIPasteboard.general.setItems($0, options: $1) },
      open: { UIApplication.shared.open($0, options: [:], completionHandler: $1) })
    registrar.addMethodCallDelegate(plugin, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "isAvailable" {
      guard let name = call.arguments as? String, Mode(rawValue: name) != nil else {
        result(Self.invalidArguments)
        return
      }
      result(canOpen(Self.storyURL))
      return
    }
    guard call.method == "sharePng" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard !opening else {
      result(
        FlutterError(
          code: "launch_failed", message: "A Stories launch is in progress", details: nil))
      return
    }
    guard let args = call.arguments as? [String: Any],
      let name = args["mode"] as? String,
      let mode = Mode(rawValue: name),
      let png = args["png"] as? FlutterStandardTypedData,
      png.type == .uInt8,
      let dark = args["dark"] as? NSNumber,
      CFGetTypeID(dark) == CFBooleanGetTypeID(),
      Self.isReportPng(png.data, height: mode.height)
    else {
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

    let item: [String: Any]
    switch mode {
    case .background:
      item = ["com.instagram.sharedSticker.backgroundImage": png.data]
    case .sticker:
      item = [
        "com.instagram.sharedSticker.stickerImage": png.data,
        "com.instagram.sharedSticker.backgroundTopColor": dark.boolValue ? "#1B2635" : "#E8F1FB",
        "com.instagram.sharedSticker.backgroundBottomColor": dark.boolValue ? "#101722" : "#CBDFF2",
      ]
    }

    opening = true
    // Expiration applies to these items, including when opening fails or the
    // process exits. Never read, restore or clear the shared pasteboard in the
    // completion: another writer can replace it even after a changeCount check.
    writeItems([item], [.localOnly: true, .expirationDate: Date().addingTimeInterval(5 * 60)])
    open(Self.storyURL) { [self] opened in
      opening = false
      if opened {
        result(true)
      } else {
        result(
          FlutterError(
            code: "launch_failed", message: "iOS could not open Instagram Stories", details: nil))
      }
    }
  }

  private static var invalidArguments: FlutterError {
    FlutterError(
      code: "invalid_args", message: "Expected a supported report PNG and mode", details: nil)
  }

  private static func isReportPng(_ data: Data, height: UInt32) -> Bool {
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
