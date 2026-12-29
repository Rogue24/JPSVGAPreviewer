import Cocoa
import FlutterMacOS
import XCTest
@testable import SVGA_Previewer

class RunnerTests: XCTestCase {

  @MainActor
  func testPrivacyPolicyUsesThePublishedHTTPSURL() throws {
    let delegate = try XCTUnwrap(NSApp.delegate as? AppDelegate)
    var requestedURLs: [URL] = []

    let opened = delegate.openPrivacyPolicyURL { url in
      requestedURLs.append(url)
      return true
    }

    XCTAssertTrue(opened)
    XCTAssertEqual(requestedURLs.map(\.absoluteString), [
      "https://rogue24.github.io/privacy-policy/svga_previewer_privacy.html"
    ])
  }

  @MainActor
  func testPrivacyPolicyReportsFailureWhenTheSystemCannotOpenTheURL() throws {
    let delegate = try XCTUnwrap(NSApp.delegate as? AppDelegate)

    XCTAssertFalse(delegate.openPrivacyPolicyURL { _ in false })
  }

  @MainActor
  func testPrivacyPolicyMenuIsEnabledAndConnectedToTheAppDelegate() throws {
    let delegate = try XCTUnwrap(NSApp.delegate as? AppDelegate)
    let menu = try XCTUnwrap(NSApp.helpMenu)
    let item = try XCTUnwrap(menu.item(withTitle: "隐私政策…"))

    XCTAssertEqual(item.action, #selector(AppDelegate.openPrivacyPolicy(_:)))
    XCTAssertTrue(item.target === delegate)
    menu.update()
    XCTAssertTrue(item.isEnabled)
  }

  @MainActor
  func testNativeGlassAvailabilityIsGatedByTheOperatingSystem() {
    let capabilities = NativeGlassPlugin.capabilities()
    if #available(macOS 26.0, *) {
      XCTAssertEqual(capabilities["supported"], true)
    } else {
      XCTAssertEqual(capabilities["supported"], false)
    }
    XCTAssertEqual(capabilities["reduceTransparency"], NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
    XCTAssertEqual(capabilities["increaseContrast"], NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast)
  }

  @MainActor
  func testNativeGlassFactoryCreatesSystemMaterialWithoutInterceptingInput() throws {
    guard #available(macOS 26.0, *) else {
      throw XCTSkip("当前系统应走 Flutter 降级界面")
    }
    let factory = NativeGlassViewFactory()
    let view = factory.create(withViewIdentifier: 7, arguments: [
      "cornerRadius": 14.0, "dark": true, "interactive": true,
    ])
    let glass = try XCTUnwrap(view as? NSGlassEffectView)
    glass.frame = NSRect(x: 0, y: 0, width: 180, height: 48)
    XCTAssertEqual(glass.cornerRadius, 14)
    XCTAssertEqual(glass.style, .regular)
    XCTAssertEqual(glass.appearance?.name, .darkAqua)
    XCTAssertNotNil(glass.contentView)
    XCTAssertNil(glass.hitTest(NSPoint(x: 30, y: 24)))
    XCTAssertFalse(glass.acceptsFirstResponder)
    XCTAssertFalse(glass.canBecomeKeyView)
    XCTAssertFalse(glass.isAccessibilityElement())
    if #available(macOS 27.0, *) { XCTAssertTrue(glass.effectIsInteractive) }
  }

  @MainActor
  private func nativeControl(kind: String, value: Bool = false) throws -> NSControl {
    guard #available(macOS 26.0, *) else { throw XCTSkip("旧系统保留 Flutter 控件") }
    let host = try XCTUnwrap(NSApp.windows.compactMap {
      $0.contentViewController as? FlutterViewController
    }.first)
    let factory = NativeControlViewFactory(messenger: host.engine.binaryMessenger)
    return try XCTUnwrap(factory.create(withViewIdentifier: kind == "play" ? 901 : 902, arguments: [
      "kind": kind, "label": kind == "play" ? "播放" : "显示边框",
      "value": value, "enabled": true, "dark": true, "tint": UInt32(0xFF0A74DA),
    ]) as? NSControl)
  }

  @MainActor
  func testNativePlayButtonUsesTheSystemGlassStyleAndAccessibilityLabel() throws {
    guard #available(macOS 26.0, *) else { throw XCTSkip("旧系统保留 Flutter 控件") }
    let button = try XCTUnwrap(try nativeControl(kind: "play") as? NativeGlassPlayButton)
    XCTAssertEqual(button.bezelStyle, .glass)
    XCTAssertEqual(button.tintProminence, .primary)
    XCTAssertEqual(button.borderShape, .circle)
    XCTAssertEqual(button.accessibilityLabel(), "播放")
    XCTAssertEqual(button.appearance?.name, .darkAqua)
    XCTAssertTrue(button.isEnabled)
    let image = try XCTUnwrap(button.image)
    XCTAssertFalse(image.isTemplate)
    let bitmap = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(image.tiffRepresentation)))
    var lightPixels = 0
    for y in 0..<bitmap.pixelsHigh {
      for x in 0..<bitmap.pixelsWide {
        if let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), color.alphaComponent > 0.9 {
          XCTAssertGreaterThan(color.redComponent, 0.95)
          XCTAssertGreaterThan(color.greenComponent, 0.95)
          XCTAssertGreaterThan(color.blueComponent, 0.95)
          lightPixels += 1
        }
      }
    }
    XCTAssertGreaterThan(lightPixels, 0)
    XCTAssertEqual(button.keyEquivalent, "")
    XCTAssertNil(button.hitTest(NSPoint(x: 8, y: 8)))
    var values: [Bool] = []
    button.binding?.onChanged = { values.append($0) }
    button.binding?.performActivation()
    XCTAssertEqual(values, [true])
    button.binding?.apply(["value": true, "enabled": false, "label": "暂停"])
    XCTAssertEqual(button.accessibilityLabel(), "暂停")
    XCTAssertFalse(button.isEnabled)
    button.binding?.performActivation()
    XCTAssertEqual(values, [true])
  }

  @MainActor
  func testNativeSwitchSynchronizesStateWithoutDuplicatingActions() throws {
    guard #available(macOS 26.0, *) else { throw XCTSkip("旧系统保留 Flutter 控件") }
    let toggle = try XCTUnwrap(try nativeControl(kind: "toggle", value: true) as? NativeGlassSwitch)
    XCTAssertEqual(toggle.state, .on)
    XCTAssertEqual(toggle.controlSize, .small)
    // 与 Dart 的原生开关视口对应，防止恢复为自绘开关宽度后裁切系统控件。
    XCTAssertLessThanOrEqual(toggle.fittingSize.width, 54)
    XCTAssertLessThanOrEqual(toggle.fittingSize.height, 24)
    XCTAssertEqual(toggle.accessibilityLabel(), "显示边框")
    var values: [Bool] = []
    toggle.binding?.onChanged = { values.append($0) }
    toggle.binding?.performActivation()
    XCTAssertEqual(toggle.state, .off)
    XCTAssertEqual(values, [false])
    toggle.binding?.apply(["value": true, "enabled": true, "label": "允许绘制溢出"])
    XCTAssertEqual(toggle.state, .on)
    XCTAssertEqual(toggle.accessibilityLabel(), "允许绘制溢出")
    XCTAssertEqual(values, [false])
    toggle.binding?.apply(["value": false, "enabled": false])
    toggle.sendAction(toggle.action, to: toggle.target)
    XCTAssertEqual(values, [false])
  }

  @MainActor
  func testWindowFrostedMaterialSitsBelowTheUnchangedFlutterHost() throws {
    let host = try XCTUnwrap(NSApp.windows.compactMap {
      $0.contentViewController as? FlutterViewController
    }.first)
    let material = try XCTUnwrap(host.view.subviews.first as? NSVisualEffectView)
    XCTAssertEqual(material.identifier?.rawValue, "svga.window-frosted-background")
    XCTAssertEqual(material.material, .hudWindow)
    XCTAssertEqual(material.blendingMode, .behindWindow)
    XCTAssertEqual(material.appearance?.name, .darkAqua)
    XCTAssertEqual(material.state, .active)
    XCTAssertEqual(host.view.window?.appearance?.name, .darkAqua)
    XCTAssertEqual(host.view.window?.titlebarAppearsTransparent, false)
    XCTAssertEqual(host.view.window?.backgroundColor.alphaComponent, 1)
    XCTAssertEqual(material.frame, host.view.bounds)
    XCTAssertGreaterThan(host.view.subviews.count, 1)
    XCTAssertNil(material.hitTest(NSPoint(x: 20, y: 20)))
    XCTAssertFalse(material.acceptsFirstResponder)
    XCTAssertEqual(NativeGlassPlugin.capabilities()["windowFrostedSupported"], true)
  }

  @MainActor
  func testWindowFrostedBackgroundResizesAndFallsBackWithoutChangingSystemSettings() {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 240),
                          styleMask: [.titled], backing: .buffered, defer: true)
    let root = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 240))
    let renderer = NSView(frame: root.bounds)
    renderer.autoresizingMask = [.width, .height]
    root.addSubview(renderer)
    window.contentView = root
    var rendererBackground = NSColor.black
    let background = FrostedWindowBackground(window: window, contentView: root) {
      rendererBackground = $0
    }
    background.apply(reduceTransparency: false, increaseContrast: false)
    XCTAssertTrue(background.isEnabled)
    XCTAssertFalse(window.isOpaque)
    XCTAssertEqual(window.appearance?.name, .darkAqua)
    XCTAssertFalse(window.titlebarAppearsTransparent)
    XCTAssertEqual(window.backgroundColor, FrostedWindowBackground.solidColor)
    XCTAssertEqual(window.backgroundColor.alphaComponent, 1)
    XCTAssertEqual(rendererBackground, .clear)
    XCTAssertTrue(root.subviews.first === background.effectView)
    XCTAssertTrue(root.subviews.last === renderer)
    root.setFrameSize(NSSize(width: 480, height: 300))
    XCTAssertEqual(background.effectView.frame, root.bounds)
    for flags in [(true, false), (false, true)] {
      background.apply(reduceTransparency: flags.0, increaseContrast: flags.1)
      XCTAssertFalse(background.isEnabled)
      XCTAssertTrue(background.effectView.isHidden)
      XCTAssertTrue(window.isOpaque)
      XCTAssertEqual(window.backgroundColor, FrostedWindowBackground.solidColor)
      XCTAssertEqual(rendererBackground, FrostedWindowBackground.solidColor)
    }
    background.apply(reduceTransparency: false, increaseContrast: false)
    XCTAssertTrue(background.isEnabled)
    XCTAssertFalse(background.effectView.isHidden)
    XCTAssertTrue(root.subviews.last === renderer)
  }

}
