import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var nativeUiPlugin: NativeUiPlugin?
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    nativeUiPlugin = NativeUiPlugin(
      registrar: flutterViewController.registrar(forPlugin: "NativeUiPlugin"))

    super.awakeFromNib()
  }
}
