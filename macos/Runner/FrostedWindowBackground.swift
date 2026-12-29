import Cocoa

/// App 内容区的深色磨砂底层。标题栏保持实色，不替换 Flutter 控制器。
final class FrostedWindowBackground {
  static let solidColor = NSColor(srgbRed: 21.0 / 255, green: 23.0 / 255, blue: 27.0 / 255, alpha: 1)
  let effectView: NSVisualEffectView
  private weak var window: NSWindow?
  private let setRendererBackground: (NSColor) -> Void
  private var observer: NSObjectProtocol?
  private(set) var isEnabled = false

  init(window: NSWindow, contentView: NSView, setRendererBackground: @escaping (NSColor) -> Void) {
    self.window = window
    self.setRendererBackground = setRendererBackground
    let effect = PointerTransparentWindowEffect(frame: contentView.bounds)
    effect.identifier = NSUserInterfaceItemIdentifier("svga.window-frosted-background")
    effect.autoresizingMask = [.width, .height]
    effect.material = .hudWindow
    effect.blendingMode = .behindWindow
    effect.state = .active
    effect.appearance = NSAppearance(named: .darkAqua)
    effect.setAccessibilityElement(false)
    effectView = effect
    // 原渲染视图、响应链和 contentViewController 都保留原位。
    contentView.addSubview(effect, positioned: .below, relativeTo: nil)
    refreshAccessibility()
    observer = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
      object: nil, queue: .main
    ) { [weak self] _ in self?.refreshAccessibility() }
  }

  private func refreshAccessibility() {
    apply(
      reduceTransparency: NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency,
      increaseContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    )
  }

  func apply(reduceTransparency: Bool, increaseContrast: Bool) {
    guard let window = window else { return }
    isEnabled = !reduceTransparency && !increaseContrast
    // 只固定本 App 窗口的深色外观，不改变系统或其他 App 的主题。
    window.appearance = NSAppearance(named: .darkAqua)
    window.titlebarAppearsTransparent = false
    effectView.isHidden = !isEnabled
    window.isOpaque = !isEnabled
    // NSWindow 的底色同时影响系统标题栏，不能整体清空。
    // 只有内容渲染层透明，内容区的 behindWindow 材质负责透底和模糊。
    window.backgroundColor = Self.solidColor
    setRendererBackground(isEnabled ? .clear : Self.solidColor)
  }

  deinit {
    if let observer = observer {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
  }
}

private final class PointerTransparentWindowEffect: NSVisualEffectView {
  override var acceptsFirstResponder: Bool { false }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
