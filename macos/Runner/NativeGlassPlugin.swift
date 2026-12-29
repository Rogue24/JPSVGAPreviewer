import Cocoa
import FlutterMacOS

/// 注册局部材质和控件；整窗背景由 FrostedWindowBackground 单独管理。
final class NativeGlassPlugin {
  private let channel: FlutterMethodChannel
  private var accessibilityObserver: NSObjectProtocol?
  private var factories: [NSObject] = []

  init(registrar: FlutterPluginRegistrar) {
    channel = FlutterMethodChannel(
      name: "svga_viewer/native_glass",
      binaryMessenger: registrar.messenger
    )
    if #available(macOS 26.0, *) {
      let glassFactory = NativeGlassViewFactory()
      registrar.register(glassFactory, withId: "svga_viewer/native_glass")
      let controlFactory = NativeControlViewFactory(messenger: registrar.messenger)
      registrar.register(controlFactory, withId: "svga_viewer/native_control")
      factories = [glassFactory, controlFactory]
    }
    channel.setMethodCallHandler { call, result in
      guard call.method == "getCapabilities" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(Self.capabilities())
    }
    accessibilityObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.channel.invokeMethod("capabilitiesChanged", arguments: Self.capabilities())
    }
  }

  static func capabilities() -> [String: Bool] {
    let supported: Bool
    if #available(macOS 26.0, *) { supported = true } else { supported = false }
    return [
      "supported": supported,
      "windowFrostedSupported": true,
      "reduceTransparency": NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency,
      "increaseContrast": NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast,
    ]
  }

  deinit {
    if let observer = accessibilityObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
    channel.setMethodCallHandler(nil)
  }
}

@available(macOS 26.0, *)
final class NativeGlassViewFactory: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    let parameters = args as? [String: Any] ?? [:]
    let glass = PointerTransparentGlassView(frame: .zero)
    let radius = (parameters["cornerRadius"] as? NSNumber)?.doubleValue ?? 0
    glass.cornerRadius = radius.isFinite ? max(0, radius) : 0
    glass.style = .regular
    glass.appearance = NSAppearance(named: (parameters["dark"] as? Bool ?? true) ? .darkAqua : .aqua)
    glass.contentView = NSView(frame: .zero)
    glass.identifier = NSUserInterfaceItemIdentifier("svga.native-glass.\(viewId)")
    glass.setAccessibilityElement(false)
    if #available(macOS 27.0, *) {
      glass.effectIsInteractive = parameters["interactive"] as? Bool ?? false
    }
    return glass
  }
}

@available(macOS 26.0, *)
final class PointerTransparentGlassView: NSGlassEffectView {
  // 原生背景不截获 Flutter 上层控件的点击、拖放、菜单或键盘焦点。
  override var acceptsFirstResponder: Bool { false }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
