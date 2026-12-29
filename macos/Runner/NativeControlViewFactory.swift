import Cocoa
import FlutterMacOS

/// 仅承载播放按钮和开关；播放器及设置状态仍由 Dart 持有。
@available(macOS 26.0, *)
final class NativeControlViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    let parameters = args as? [String: Any] ?? [:]
    let control: NSControl
    if parameters["kind"] as? String == "toggle" {
      let toggle = NativeGlassSwitch(frame: .zero)
      toggle.controlSize = .small
      control = toggle
    } else {
      let button = NativeGlassPlayButton(frame: .zero)
      button.setButtonType(.momentaryPushIn)
      button.bezelStyle = .glass
      button.borderShape = .circle
      button.tintProminence = .primary
      button.controlSize = .regular
      button.imagePosition = .imageOnly
      button.imageScaling = .scaleProportionallyDown
      button.contentTintColor = .white
      button.title = ""
      // 不注册全局键盘等价键，避免在操作其他控件时触发播放。
      button.keyEquivalent = ""
      control = button
    }
    control.identifier = NSUserInterfaceItemIdentifier("svga.native-control.\(viewId)")
    control.focusRingType = .default
    let channel = FlutterMethodChannel(
      name: "svga_viewer/native_control/\(viewId)", binaryMessenger: messenger
    )
    let binding = NativeControlBinding(control: control, parameters: parameters) { value in
      channel.invokeMethod("changed", arguments: value)
    }
    binding.onDispose = { channel.setMethodCallHandler(nil) }
    if let button = control as? NativeGlassPlayButton { button.binding = binding }
    if let toggle = control as? NativeGlassSwitch { toggle.binding = binding }
    channel.setMethodCallHandler { [weak binding] call, result in
      switch call.method {
      case "activate":
        binding?.performActivation()
        result(nil)
      case "update":
        guard let parameters = call.arguments as? [String: Any] else {
          result(FlutterError(code: "invalid_control_state", message: "控件状态无效", details: nil))
          return
        }
        binding?.apply(parameters)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    return control
  }
}

@available(macOS 26.0, *)
final class NativeGlassPlayButton: NSButton {
  var binding: NativeControlBinding?
  // 鼠标统一由 Flutter 转发，避免平台视图层吞掉事件或一次点击执行两次。
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@available(macOS 26.0, *)
final class NativeGlassSwitch: NSSwitch {
  var binding: NativeControlBinding?
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@available(macOS 26.0, *)
final class NativeControlBinding: NSObject {
  private weak var control: NSControl?
  private var value = false
  var onChanged: (Bool) -> Void
  var onDispose: (() -> Void)?

  init(control: NSControl, parameters: [String: Any], onChanged: @escaping (Bool) -> Void) {
    self.control = control
    self.onChanged = onChanged
    super.init()
    control.target = self
    control.action = #selector(activate(_:))
    apply(parameters)
  }

  func apply(_ parameters: [String: Any]) {
    guard let control = control else { return }
    value = parameters["value"] as? Bool ?? false
    control.isEnabled = parameters["enabled"] as? Bool ?? false
    let label = parameters["label"] as? String ?? ""
    control.setAccessibilityLabel(label)
    control.toolTip = label
    control.appearance = NSAppearance(named: (parameters["dark"] as? Bool ?? true) ? .darkAqua : .aqua)
    if let toggle = control as? NSSwitch {
      let state: NSControl.StateValue = value ? .on : .off
      if toggle.window != nil && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
        toggle.animator().state = state
      } else {
        toggle.state = state
      }
    }
    if let button = control as? NSButton {
      let symbol = value ? "pause.fill" : "play.fill"
      if let glyph = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)) {
        // 非模板图像保留浅色，避免玻璃按钮再次把 SF Symbol 着成深色。
        // 绘制块按系统分辨率生成，不固定为 1x 位图。
        let image = NSImage(size: glyph.size, flipped: false) { rect in
          glyph.draw(in: rect)
          NSColor.white.setFill()
          rect.fill(using: .sourceIn)
          return true
        }
        image.isTemplate = false
        button.image = image
      }
      if let argb = parameters["tint"] as? NSNumber {
        let rgba = argb.uint32Value
        button.bezelColor = NSColor(
          srgbRed: CGFloat((rgba >> 16) & 0xFF) / 255,
          green: CGFloat((rgba >> 8) & 0xFF) / 255,
          blue: CGFloat(rgba & 0xFF) / 255,
          alpha: CGFloat((rgba >> 24) & 0xFF) / 255
        )
      }
    }
  }

  func performActivation() {
    guard let control = control, control.isEnabled else { return }
    control.performClick(nil)
  }

  @objc func activate(_ sender: NSControl) {
    guard sender.isEnabled else { return }
    if let toggle = sender as? NSSwitch {
      onChanged(toggle.state == .on)
    } else {
      // 只发送意图，不在原生侧保存第二套播放状态。
      onChanged(!value)
    }
  }

  deinit { onDispose?() }
}
