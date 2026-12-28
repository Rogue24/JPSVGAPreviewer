# 预览右键菜单与原尺寸 PNG 导出

## 结论与验收边界

2026-12-28 已实现预览右键保存、图片统一命名及保存成功后的“打开位置”按钮。最新完整测试 103 项通过，正式 macOS Debug 构建成功并已启动。图片名前缀和成功提示按钮已实际观察；Finder 定位由用户接手验证，并明确反馈“可以，没问题”。自动化未完成 Finder 最后一步，不将用户确认写成自动化验收结果。首次交付及命名修订阶段的历史验证边界见后文。

本次首次修改原生保存接口和 Debug/Release entitlement，但没有修改依赖、关闭沙盒或替换原有文件打开入口。Release 构建与运行、其他桌面平台、所有 SVGA 素材及极大尺寸导出未运行验收。

## 已确认行为

- 动画画面右键：若播放中则暂停在当前进度，立即刷新侧栏播放按钮，显示“是否保存该帧到本地”。取消菜单、取消系统保存或保存完成均不自动续播。
- 图片画面右键：显示“是否保存到本地”；不因另一区域的动画自然播放而自动关闭。
- 菜单不抢走快捷键、不设置模态点击屏障。点击播放、切换素材、进度或设置、使用键盘、滚动、调整窗口或离开 App 时关闭。外部点击仍继续执行原控件动作，不要求再点击一次。
- 动画按 SVGA 画布像素尺寸导出透明 PNG，不含界面底色、边框和菜单，画布外溢出内容被裁掉。非整数画布尺寸四舍五入到整数像素。
- 图片直接保存项目已提取的 PNG 字节，保留像素尺寸与透明通道，不对屏幕预览做截图或缩放。
- 系统保存窗口允许选择位置和文件名；取消返回空结果、不写文件，成功/失败使用深色提示反馈。

## 实现入口

- [右键菜单公共组件](../../../lib/widgets/common/preview_context_menu.dart)：`OverlayEntry`、`TapRegion`，共享已有按钮、颜色、字号和间距；管理状态、键盘、滚动、窗口及生命周期关闭逻辑。
- [动画预览](../../../lib/widgets/right_side/animation_preview.dart)：暂停、加载就绪校验、当前帧文件名及菜单接入。
- [播放器组件](../../../lib/widgets/right_side/svga_preview.dart)：增加画布 key 和加载完成回调，丢弃已经切换文件/卸载后的异步解析结果。
- [图片预览](../../../lib/widgets/right_side/frame_preview.dart)：直接读取所选图片字节。
- [导出服务](../../../lib/services/preview_export_service.dart)：通过公开 `CustomPainter.paint` 接口，复用当前 SVGAImage 的绘制器，在原尺寸透明画布同步记录当前帧，再编码 PNG；不访问依赖私有类，不重新实现 SVGA 渲染。
- [原生保存接口](../../../macos/Runner/MainFlutterWindow.swift)：`svga_viewer/export.savePNG`，使用 `NSSavePanel`，在用户选择的 URL 上原子写入，取消及错误回传 Dart。
- [Debug/Profile 权限](../../../macos/Runner/DebugProfile.entitlements)、[Release 权限](../../../macos/Runner/Release.entitlements)：仅增加 `com.apple.security.files.user-selected.read-write`；沙盒保持开启。

## 自动化验证

```bash
flutter test --no-pub --reporter expanded
flutter build macos --debug --no-pub
flutter analyze --no-pub
plutil -lint macos/Runner/DebugProfile.entitlements macos/Runner/Release.entitlements
```

- 最新完整测试：103 项通过，包含已有布局、排版动效、文件入口及播放器回归。
- [菜单测试](../../../test/widgets/preview_context_menu_test.dart)：14 项，覆盖外部点击穿透、空格继续执行原快捷键、Escape、状态更新、滚动、取消/成功/失败、重复打开、卸载清理、窗口边缘避让，以及“打开位置”的完整路径传递、打开失败反馈、窄窗口可点击性。
- [导出测试](../../../test/widgets/preview_export_test.dart)：9 项，覆盖暂停保持、侧栏图标刷新、播放/进度关闭、真实播放器导出 24×10、透明像素、白色预览背景排除、绘制溢出裁剪、当前帧同步记录、末帧命名、图片的 SVGA 名前缀、原图片字节、图片菜单不被动画自然播放关闭、切图关闭。部分测试覆盖多个断言。
- 新增服务、菜单、预览接入及测试的定向分析：`No issues found`。全量分析：0 error、0 warning，保留 36 项原有 info（主要为 print、命名、const 建议）；因此不能写成“全量 analyze 完全无提示”。
- 正式 Debug 构建成功；签名中已确认沙盒与用户所选文件读写权限。entitlement 格式校验通过。

## 真实 macOS 运行

运行正式 `lib/main.dart` Debug App，通过 macOS 文件打开事件加载 `/Users/aa/Desktop/svga+gif_files/myring.svga`；没有使用手动 fixture 入口代替正式入口。

已实际操作并查看原生窗口截图：

1. 动画播放中右键后画面和帧号停止，显示保存菜单。
2. 原生保存窗口中的默认文件名含动画名和当前帧号；实际完成文件写入，且仍保持暂停。
3. 取消保存后仍停在同一帧（首轮为 16/80、0.80s）。
4. 菜单打开时点击播放或按空格，菜单关闭且进度继续变化；点击另一个素材，一次点击完成菜单关闭与素材切换。
5. 最终版本右键暂停时，侧栏按钮立即显示播放图标；深色成功提示已实际复验。
6. 已实际保存原始 360×358 素材，并在最终版本保存非正方形 140×41 素材。

最终版本的实际导出文件，已由 `sips` 核对像素尺寸、PNG 格式和 Alpha 通道：

- [动画第 12 帧，240×240](../../Resources/preview-export-2026-12-28/animation-frame-240x240.png)
- [图片资源 002-01-1，140×41](../../Resources/preview-export-2026-12-28/image-original-140x41.png)

原始实际导出文件还保留在 `/private/tmp/svga-preview-frame-20261228-02.png` 与 `/private/tmp/svga-preview-image-20261228-02.png`。截图由本轮 CUA 工具实时展示，未把设计稿或 Widget 渲染图当作原生截图。

## 剩余风险

- 原有“打开文件”按钮仍使用旧版 file_picker 的 AppleScript 实现，本轮点击未取得文件对话框成功结果；没有据此宣称原有文件打开授权问题全部解决。macOS 文件打开事件已经成功加载样例，新增 NSSavePanel 保存也已实际写入，但不等于其他打开路径都已验收。
- 复用播放器 RenderCustomPaint 结构；今后升级 svgaplayer_flutter 时必须重跑导出回归，尤其是原尺寸、透明度、末帧和图片资源释放情形。
- 原生错误提示由 mock 测试覆盖，未人为修改文件夹权限或制造磁盘写满；未覆盖保存到每一种外部磁盘、覆盖已有文件和所有大尺寸素材。

## 图片默认命名修订（2026-12-28）

- 用户明确要求图片保存名与动画帧结构一致：`<SVGA 文件名（不含扩展名）>_image_<图片名（不含扩展名）>.png`。
- 示例：`myring.svga` 中的 `002-01-1` 保存为 `myring_image_002-01-1.png`。动画帧仍使用原来的 `_frame_` 命名，不改变导出尺寸、透明通道或暂停行为。
- 改动限于 `FramePreview` 的默认文件名、对应导出回归测试和本项目资料；在读取图片字节前固定名称，避免异步读取过程中切换 SVGA 导致名称和内容不匹配。
- 重新运行完整测试：100 项通过；本轮两个 Dart 文件定向分析 `No issues found`，`git diff --check` 通过。
- 命名修订当轮未重新构建或运行；后续新增“打开位置”按钮时，已构建并启动最新 Debug App，实际确认保存窗口默认名为 `myring_image_002-01-1.png`。早期 PNG 样例仍保留原来的证据归属。

## 保存成功后的“打开位置”（2026-12-28）

- 动画帧和图片共用的成功提示新增“打开位置”按钮：通过 `PreviewExportService.revealFile` 传递保存文件的完整路径，原生使用 `NSWorkspace.activateFileViewerSelecting` 打开 Finder 并选中文件。不直接打开图片，不调用 shell，不新增依赖或权限。
- 原生验证路径与文件是否存在；定位失败时显示“打开位置失败”，不误报为保存失败。取消或保存失败时不出现此按钮。
- 本轮修改：`preview_context_menu.dart`、`preview_export_service.dart`、`MainFlutterWindow.swift`、`preview_context_menu_test.dart`；没有再次修改权限配置、播放器或导出尺寸。
- 完整测试 103 项通过，定向分析 `No issues found`，macOS Debug 构建成功；构建仍有环境中的目标架构和 Metal 工具链搜索路径警告。
- 正式 App 实际保存 `myring_image_002-01-1.png` 到独立临时验收目录，查看了原生保存窗口及含“打开位置”按钮的成功提示。自动操作未完成最后的 Finder 跳转；用户主动接手后明确确认“可以，没问题”，因此此次定位功能标记为**用户手动验收通过**。
- 已遵照用户要求停止自动界面操作；此后的验收记录仅修改项目文档，没有再次操作 App 或 Finder。Release、其他桌面平台及所有异常路径仍未完成真实运行验收。
