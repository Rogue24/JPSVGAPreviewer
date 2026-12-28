import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationDidFinishLaunching(_ aNotification: Notification) {
  }

  @IBAction func openPrivacyPolicy(_ sender: Any?) {
    guard openPrivacyPolicyURL() else {
      let alert = NSAlert()
      alert.alertStyle = .warning
      alert.messageText = "无法打开隐私政策"
      alert.informativeText = "未能启动浏览器，请检查默认浏览器设置后重试。"
      alert.addButton(withTitle: "好")
      alert.runModal()
      return
    }
  }

  // 与 App Store Connect 已配置的隐私政策地址保持一致。
  func openPrivacyPolicyURL(
    using openURL: (URL) -> Bool = { NSWorkspace.shared.open($0) }
  ) -> Bool {
    guard let url = URL(string: "https://github.com/Rogue24/privacy-policy/blob/main/svga_previewer_privacy.html") else {
      return false
    }
    return openURL(url)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }
  
  // 处理文件打开
  override func application(_ sender: NSApplication, open urls: [URL]) {
    guard let url = urls.first else { return }
      
    // 获取Flutter引擎
    guard let controller = mainFlutterWindow?.contentViewController as? FlutterViewController else { return }
    
    // 发送文件路径到Dart端
    let channel = FlutterMethodChannel(name: "svga_viewer", binaryMessenger: controller.engine.binaryMessenger)
    channel.invokeMethod("openFile", arguments: url.path)
  }
}
