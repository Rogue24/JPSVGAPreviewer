import Cocoa
import FlutterMacOS
import XCTest
@testable import SVGA_Previewer

class RunnerTests: XCTestCase {

  @MainActor
  func testPrivacyPolicyUsesTheExistingHTTPSURL() throws {
    let delegate = try XCTUnwrap(NSApp.delegate as? AppDelegate)
    var requestedURLs: [URL] = []

    let opened = delegate.openPrivacyPolicyURL { url in
      requestedURLs.append(url)
      return true
    }

    XCTAssertTrue(opened)
    XCTAssertEqual(requestedURLs.map(\.absoluteString), [
      "https://github.com/Rogue24/privacy-policy/blob/main/svga_previewer_privacy.html"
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

}
