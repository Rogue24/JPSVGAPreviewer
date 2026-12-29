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

}
