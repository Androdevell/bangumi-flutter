import Flutter
import UIKit

final class NavigationGlassFactory: NSObject, FlutterPlatformViewFactory {
  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let settings = args as? [String: Any]
    return NavigationGlass(
      dark: settings?["dark"] as? Bool == true,
      radius: CGFloat(settings?["radius"] as? Double ?? 32),
      diagnostics: settings?["diagnostics"] as? Bool == true
    )
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private final class NavigationGlass: NSObject, FlutterPlatformView {
  private let material: NavigationMaterial

  init(dark: Bool, radius: CGFloat, diagnostics: Bool) {
    material = NavigationMaterial(dark: dark, radius: radius, diagnostics: diagnostics)
    super.init()
  }

  func view() -> UIView { material }
}

private final class NavigationMaterial: UIVisualEffectView {
  private let diagnostics: Bool

  init(dark: Bool, radius: CGFloat, diagnostics: Bool) {
    self.diagnostics = diagnostics
    super.init(effect: nil)
    overrideUserInterfaceStyle = dark ? .dark : .light
    isUserInteractionEnabled = false
    accessibilityElementsHidden = true
    layer.cornerRadius = radius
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
      cornerConfiguration = .capsule(maximumRadius: layer.cornerRadius)
      effect = UIGlassEffect(style: .clear)
      layer.borderColor = UIColor.white.withAlphaComponent(0.52).cgColor
      layer.borderWidth = 0.8
      if diagnostics { NSLog("BangumiPerf phase=native-liquid-glass") }
    } else {
      backgroundColor = .clear
      clipsToBounds = true
      effect = UIBlurEffect(style: .systemMaterial)
    }
  }
}
