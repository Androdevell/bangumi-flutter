import Flutter
import UIKit

final class NavigationGlassFactory: NSObject, FlutterPlatformViewFactory {
  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let settings = args as? [String: Bool]
    return NavigationGlass(
      dark: settings?["dark"] == true,
      overLandscape: settings?["overLandscape"] == true,
      diagnostics: settings?["diagnostics"] == true
    )
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private final class NavigationGlass: NSObject, FlutterPlatformView {
  private let material: NavigationMaterial

  init(dark: Bool, overLandscape: Bool, diagnostics: Bool) {
    material = NavigationMaterial(dark: dark, overLandscape: overLandscape, diagnostics: diagnostics)
    super.init()
  }

  func view() -> UIView { material }
}

private final class NavigationMaterial: UIVisualEffectView {
  private let diagnostics: Bool
  private let overLandscape: Bool

  init(dark: Bool, overLandscape: Bool, diagnostics: Bool) {
    self.overLandscape = overLandscape
    self.diagnostics = diagnostics
    super.init(effect: nil)
    overrideUserInterfaceStyle = dark ? .dark : .light
    isUserInteractionEnabled = false
    accessibilityElementsHidden = true
    layer.cornerRadius = 32
    layer.cornerCurve = .continuous
    updateMaterial()
    NotificationCenter.default.addObserver(
      self, selector: #selector(updateMaterial),
      name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil
    )
  }

  required init?(coder: NSCoder) { fatalError("Use the platform view factory") }

  @objc private func updateMaterial() {
    layer.borderWidth = 0
    if UIAccessibility.isReduceTransparencyEnabled {
      effect = nil
      clipsToBounds = true
      backgroundColor = .secondarySystemBackground
    } else if #available(iOS 26, *) {
      backgroundColor = .clear
      clipsToBounds = false
      cornerConfiguration = .capsule(maximumRadius: 32)
      effect = UIGlassEffect(style: overLandscape ? .clear : .regular)
      if overLandscape {
        layer.borderColor = UIColor.white.withAlphaComponent(0.52).cgColor
        layer.borderWidth = 0.8
      }
      if diagnostics { NSLog("BangumiPerf phase=native-liquid-glass") }
    } else {
      backgroundColor = .clear
      clipsToBounds = true
      effect = UIBlurEffect(style: .systemMaterial)
    }
  }
}
