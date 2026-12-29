import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers

class MainFlutterWindow: NSWindow {
  private var nativeGlassPlugin: NativeGlassPlugin?
  private var frostedWindowBackground: FrostedWindowBackground?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    nativeGlassPlugin = NativeGlassPlugin(registrar: flutterViewController.registrar(forPlugin: "SVGNativeGlass"))
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    frostedWindowBackground = FrostedWindowBackground(
      window: self, contentView: flutterViewController.view
    ) { [weak flutterViewController] color in
      flutterViewController?.backgroundColor = color
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    let exportChannel = FlutterMethodChannel(
      name: "svga_viewer/export",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    exportChannel.setMethodCallHandler { [weak self] call, result in
      if call.method == "revealFile" {
        guard let arguments = call.arguments as? [String: Any],
              let path = arguments["path"] as? String,
              path.hasPrefix("/") else {
          result(FlutterError(code: "invalid_path", message: "保存位置无效", details: nil))
          return
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory),
              !isDirectory.boolValue else {
          result(FlutterError(code: "file_missing", message: "图片已移动或删除，无法定位", details: nil))
          return
        }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        result(nil)
        return
      }
      guard call.method == "savePNG" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let window = self,
            let arguments = call.arguments as? [String: Any],
            let bytes = arguments["bytes"] as? FlutterStandardTypedData,
            let name = arguments["suggestedName"] as? String,
            !bytes.data.isEmpty else {
        result(FlutterError(code: "invalid_export", message: "导出图片数据无效", details: nil))
        return
      }
      guard window.attachedSheet == nil else {
        result(FlutterError(code: "save_busy", message: "请先关闭当前对话框", details: nil))
        return
      }
      let panel = NSSavePanel()
      panel.title = "保存图片"
      panel.prompt = "保存"
      if #available(macOS 11.0, *) {
        panel.allowedContentTypes = [.png]
      } else {
        panel.allowedFileTypes = ["png"]
      }
      panel.allowsOtherFileTypes = false
      panel.canCreateDirectories = true
      panel.nameFieldStringValue = (name as NSString).lastPathComponent
      panel.beginSheetModal(for: window) { response in
        guard response == .OK, let url = panel.url else {
          result(nil) // 用户取消，不写文件，也不改变播放器状态。
          return
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
          try bytes.data.write(to: url, options: .atomic)
          result(url.path)
        } catch {
          result(FlutterError(code: "save_failed", message: error.localizedDescription, details: nil))
        }
      }
    }

    super.awakeFromNib()
  }
}
