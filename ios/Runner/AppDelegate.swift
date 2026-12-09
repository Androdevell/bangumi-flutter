import Flutter
import ImageIO
import Security
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, UIDocumentPickerDelegate {
  private let vaultQueue = DispatchQueue(label: "com.bgm.irena.keychain")
  private let imageQueue = DispatchQueue(label: "com.bgm.irena.image-preview", qos: .userInitiated)
  private var export: (directory: URL, result: FlutterResult)?
  private var links: FlutterMethodChannel?
  private var pendingLink: String?
  private var readyForLinks = false
  private var launchCover: UIView?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    registrar(forPlugin: "BangumiNavigationGlass")?.register(
      NavigationGlassFactory(), withId: "com.bgm.irena/navigation-glass"
    )
    if let window = window, let controller = window.rootViewController as? FlutterViewController {
      registerChannels(controller)
      showLaunchCover(in: window)
    }
    if let url = launchOptions?[.url] as? URL, let link = bangumiLink(from: url) {
      pendingLink = link
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// 沿用系统启动界面的布局，等 Flutter 首个可用页面绘制好再移除遮盖。
  private func showLaunchCover(in window: UIWindow) {
    guard let name = Bundle.main.object(forInfoDictionaryKey: "UILaunchStoryboardName") as? String,
          let cover = UIStoryboard(name: name, bundle: nil).instantiateInitialViewController()?.view
    else { return }
    cover.frame = window.bounds
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.accessibilityElementsHidden = true
    window.addSubview(cover)
    launchCover = cover
    DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in
      self?.finishLaunch(reduceMotion: true, diagnostics: false)
    }
  }

  private func finishLaunch(reduceMotion: Bool, diagnostics: Bool) {
    guard let cover = launchCover else { return }
    launchCover = nil
    let animated = !reduceMotion && !UIAccessibility.isReduceMotionEnabled
    if diagnostics { NSLog("BangumiPerf phase=launch-handoff style=%@", animated ? "animated" : "instant") }
    let remove = {
      cover.removeFromSuperview()
      if diagnostics { NSLog("BangumiPerf phase=launch-complete") }
    }
    guard animated else { remove(); return }
    let logo = cover.viewWithTag(1)
    UIView.animate(withDuration: 0.28, delay: 0, options: .curveEaseInOut) {
      logo?.transform = CGAffineTransform(translationX: 0, y: -8).scaledBy(x: 0.94, y: 0.94)
      cover.alpha = 0
    } completion: { _ in
      remove()
    }
  }

  private func registerChannels(_ controller: FlutterViewController) {
    let messenger = controller.binaryMessenger
    FlutterMethodChannel(name: "com.bgm.irena/launch", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "ready" else { result(FlutterMethodNotImplemented); return }
        let arguments = call.arguments as? [String: Bool]
        self?.finishLaunch(
          reduceMotion: arguments?["reduceMotion"] == true,
          diagnostics: arguments?["diagnostics"] == true
        )
        result(nil)
      }
    FlutterMethodChannel(name: "com.xiaoyv.bangumi/secure-storage", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        self?.vaultQueue.async {
          let response = KeychainVault.handle(call)
          DispatchQueue.main.async { result(response) }
        }
      }
    FlutterMethodChannel(name: "com.bgm.irena/app-icon", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "setAppIcon" else { result(FlutterMethodNotImplemented); return }
        guard let args = call.arguments as? [String: Any],
              let style = args["style"] as? String, ["anime", "classic"].contains(style) else {
          result(false)
          return
        }
        let app = UIApplication.shared
        let icon = style == "anime" ? "AnimeIcon" : nil
        if app.alternateIconName == icon {
          result(true)
        } else if app.supportsAlternateIcons {
          app.setAlternateIconName(icon) { error in
            DispatchQueue.main.async { result(error == nil) }
          }
        } else {
          result(false)
        }
      }
    FlutterMethodChannel(name: "com.bgm.irena/media", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self, weak controller] call, result in
        guard let self = self else { result(false); return }
        switch call.method {
        case "saveImage":
          guard let controller = controller else { result(false); return }
          self.exportImage(call, from: controller, result: result)
        case "resizeImage":
          guard let args = call.arguments as? [String: Any],
                let path = args["path"] as? String, let format = args["format"] as? String
          else { result(false); return }
          self.imageQueue.async {
            let resized = Self.resizeImage(at: path, format: format)
            DispatchQueue.main.async { result(resized) }
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    let links = FlutterMethodChannel(name: "com.bgm.irena/links", binaryMessenger: messenger)
    links.setMethodCallHandler { [weak self] call, result in
      guard call.method == "initialLink" else { result(FlutterMethodNotImplemented); return }
      self?.readyForLinks = true
      result(self?.pendingLink)
      self?.pendingLink = nil
    }
    self.links = links
  }

  override func application(
    _ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    guard let link = bangumiLink(from: url) else {
      return super.application(app, open: url, options: options)
    }
    if readyForLinks {
      links?.invokeMethod("link", arguments: link)
    } else {
      pendingLink = link
    }
    return true
  }

  /// 解包快捷指令传入的链接，作品和路径仍交给 Flutter 的站内链接解析器验证。
  private func bangumiLink(from url: URL) -> String? {
    guard url.scheme == "bangumi-flutter", url.host == "open",
          let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "url" })?.value,
          value.utf8.count <= 8192 else { return nil }
    return value
  }

  private static let maxImageBytes = 20 * 1024 * 1024

  private static func imageCacheDirectory(_ name: String) -> URL? {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
      .appendingPathComponent("bangumi-cache-v1/\(name)", isDirectory: true)
      .resolvingSymlinksInPath()
  }

  private static func isImageTransfer(_ file: URL) -> Bool {
    let folder = file.deletingLastPathComponent()
    return file.lastPathComponent == "image.part" &&
      folder.lastPathComponent.hasPrefix("transfer-") &&
      folder.deletingLastPathComponent().path == imageCacheDirectory("transfers")?.path
  }

  private static func isBoundedImageFile(_ file: URL) -> Bool {
    guard let info = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
          info.isRegularFile == true, let size = info.fileSize else { return false }
    return (1...maxImageBytes).contains(size)
  }

  /// 在后台生成单帧 PNG/JPEG 缩略图，保持透明度和 EXIF 方向。
  private static func resizeImage(at path: String, format: String) -> Bool {
    let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
    guard ["jpeg", "png"].contains(format), isImageTransfer(file), isBoundedImageFile(file)
    else { return false }
    let type = (format == "jpeg" ? UTType.jpeg.identifier : UTType.png.identifier) as CFString
    let options = [kCGImageSourceShouldCache: false] as CFDictionary
    guard let source = CGImageSourceCreateWithURL(file as CFURL, options),
          let sourceType = CGImageSourceGetType(source), CFEqual(sourceType, type),
          CGImageSourceGetCount(source) == 1,
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, options) as? [CFString: Any],
          let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
          let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
          (1...12288).contains(width), (1...12288).contains(height), width * height <= 48 * 1024 * 1024
    else { return false }
    let thumbnailOptions: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 2048,
    ]
    let data = NSMutableData()
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary),
          let destination = CGImageDestinationCreateWithData(data, type, 1, nil)
    else { return false }
    let encoding = format == "jpeg" ? [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary : nil
    CGImageDestinationAddImage(destination, image, encoding)
    guard CGImageDestinationFinalize(destination), (1...maxImageBytes).contains(data.length) else {
      return false
    }
    do {
      try (data as Data).write(to: file, options: .atomic)
      return true
    } catch {
      return false
    }
  }

  /// 使用文件选择器导出原始字节，离开选择器时清除应用临时副本。
  private func exportImage(_ call: FlutterMethodCall, from controller: UIViewController,
                           result: @escaping FlutterResult) {
    guard export == nil, let args = call.arguments as? [String: Any],
          let path = args["path"] as? String, let name = args["name"] as? String,
          name.range(of: #"\Abangumi-[0-9]+\.(jpg|png|gif|webp|bmp|avif)\z"#,
                     options: .regularExpression) != nil else { result(false); return }
    let files = FileManager.default
    let source = URL(fileURLWithPath: path).resolvingSymlinksInPath()
    let temporary = files.temporaryDirectory.resolvingSymlinksInPath()
    guard source.deletingLastPathComponent().path == Self.imageCacheDirectory("images")?.path ||
            Self.isImageTransfer(source), Self.isBoundedImageFile(source)
    else { result(false); return }
    let folder = temporary.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let copy = folder.appendingPathComponent(name)
    do {
      try files.createDirectory(at: folder, withIntermediateDirectories: false)
      try files.copyItem(at: source, to: copy)
    } catch {
      try? files.removeItem(at: folder)
      result(false)
      return
    }
    var presenter = controller
    while let presented = presenter.presentedViewController { presenter = presented }
    guard presenter.viewIfLoaded?.window != nil, !presenter.isBeingDismissed else {
      try? files.removeItem(at: folder)
      result(false)
      return
    }
    export = (directory: folder, result: result)
    let picker = UIDocumentPickerViewController(forExporting: [copy], asCopy: true)
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    finishExport(success: !urls.isEmpty)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finishExport(success: false)
  }

  private func finishExport(success: Bool) {
    guard let pending = export else { return }
    export = nil
    try? FileManager.default.removeItem(at: pending.directory)
    pending.result(success)
  }
}

/// 会话和设置沿用 Dart 端键名，读写串行并保存在当前设备的 Keychain。
private enum KeychainVault {
  static func handle(_ call: FlutterMethodCall) -> Any? {
    guard let args = call.arguments as? [String: Any], let key = args["key"] as? String,
          !key.isEmpty else {
      return FlutterError(code: "invalidArguments", message: nil, details: nil)
    }
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.bgm.irena.secure-storage",
      kSecAttrAccount as String: key,
      kSecAttrSynchronizable as String: false,
    ]
    var status: OSStatus
    switch call.method {
    case "read":
      var item: CFTypeRef?
      var lookup = query
      lookup[kSecReturnData as String] = true
      lookup[kSecMatchLimit as String] = kSecMatchLimitOne
      status = SecItemCopyMatching(lookup as CFDictionary, &item)
      if status == errSecItemNotFound { return nil }
      if status == errSecSuccess {
        if let data = item as? Data, let text = String(data: data, encoding: .utf8) { return text }
        status = errSecDecode
      }
    case "write":
      guard let value = args["value"] as? String else {
        return FlutterError(code: "invalidArguments", message: nil, details: nil)
      }
      let data = Data(value.utf8)
      status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
      if status == errSecItemNotFound {
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        status = SecItemAdd(item as CFDictionary, nil)
      }
    case "delete":
      status = SecItemDelete(query as CFDictionary)
      if status == errSecItemNotFound { return nil }
    default:
      return FlutterMethodNotImplemented
    }
    return status == errSecSuccess ? nil : FlutterError(code: "keychainError", message: nil, details: status)
  }
}
