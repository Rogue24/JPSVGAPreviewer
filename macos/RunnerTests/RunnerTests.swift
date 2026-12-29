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

}
