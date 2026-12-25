import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers

/// AppKit presentation only: no document decoding or playback state lives here.
final class NativeUiPlugin: NSObject, FlutterPlatformViewFactory {
  static let viewType = "svga_previewer/document_toolbar"
  private let channel: FlutterMethodChannel
  private let messenger: FlutterBinaryMessenger
  private weak var hostView: NSView?
  private var activeOpenPanel: NSOpenPanel?
  private var scopedSelection: URL?
  private var accessibilityObserver: NSObjectProtocol?
  private let toolbars = NSHashTable<NativeDocumentToolbar>.weakObjects()

  init(registrar: FlutterPluginRegistrar) {
    hostView = registrar.view
    messenger = registrar.messenger
    channel = FlutterMethodChannel(name: "svga_previewer/native_ui", binaryMessenger: registrar.messenger)
    super.init()
    registrar.register(self, withId: Self.viewType)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      switch call.method {
      case "getEnvironment":
        var environment = Self.accessibilityPreferences()
        environment["toolbarAvailable"] = true
        result(environment)
      case "chooseSvgaFile":
        self.chooseSvgaFile(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    accessibilityObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
      object: nil, queue: .main
    ) { [weak self] _ in
      guard let self = self else { return }
      for toolbar in self.toolbars.allObjects { toolbar.refreshMaterial() }
      self.channel.invokeMethod("accessibilityChanged", arguments: Self.accessibilityPreferences())
    }
  }

  deinit {
    scopedSelection?.stopAccessingSecurityScopedResource()
    if let observer = accessibilityObserver {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
    channel.setMethodCallHandler(nil)
  }

  /// Use a Powerbox-backed panel inside this sandboxed app. The pinned
  /// file_picker version launches osascript on macOS and can silently return
  /// cancellation when that separate process fails.
  private func chooseSvgaFile(result: @escaping FlutterResult) {
    guard activeOpenPanel == nil else {
      result(FlutterError(code: "picker_busy", message: "文件选择窗口已打开", details: nil))
      return
    }
    guard let window = hostView?.window ?? NSApp.mainWindow else {
      result(FlutterError(code: "no_window", message: "无法找到文件选择窗口的宿主", details: nil))
      return
    }
    guard window.attachedSheet == nil else {
      result(FlutterError(code: "picker_busy", message: "请先关闭当前弹窗", details: nil))
      return
    }
    guard let type = UTType(filenameExtension: "svga", conformingTo: .data) else {
      result(FlutterError(code: "invalid_file_type", message: "无法创建 SVGA 文件类型", details: nil))
      return
    }
    let panel = NSOpenPanel()
    panel.title = "打开 SVGA"
    panel.prompt = "打开"
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.allowedContentTypes = [type]
    panel.allowsOtherFileTypes = false
    activeOpenPanel = panel
    panel.beginSheetModal(for: window) { [weak self] response in
      guard let self = self else { result(nil); return }
      let selected = self.activeOpenPanel?.url
      self.activeOpenPanel = nil
      guard response == .OK, let url = selected else {
        result(nil)
        return
      }
      guard url.pathExtension.lowercased() == "svga" else {
        result(FlutterError(code: "invalid_file_type", message: "请选择 SVGA 文件", details: nil))
        return
      }
      // Keep the latest user selection readable for both the metadata parser
      // and the asynchronously loaded player. Release on replacement/teardown.
      let gainedScope = url.startAccessingSecurityScopedResource()
      self.scopedSelection?.stopAccessingSecurityScopedResource()
      self.scopedSelection = gainedScope ? url : nil
      result(url.path)
    }
  }

  static func accessibilityPreferences() -> [String: Any] {
    let workspace = NSWorkspace.shared
    return [
      "reduceTransparency": workspace.accessibilityDisplayShouldReduceTransparency,
      "highContrast": workspace.accessibilityDisplayShouldIncreaseContrast,
      "reduceMotion": workspace.accessibilityDisplayShouldReduceMotion,
    ]
  }

  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    let arguments = args as? [String: Any] ?? [:]
    if arguments["probe"] as? Bool == true { return NSView(frame: .zero) }
    let toolbar = NativeDocumentToolbar(id: viewId, messenger: messenger, data: arguments)
    toolbars.add(toolbar)
    return toolbar
  }
}

private final class NativeDocumentToolbar: NSView {
  private let channel: FlutterMethodChannel
  private let content = NSView()
  private let titleLabel = NSTextField(labelWithString: "SVGA 预览器")
  private let detailsLabel = NSTextField(wrappingLabelWithString: "")
  private let storageLabel = NSTextField(wrappingLabelWithString: "")
  private let framesLabel = NSTextField(labelWithString: "")
  private let openButton = NSButton()
  private let appearanceButton = NSButton()
  private var materialView: NSView?
  private var materialKind = ""
  private var data: [String: Any] = [:]

  init(id: Int64, messenger: FlutterBinaryMessenger, data: [String: Any]) {
    channel = FlutterMethodChannel(
      name: "svga_previewer/native_ui/toolbar/\(id)", binaryMessenger: messenger)
    super.init(frame: .zero)
    appearance = NSAppearance(named: .darkAqua)
    wantsLayer = true
    layer?.backgroundColor = NSColor(calibratedRed: 0.125, green: 0.125, blue: 0.153, alpha: 1).cgColor
    layer?.cornerRadius = 14
    registerForDraggedTypes([.fileURL])
    buildContent()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      if call.method == "update" {
        self.update(call.arguments as? [String: Any] ?? [:])
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    update(data)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  deinit { channel.setMethodCallHandler(nil) }

  private func buildContent() {
    titleLabel.lineBreakMode = .byTruncatingMiddle
    titleLabel.isSelectable = true
    titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    framesLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    detailsLabel.isSelectable = true
    storageLabel.isSelectable = true
    detailsLabel.maximumNumberOfLines = 0
    storageLabel.maximumNumberOfLines = 0

    let icon = NSImageView(image: NSImage(systemSymbolName: "film", accessibilityDescription: nil) ?? NSImage())
    icon.contentTintColor = .secondaryLabelColor
    icon.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([icon.widthAnchor.constraint(equalToConstant: 24), icon.heightAnchor.constraint(equalToConstant: 24)])
    openButton.title = "打开 SVGA"
    openButton.image = NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
    openButton.imagePosition = .imageLeading
    openButton.bezelStyle = .rounded
    openButton.target = self
    openButton.action = #selector(openDocument)
    openButton.keyEquivalent = "o"
    openButton.keyEquivalentModifierMask = .command
    openButton.toolTip = "打开 SVGA（⌘O）"
    openButton.setAccessibilityLabel("打开 SVGA")
    openButton.setContentCompressionResistancePriority(.required, for: .horizontal)
    appearanceButton.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "外观")
    appearanceButton.bezelStyle = .rounded
    appearanceButton.target = self
    appearanceButton.action = #selector(showAppearanceMenu)
    appearanceButton.toolTip = "外观设置"
    appearanceButton.setAccessibilityLabel("外观设置")

    let header = NSStackView(views: [icon, titleLabel, framesLabel, openButton, appearanceButton])
    header.orientation = .horizontal
    header.alignment = .centerY
    header.spacing = 12
    for label in [titleLabel, framesLabel, detailsLabel, storageLabel] {
      label.backgroundColor = .clear
      label.drawsBackground = false
    }
    let stack = NSStackView(views: [header, detailsLabel, storageLabel])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 8
    content.addSubview(stack)
    stack.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
      stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
      stack.centerYAnchor.constraint(equalTo: content.centerYAnchor),
      stack.topAnchor.constraint(greaterThanOrEqualTo: content.topAnchor, constant: 12),
      stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -12),
      header.widthAnchor.constraint(equalTo: stack.widthAnchor),
      detailsLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
      storageLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
    ])
  }

  private func update(_ newData: [String: Any]) {
    data = newData
    let scale = max(1, (data["textScale"] as? Double) ?? 1)
    titleLabel.stringValue = data["title"] as? String ?? "SVGA 预览器"
    titleLabel.toolTip = titleLabel.stringValue
    titleLabel.font = .systemFont(ofSize: 20 * scale, weight: .semibold)
    titleLabel.textColor = .labelColor
    framesLabel.stringValue = data["frames"] as? String ?? ""
    framesLabel.font = .monospacedDigitSystemFont(ofSize: 12 * scale, weight: .medium)
    framesLabel.textColor = .secondaryLabelColor
    detailsLabel.stringValue = data["details"] as? String ?? "拖入 SVGA 文件开始预览"
    storageLabel.stringValue = data["storage"] as? String ?? ""
    detailsLabel.font = .systemFont(ofSize: 12 * scale)
    storageLabel.font = .systemFont(ofSize: 12 * scale)
    detailsLabel.textColor = .secondaryLabelColor
    storageLabel.textColor = .secondaryLabelColor
    refreshMaterial()
  }

  func refreshMaterial() {
    let preferences = NativeUiPlugin.accessibilityPreferences()
    let solid = data["reduceTransparency"] as? Bool == true
      || preferences["reduceTransparency"] as? Bool == true
      || preferences["highContrast"] as? Bool == true
    let kind: String
    if solid { kind = "solid" }
    else if #available(macOS 26.0, *) { kind = "glass" }
    else { kind = "vibrancy" }
    guard kind != materialKind else { return }
    materialKind = kind
    content.removeFromSuperview()
    materialView?.removeFromSuperview()
    let surface: NSView
    if kind == "glass", #available(macOS 26.0, *) {
      let glass = NSGlassEffectView()
      glass.style = .regular
      glass.cornerRadius = 14
      glass.contentView = content
      surface = glass
    } else if kind == "vibrancy" {
      let effect = NSVisualEffectView()
      effect.material = .headerView
      effect.blendingMode = .withinWindow
      effect.state = .followsWindowActiveState
      effect.addSubview(content)
      pin(content, to: effect)
      surface = effect
    } else {
      let solidView = NSView()
      solidView.wantsLayer = true
      solidView.layer?.backgroundColor = NSColor(calibratedRed: 0.141, green: 0.141, blue: 0.176, alpha: 1).cgColor
      solidView.addSubview(content)
      pin(content, to: solidView)
      surface = solidView
    }
    addSubview(surface)
    pin(surface, to: self)
    materialView = surface
  }

  private func pin(_ child: NSView, to parent: NSView) {
    child.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
      child.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
      child.topAnchor.constraint(equalTo: parent.topAnchor),
      child.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
    ])
  }

  @objc private func openDocument() { channel.invokeMethod("open", arguments: nil) }

  @objc private func showAppearanceMenu() {
    let menu = NSMenu()
    let reduce = NSMenuItem(title: "减少透明效果", action: #selector(toggleTransparency), keyEquivalent: "")
    reduce.target = self
    reduce.state = data["appReduceTransparency"] as? Bool == true ? .on : .off
    menu.addItem(reduce)
    if NativeUiPlugin.accessibilityPreferences()["reduceTransparency"] as? Bool == true {
      let system = NSMenuItem(title: "系统已启用减少透明度", action: nil, keyEquivalent: "")
      system.isEnabled = false
      menu.addItem(system)
    }
    menu.addItem(.separator())
    let fallback = NSMenuItem(title: "使用 Flutter 工具栏", action: #selector(useFlutterToolbar), keyEquivalent: "")
    fallback.target = self
    menu.addItem(fallback)
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: appearanceButton.bounds.maxY + 4), in: appearanceButton)
  }

  @objc private func toggleTransparency() { channel.invokeMethod("toggleTransparency", arguments: nil) }
  @objc private func useFlutterToolbar() { channel.invokeMethod("useFlutterToolbar", arguments: nil) }

  private func droppedSVGA(_ sender: NSDraggingInfo) -> URL? {
    let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
    return urls?.first(where: { $0.pathExtension.lowercased() == "svga" })
  }

  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    droppedSVGA(sender) == nil ? [] : .copy
  }

  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    guard let url = droppedSVGA(sender) else { return false }
    channel.invokeMethod("open", arguments: url.path)
    return true
  }
}
