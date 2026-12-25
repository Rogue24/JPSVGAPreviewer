# macOS Dark Liquid Glass UI 改造与验收

日期：2026-12-25。结论：**UI 已实现，已做真实 macOS 样例截图与主要交互复验；整体为部分验收，不等于全部功能已端到端验收。**

## 1. 依据和范围

原始资料：

- 用户任务文档：`/Users/aa/.codex/attachments/90736d4f-a485-4b2f-b3b3-312d256fbe02/已粘贴的文本.txt`。
- 用户图 1：`/var/folders/0g/p4b8tpcd1pjcdbmjgxwxnd2w0000gn/T/codex-clipboard-9b5fd51d-60c4-4469-ab39-5a94bccc98d5.png`。
- 用户图 2：`/var/folders/0g/p4b8tpcd1pjcdbmjgxwxnd2w0000gn/T/codex-clipboard-60685558-6c4d-4c3b-bf0c-7b8f718bf7a7.png`。
- 用户提供的真实素材：`/Users/aa/Desktop/svga+gif_files/myring.svga`，266511 字节，原文件未改动。
- 本次改造前现场截图：[before.png](../../Resources/ui-review-2026-12-25/before.png)。

参考图只用于材质、层次和氛围，不复制其时间轴、导航或其他业务功能。保留“左侧素材与控制 + 右侧动画与图片”的信息架构。

## 2. 项目结构与不可改动边界

```text
main.dart
  ├─ 原有窗口配置、方法通道和启动参数
  └─ MyApp → MyHomePage（文件选择、拖放、⌘O）
      └─ HomeScreen（拥有唯一的 SVGAAnimationController）
          ├─ LeftSideScreen
          │   ├─ FramesList
          │   ├─ SVGAControlBar
          │   ├─ ToggleBorderBar / BackgroundColorBar
          │   └─ DisplayModeBar
          └─ RightSideScreen
              ├─ SVGAInfoBar
              ├─ AnimationPreview → SVGAPreview → SVGAImage
              └─ FramePreview
```

- 保留 Provider、SVGAViewModel、DisplayMode 及原回调含义。
- **未修改** `lib/view_models/svga_view_model.dart`、`lib/widgets/right_side/svga_preview.dart`、`lib/single_instance.dart`。
- **未修改** `macos/`、`pubspec.yaml`、`pubspec.lock`；未升级 SDK 或引入依赖。
- 保留标准标题栏、不透明窗口、初始 760×600 和最小 380×300 的配置。截图物理像素不等于 Flutter 客户区逻辑尺寸。
- “内存”仍是图片宽×高×4 字节的估算总和，不是进程实时内存；信息栏添加解释 Tooltip，没有改计算方式。

## 3. 设计系统

### 视觉与布局

- 石墨深色、低饱和紫色强调、轻边界；取消大面积橙色辅助数字和重复分割线。
- 文件名突出；播放参数与存储信息分组，窄窗口允许换行和滚动，不删除字段。
- 素材缩略图统一表面，选中状态同时包含紫色边界和勾选标记；名称可通过 Tooltip 查看。
- 图片元数据独立占位，不再盖在图片上。
- 动画和图片表面不使用模糊、整体透明度或色彩滤镜。
- 小于 620 逻辑像素宽时，素材与控制通过常驻入口打开；正常宽度保持左侧面板。矮窗口控制区可以滚动。
- 窗口断点切换不更换控制器；通过测试确认暂停进度和 videoItem 不重载。仅图片模式仍停止播放，切回预览沿用原有重新挂载行为。

### Tokens

集中定义于 `lib/theme/app_theme.dart`：

| 类型 | 内容 |
|---|---|
| 语义颜色 | window、panel、canvas、glass、separator、text、secondary、accent、selection、hover、pressed、scrim 等 |
| 字体 | title 15、body/label 12、caption/number 11；数字使用 tabularFigures |
| 间距 | 2、4、8、12、16、24、32 |
| 圆角 | 控件 8、面板 14、预览边框 6 |
| 材质与层次 | 小区域 blur sigma 12、边缘高光、完全不透明降级色、有限浮层阴影 |
| 组件指标 | 控件高度、图标尺寸、缩略图高度、开关尺寸、侧栏宽度、断点 |

### 通用组件

- `GlassSurface`：控制区及标题行打开按钮的受限内部玻璃，按钮本身继续复用 `DesktopButton`。
- `PanelSurface`：稳定内容表面，不替代播放器的绘制溢出控制。
- `DesktopButton`、`DesktopToggle`、`SectionLabel`：共享 Hover、Pressed、Focused、Disabled 样式及键盘基础。
- `EmptyPreview`、`Metadata`：统一空状态、元数据排版。
- 图标复用现有 CupertinoIcons，不宣称为原生 SF Symbols 接入。

`BackdropFilter` 是 Flutter 内容内部的视觉近似，不是桌面穿透、AppKit vibrancy 或系统级 Liquid Glass。高对比度和显式 `reduceTransparency` 参数均有不透明降级测试；**没有新增 macOS 辅助设置桥接或用户设置入口，也不宣称系统“减少透明度”已自动同步。**

## 4. 控件替换

| 原实现 | 新实现 | 保留的语义 |
|---|---|---|
| 大块悬浮文件夹按钮 | 文件标题行右侧的玻璃背景桌面按钮、⌘O | 相同文件选择和 processSVGAFile 入口 |
| 零散边框缩略图和黑底标签 | 统一素材卡片、勾选、名称提示 | 素材编号、大小、选中与预览 |
| 播放按钮、独立样式滑块 | 统一图标按钮与 SliderTheme | 播放暂停、拖动即暂停、末帧保留 |
| 缩放的手机式开关 | 紧凑桌面开关，标准按钮输入与 toggled 语义 | 绘制溢出、显示边框 |
| 手势颜色圆点 | 可聚焦的色块按钮 | 原有五个实际色值不变 |
| 三个含义不直观的圆形图标 | 全部 / 动画 / 图片分段控件 | showAll / showTop / showBottom、本地缓存 |
| 图片上的覆盖信息块 | 独立元数据栏 | 名称、编号、尺寸、文件大小、估算内存 |

## 5. 验证结果

### 自动化和构建

- 环境：Flutter 3.24.4 / Dart 3.5.4。
- 改造前：`flutter analyze --no-pub` 有 40 条 info；测试 17 通过、1 失败（遗留计数器模板）。
- 当前回归套件：`flutter test --no-pub --reporter expanded` **57 项全部通过**。此前各轮为 38、42、47、48、51、52、54 项，历史结果见后续修订记录。
- 改造后：`flutter analyze --no-pub` **37 条既有 info，0 error、0 warning**。命令仍因 info 返回非零，不能写成静态分析零问题通过；残留诊断均位于本次未修改的单实例、视图模型与播放器文件。
- `git diff --check` 通过。
- `flutter run -d macos --no-pub` 已构建并启动正式入口；没有把这一步当作完整功能验证。
- 独立视觉入口已构建、启动并在真实 macOS App 中使用用户原始素材完成以下交互。

自动化覆盖：

- 原有帧率、时间四舍五入、循环归零、进度拖动、拖动暂停、完整时长、单帧和未加载状态。
- 100% 进度仍保留末帧的像素回归。
- 380×300、619×400、620×400、760×600、1280×800、800×320，分别以 1.0 / 1.5 字体比例检查布局。
- 最小窗口面板打开、Escape 关闭；开关键盘操作与 toggled 语义；不透明材质降级。
- 素材选择、五种背景、显示边框、排版与本地缓存。
- 空格键播放暂停；缩放到紧凑窗口后保留控制器、videoItem、暂停进度和素材选择。
- 打开按钮与 ⌘O 转发到同一个业务入口；macOS 平台测试下 Tab 聚焦按钮后，空格、回车和 ⌘O 均能调用打开动作且不改变播放进度；取消选择不加载；拖放过滤扩展名、空拖放与遮罩撤销。**这些文件入口测试使用 mock，不证明原生授权和对话框通过。**

### 真实 App 交互

| 项目 | 结果与边界 |
|---|---|
| 解析样例 | 80 帧、20 FPS、4.00s、240×240、16 张图片，来自真实解析结果 |
| 播放 / 暂停 | 实际按钮和空格键操作后观察到播放图标、帧数、时间变化 |
| 进度定位 | 观察到帧数与时间同步更新；100% 显示 80/80、4.00s，画面未清空 |
| 图片选择 | 图 2 更新为 002-01-1、140×41、10.0KB、0.02MB |
| 背景和边框 | 实际检查白色/透明背景、边框隐藏和恢复；其余颜色由 Widget 测试验证 |
| 绘制溢出 | 实际操作开关；回调与原播放器裁剪路径保留。未对所有带溢出的 SVGA 做像素验证 |
| 排版 | 实际查看全部、仅动画、仅图片；文件参数和图片信息仍可查看 |
| 窗口 | 查看正常窗口与原生 Zoom 放大窗口；最小尺寸和放大字体由 Widget 测试覆盖，未完成对应实机截图 |
| 滚动 | 实际滚动素材列表，恢复到顶部 |

现场迭代修复：根 Stack 必须铺满父约束；分割线不应继承过亮的 Material 3 默认颜色；预览空格键快捷键需位于实际焦点节点祖先。这三项都补做了对应检查和复验。

## 6. 截图证据

以下均为真实 macOS App 截图，不是设计稿或 Widget 渲染图。最终截图使用独立视觉测试入口导入原始素材，业务 UI 和解析、播放组件仍来自正式代码。

- [改造前](../../Resources/ui-review-2026-12-25/before.png)
- [最终正常窗口](../../Resources/ui-review-2026-12-25/after.png)
- [最终宽窗口双预览](../../Resources/ui-review-2026-12-25/after-wide.png)
- [最终仅图片模式](../../Resources/ui-review-2026-12-25/picture-only.png)
- [上一轮：标题区入口和第二行选中勾](../../Resources/ui-review-2026-12-25/after-header-actions.png)

- [上一轮：青色色块选中与标题按钮玻璃底](../../Resources/ui-review-2026-12-25/after-swatch-cyan-overlay.png)
- [上一轮：白色色块选中描边覆盖填充](../../Resources/ui-review-2026-12-25/after-swatch-white-overlay.png)

- [最新：背景下拉选择器收起状态](../../Resources/ui-review-2026-12-25/background-selector-collapsed.png)
- [最新：背景下拉菜单展开状态](../../Resources/ui-review-2026-12-25/background-selector-expanded.png)

部分截图左上角出现的窗口共享指示来自系统/取证工具，不是应用新增的标题栏控件。未修改原生窗口文件。动画截帧阶段不同，不能直接把逐像素差异当作渲染回归。

## 7. 当前限制与未验证项

1. **外部文件的端到端打开尚未验收。** 正式入口通过启动参数直接读取桌面样例时，实测出现 `PathAccessException / Operation not permitted`；原生文件选择器和 Finder 关联打开也未取得成功加载结果。只确认当前调试环境存在访问限制，不能直接断言是本次 UI 引入或已经修复。没有改权限、关闭沙盒或升级文件选择包。
2. 为继续做真实 UI 验收，`test/manual/macos_visual_preview.dart` 将用户指定的原始字节写入 App 可访问的临时目录，再调用正式 `main`，走原有解析、资源提取、播放和页面流程。它不是上述授权问题的修复，正式入口不会引用它。
3. 首轮热重载因工具无法写入 App 容器临时目录而失败，之后通过重新构建复验，没有修改目录权限。
4. 调试期间曾观察到 Flutter HardwareKeyboard 重复 KeyDown 断言（Backspace / Space），未更改 SDK 或全局键盘处理。最终空格键操作已实测；不能据此宣称所有键盘/输入法情形均已通过。
5. 未运行 profile 性能采样、VoiceOver 实机测试、系统减少透明度联动、高对比度实机测试；未新增浅色主题，也未验证所有 SVGA 文件。
6. 构建出现过多个目标架构/Metal 工具链搜索路径警告，但构建和真实启动成功；未修改工程配置处理环境警告。

后续若要处理外部文件授权，需要另行确认原生改动范围，再检查 Debug/Release entitlement、文件选择插件实现与系统文件关联授权，而不是将 UI 测试成功当作问题已解决。

## 8. 复现视觉测试入口

```bash
# 在本地生成编译期测试资料，不把原始素材提交进仓库。
python3 - <<'PY'
import base64, json
from pathlib import Path
source = Path('/Users/aa/Desktop/svga+gif_files/myring.svga')
Path('/tmp/svga-visual-fixture.json').write_text(json.dumps({
    'SVGA_VISUAL_FIXTURE': base64.b64encode(source.read_bytes()).decode('ascii'),
    'SVGA_VISUAL_NAME': source.name,
}))
PY
flutter run -d macos --no-pub \
  -t test/manual/macos_visual_preview.dart \
  --dart-define-from-file=/tmp/svga-visual-fixture.json
```

正式启动仍使用 `flutter run -d macos --no-pub`。视觉入口不改变源素材、不配置原生窗口之外的新行为、不伪造图片参数。

## 9. 变更文件

UI 修改：

- `lib/main.dart`
- `lib/widgets/home_screen.dart`
- `lib/widgets/left_side/background_color_bar.dart`
- `lib/widgets/left_side/display_mode_bar.dart`
- `lib/widgets/left_side/frames_list.dart`
- `lib/widgets/left_side/left_side_screen.dart`
- `lib/widgets/left_side/svga_control_bar.dart`
- `lib/widgets/left_side/toggle_border_bar.dart`
- `lib/widgets/right_side/animation_preview.dart`
- `lib/widgets/right_side/frame_preview.dart`
- `lib/widgets/right_side/right_side_screen.dart`
- `lib/widgets/right_side/svga_info_bar.dart`

新增共享实现：

- `lib/theme/app_theme.dart`
- `lib/widgets/common/app_surface.dart`
- `lib/widgets/common/desktop_controls.dart`

测试：

- 修改 `test/widget_test.dart`、`test/widgets/svga_control_bar_test.dart`
- 新增 `test/support/preview_fixture.dart`、`test/widgets/desktop_ui_test.dart`、`test/widgets/file_entry_test.dart`
- 新增手动入口 `test/manual/macos_visual_preview.dart`
- `test/widgets/svga_preview_test.dart` 未改动，原像素回归继续通过。

文档和证据：本报告、`.codex/Wiki/index.md`、`.codex/MEMORY/MEMORY.md`（当前状态索引）、`.codex/Resources/ui-review-2026-12-25/` 下的初版及后续修订截图。

没有创建分支、提交、推送或发布。


## 10. 本轮标注修订（2026-12-25）

根据用户在截图上的三处标注，只调整左侧面板：

1. 素材列表底部增加 24 逻辑像素高的透明到面板色渐变，淡出滚动内容的下边缘；去掉控制面板上方额外 padding。渐变层不接收鼠标事件，正常窗口和矮窗口都使用同一实现，不改变素材和预览画布本身。
2. 增加共享 `ControlDivider`：播放进度 / 绘制溢出 / 显示边框 / 背景颜色 / 排版这五组之间共四条线；未加载或仅图片模式只有两条对应可见选项的分隔线，不保留多余线条。
3. 排版切换按钮删除下方的“全部 / 动画 / 图片”文字，只保留居中图标；悬停显示对应名称，并保留图标语义名称、选中状态和原回调。上方“排版模式”分组名保留。

本轮涉及源码：

- `lib/theme/app_theme.dart`：列表底部渐变高度指标。
- `lib/widgets/common/desktop_controls.dart`：统一分隔线。
- `lib/widgets/left_side/left_side_screen.dart`：底部渐变、去除空隙及组间分隔。
- `lib/widgets/left_side/svga_control_bar.dart`：进度和绘制溢出之间的分隔。
- `lib/widgets/left_side/display_mode_bar.dart`：纯图标和悬停名称。
- `test/widgets/desktop_ui_test.dart`：排版入口断言改用 Tooltip 定位。
- 新增 `test/widgets/left_panel_polish_test.dart`：四项回归，覆盖高/矮窗口渐变边界、控制区无空隙、分隔线数量、纯图标语义、鼠标悬停文字和切换回调。

验证：42 项测试全部通过；静态分析仍为 37 条既有 info，0 error、0 warning；`git diff --check` 通过。使用已有真实素材测试入口重新构建并查看 macOS 运行截图，三处布局已复查。原生文件授权待办未改变。

[本轮真实运行截图](../../Resources/ui-review-2026-12-25/after-panel-polish.png)。截图保留当前窗口中的素材选择、背景色和播放位置，不将这些用户操作状态误记为本轮默认值变更。此前截图继续保留，不覆盖原始对比证据。


## 11. 滚动边界与控件几何修订

日期：2026-12-25。根据用户第二轮三点标注进行局部修订，未调整解析、渲染、原生工程或依赖。

### 变更

1. **动态上下遮罩**：依据资源列表的 `extentBefore` / `extentAfter` 分别显示顶部和底部渐变。到顶隐藏顶部、到底隐藏底部、内容不足一屏时全部隐藏。监听滚动位置和滚动尺寸通知，覆盖首次布局、窗口缩放及资源数量变化。遮罩限制在网格水平内边距内，不盖住侧栏外框或滚动条，不拦截输入。
2. **完整进度轨道**：通过局部 `SliderTrackShape.getPreferredRect` 对齐内容区左右边缘，保留原有 Slider 和 controller 回调，不使用负边距或整体缩放。原有 0% / 100% 定位与时间显示回归继续通过。
3. **同尺寸、无内缝色块**：五个按钮统一为 28×28 逻辑像素、零 padding；将颜色填充放在按钮本身，选中边框与填充共用同一外轮廓。五种背景色和选择回调不变。

### 代码与测试

修改：
- `lib/widgets/left_side/left_side_screen.dart`
- `lib/widgets/left_side/svga_control_bar.dart`
- `lib/widgets/left_side/background_color_bar.dart`
- `test/widgets/left_panel_polish_test.dart`

遮罩只更新装饰层；布局期间产生的滚动校正通知合并到帧后处理，避免窗口缩放时触发“Build scheduled during frame”。没有为此更换状态管理或滚动控制器。

本轮新增五项回归（总测试数 42 → 47），覆盖：
- 到顶、中间、到底及继续选择素材。
- 内容不足一屏、窗口缩小后溢出、重新展开后恢复无溢出。
- 资源数量减少、清空后移除过期遮罩。
- 进度轨道与其他控件边缘对齐，拖动仍可到达零和完整时长。
- 五个色块实测尺寸相同，边框/填充无内层空隙，切换不改变尺寸。

验证：47 项测试全部通过；静态分析仍为 37 条既有 info，0 error、0 warning；`git diff --check` 通过。重新构建真实 macOS App，用原始 myring.svga 检查了到顶、滚动中、到底、轨道定位和白色色块选中效果。内容不足一屏、资源变化和窗口尺寸变化由 Widget 测试覆盖，本轮未额外录制这些实机状态。原生文件授权及其他未验证事项仍见第 7 节。

### 本轮真实截图

- [到顶：顶部无渐变](../../Resources/ui-review-2026-12-25/after-scroll-top.png)
- [中间：上下均有渐变](../../Resources/ui-review-2026-12-25/after-scroll-middle.png)
- [到底：底部无渐变](../../Resources/ui-review-2026-12-25/after-scroll-bottom.png)
- [白色选中：边框包住填充](../../Resources/ui-review-2026-12-25/after-swatch-selected.png)

所有截图均为实际运行截图；原有对比图未覆盖。检查结束后恢复透明预览背景和列表顶部。


## 12. 短遮罩与素材卡片内边距修订

日期：2026-12-25。根据用户第三轮标注局部调整：

1. **遮罩缩短**：`resourceFadeHeight` 由 24 调整为 16 逻辑像素，降低上下渐变的覆盖范围；到顶/到底/不足一屏的显隐规则不变。
2. **卡片留白**：素材卡片的编号、文件大小和选中图标增加明确内边距，左右和底部统一 8；图片区域使用水平 8、垂直 4 的间距。卡片总高度仍为 112，未通过增高卡片继续挤压可视区域，也没有缩小字体。
3. **单项提示**：两个悬停标题和语义名称改为“只显示动画”“只显示图片”，“显示全部”不变；不修改排版枚举、回调或播放含义。

源码修改：`lib/theme/app_theme.dart`、`lib/widgets/left_side/frames_list.dart`、`lib/widgets/left_side/display_mode_bar.dart`。测试修改：`test/widgets/left_panel_polish_test.dart`、`test/widgets/desktop_ui_test.dart`。

新增一项回归，实测编号左边距、选中图标右边距和文件大小底边距均为 8，并检查切换选择后留白不丢失；补充短遮罩高度限制，更新并模拟悬停验证两个新标题。全套 **48 项测试通过**；静态分析仍为 **37 条既有 info，0 error、0 warning**；`git diff --check` 通过。

重新构建并在真实 macOS App 中查看短遮罩、卡片内边距和两项悬停提示，已拍到“只显示动画”“只显示图片”的实际浮层。取证使用既有真实素材测试入口，保留当前窗口的尺寸、资源选择及播放状态，不把这些状态变化当成本轮默认行为修改。

当前调试日志仍出现既有 HardwareKeyboard 重复 Space KeyDown 断言。本轮只处理上述 UI，不改 SDK 或全局键盘处理，不宣称该问题已修复。其他授权、性能和无障碍未验收项见第 7 节。

截图：
- [卡片留白与短遮罩](../../Resources/ui-review-2026-12-25/after-card-insets.png)
- [只显示动画](../../Resources/ui-review-2026-12-25/tooltip-only-animation.png)
- [只显示图片](../../Resources/ui-review-2026-12-25/tooltip-only-image.png)


## 13. 文件入口、总帧数与选中勾的位置修订

日期：2026-12-25。依据本轮三处标注调整位置，未修改状态管理、解析、播放器核心、原生工程、依赖或 SDK。

### 已完成

1. **卡片选中勾**：从编号行移至文件大小行右侧，与该行文字垂直居中；保持右侧及底部 8 的内边距。图片详情暂缺时仍在编号行提供选中反馈，避免选择状态不可见。
2. **打开文件**：由右下角悬浮入口移至文件名行右侧，与文件名垂直居中；移除原入口并更新空状态提示。沿用原 `_openFile`，经 `HomeScreen → RightSideScreen → SVGAInfoBar` 传递回调；窄窗口仍显示有语义名称和 Tooltip 的图标按钮。
3. **总帧数**：下移至文件参数区右侧，与整个参数块垂直居中；使用共同的 Row 布局，不用固定偏移量补位置，参数换行后仍保持对齐。
4. **键盘作用域**：按钮内部增加局部标准激活快捷键，使按钮聚焦时的空格执行打开动作，不被外围预览播放快捷键截获；⌘O 保持原窗口入口。

### 修改文件

- `lib/main.dart`
- `lib/widgets/home_screen.dart`
- `lib/widgets/left_side/frames_list.dart`
- `lib/widgets/right_side/right_side_screen.dart`
- `lib/widgets/right_side/svga_info_bar.dart`
- `test/widgets/left_panel_polish_test.dart`
- `test/widgets/desktop_ui_test.dart`
- `test/widgets/file_entry_test.dart`

同时更新本报告及 MEMORY/Wiki 索引，新增截图，未覆盖任何历史原图。

### 验证与边界

- 全套 **51 项测试通过**，新增 3 项回归；扩展原卡片内边距测试，测量选中勾与文件大小行的中心对齐。覆盖 380、619、620、760、1280 宽度及 1.0/1.5 字体比例下的按钮、标题、参数和帧数对齐。
- macOS `TargetPlatformVariant` 下验证 Tab、空格、回车和 ⌘O；mock 文件入口被调用，暂停进度 0.5 不变。这不等于实机键盘、原生对话框或文件授权已验收。
- 静态分析为 **37 条既有 info，0 error、0 warning**；命令因 info 返回非零。`git diff --check` 通过。
- 重新构建并运行既有真实素材验收入口，`myring.svga` 仍走正式解析和播放链路。查看了标题右侧入口、参数区帧数和切换图片后的第二行选中勾；保存正常深色双预览截图（1536×1216 物理像素，非客户区逻辑尺寸）。现场用户也在操作，最终保留其图 16 与列表底部状态，没有强行恢复先前选择。
- **实机点击打开入口后，本轮未观察到原生文件选择器出现，原因未确认，不记为通过。** 文件入口的端到端验收仍是第 7 节既有待办；未修改权限、关闭沙盒或升级插件。
- 本轮未运行实机 ⌘O/空格/回车激活、最小窗口与放大字体现场截图、VoiceOver 或性能采样；对应键盘和布局检查仅由 Widget 测试覆盖。此前 HardwareKeyboard 告警没有作为本轮修复项，也不宣称已消除。

截图：[标题入口、参数区总帧数和第二行选中勾](../../Resources/ui-review-2026-12-25/after-header-actions.png)。


## 14. 满尺寸色块、前景描边及打开按钮玻璃背景

日期：2026-12-25。按用户最新截图中的两项标注修订：统一后三个色块的绘制尺寸、选中边框直接叠在颜色上，最后一个颜色不再与描边同为紫色；给右上角打开文件加玻璃背景。

### 变更

- **色块与描边分开绘制**：五个按钮均固定 28×28、相同圆角及零 padding；白、灰、青均满尺寸填充，移除默认静态细边。选中描边使用 `DecoratedBox(position: foreground)` 覆盖在原轮廓内部，不通过额外 padding 或外层扩张产生另一套尺寸。标准 `TextButton` 保留点击、Hover、Focus、语义和原模型回调。
- **替换末项颜色**：将紫色背景选项改为青色 `#64C7C3`，集中定义为 `AppColors.previewCyan`，同时更新 Tooltip 和语义名称；紫色继续只承担选中/焦点强调。浅色填充上的勾使用深色，黑色填充上使用白色，避免青色背景上白勾辨识不足。
- **标题按钮玻璃底**：复用既有 `GlassSurface` 加上 4 的内部留白，保留文件名与按钮垂直居中，以及玻璃外轮廓与参数区帧数的右侧对齐。回调、⌘O 和按钮局部空格激活作用域未变；这仍是 Flutter 内部玻璃近似，不是系统级 Liquid Glass。

### 本轮文件

- `lib/theme/app_theme.dart`
- `lib/widgets/left_side/background_color_bar.dart`
- `lib/widgets/right_side/svga_info_bar.dart`
- `test/widgets/left_panel_polish_test.dart`
- `test/widgets/desktop_ui_test.dart`

同步本报告、MEMORY/Wiki 索引，新增两张真实截图，不覆盖旧证据。未修改解析、播放器核心、状态管理、原生工程、依赖或 SDK；未暂存、提交或推送。

### 验证

- 全套 **52 项测试通过**。新增白/灰/青色块的实际渲染像素回归，逐一选择并采样左右边缘与内侧填充：验证选中边缘为紫色描边、描边内侧仍是原填充、未选中色块一直填满原尺寸。
- 扩展五个色块的几何/语义样式检查，确认前景层和按钮外框完全一致、切换选择不改变尺寸，浅色背景勾为深色。标题布局测试同时检查玻璃层、内边距和右边缘对齐。
- 修正桌面布局测试 helper：调整字体时使用现有 `MediaQuery.copyWith`，不再意外清空窗口尺寸；因此能真正覆盖正常宽度的“图标+文字”按钮及窄窗口纯图标按钮。380、619、620、760、1280 宽度和 1.0/1.5 字体比例均回归通过。
- 静态分析仍为 **37 条既有 info，0 error、0 warning**，因 info 返回非零；`git diff --check` 通过。
- 用既有真实素材入口重新构建并运行 `myring.svga`，查看最终玻璃底、白色及青色选中态、外轮廓和深色选中勾。截图为正常深色双预览窗口、1536×1216 物理像素；现场原先选中青色，检查白色后已恢复青色。
- 本轮未运行原生文件打开端到端回归、实机最小窗口/放大字体、高对比度、VoiceOver 或性能采样；既有外部文件打开待办及其他限制仍见第 7 节。

截图：
- [青色选中与标题玻璃底](../../Resources/ui-review-2026-12-25/after-swatch-cyan-overlay.png)
- [白色选中，描边覆盖填充](../../Resources/ui-review-2026-12-25/after-swatch-white-overlay.png)


## 15. 背景颜色改为折叠式下拉选择器

日期：2026-12-25。用户明确不再采用上一轮五个并排色块，改用更收敛的“当前背景 + 下拉菜单”。第 14 节保留为历史方案，不再描述当前选择器。

### 当前设计与交互

- 背景设置收为一行：左侧“背景颜色”，右侧单个深色圆角按钮，显示小色样、当前名称和展开箭头。不再同时展示五个大面积色块，减少控制区对素材的视觉干扰，并释放列表空间。
- 菜单继续提供透明、黑色、白色、灰色、青色；每项带小色样，当前项带勾选。选择后更新当前名称/色样并关闭菜单，仍只调用原 `setPreviewBackgroundColor`。
- 使用 Flutter 标准 `MenuAnchor`、`MenuItemButton`、`TextButton`，复用现有主题与 `desktopButtonStyle`；不是 AppKit 原生菜单，没有新增插件。
- 稳定持有并释放按钮 FocusNode，支持键盘打开、方向选择、回车确认、Escape 取消；菜单关闭后回到入口焦点。点击外部只关闭菜单，不顺带激活其他设置。
- 选择器提供按钮角色、“背景颜色”名称及当前值；色样与箭头作为装饰，不重复朗读。没有进行完整 VoiceOver 实机验收。
- 取舍：切换背景比旧的常驻色块多一次展开动作，换取更安静的主界面；选项数量、色值和业务回调不变。

### 本轮文件

- `lib/widgets/left_side/background_color_bar.dart`
- `lib/theme/app_theme.dart`：移除旧色块专用尺寸，其他主题值不变。
- `test/widgets/left_panel_polish_test.dart`
- `test/widgets/desktop_ui_test.dart`

同步本报告与 MEMORY/Wiki 索引；新增两张真实截图，不覆盖旧图。未修改解析、播放器核心、模型、原生工程、依赖或 SDK，未暂存/提交/推送。

### 验证

- 全套 **54 项测试通过**。将旧色块几何及像素用例替换为新菜单行为回归，覆盖折叠时仅一个入口、展开五项、逐一切换背景、名称/勾选更新、按钮语义及点击动作、键盘选择、Escape 取消、焦点回归、点击外部不误改其他设置。
- 380×300 与 760×600、1.0/1.5 字体比例下，验证菜单选项完整位于可视窗口内并可实际选择；原有布局、素材选择、播放/进度、背景及排版测试继续通过。
- 静态分析仍为 **37 条既有 info，0 error、0 warning**，因 info 返回非零；`git diff --check` 通过。
- 最终版本重新构建并使用既有真实素材入口运行 `myring.svga`。实机查看收起、展开、当前项高亮和小色样；通过菜单切换透明背景，观察两处预览同步更新，并恢复检查前的青色选择。
- 实机可访问树可识别“背景颜色”按钮与“透明/青色”当前值。截图为正常深色双预览窗口、1536×1216 物理像素，不等于客户区逻辑尺寸。
- 本轮未运行原生文件打开端到端回归、真实最小窗口/放大字体截图、实机菜单键盘导航、完整 VoiceOver、高对比度或性能采样；键盘及小窗口菜单可达性本轮仅由 Widget 测试验证。既有文件访问授权待办见第 7 节。

截图：
- [收起状态：透明背景](../../Resources/ui-review-2026-12-25/background-selector-collapsed.png)
- [展开状态：当前为青色](../../Resources/ui-review-2026-12-25/background-selector-expanded.png)


## 16. 背景选择器保持固定灰色边框

日期：2026-12-25。依据用户空状态截图标注，仅取消背景选择器聚焦时的紫色加粗描边，不改变下拉式 UI。

- 将该入口的 `side` 固定为原有灰色细边；普通、悬停、聚焦、按下和菜单关闭后回焦均不切换为紫色或改变宽度。
- 深色背景、圆角、现有轻量交互反馈、菜单内选中勾、FocusNode、键盘操作和背景切换回调不变。没有更改共用按钮样式，不影响其他控件的焦点描边。
- 源码修改：`lib/widgets/left_side/background_color_bar.dart`；回归修改：`test/widgets/left_panel_polish_test.dart`。同步本报告与索引，未改动 Git 暂存区。
- 全套 **54 项测试通过**。扩展原有 macOS 键盘菜单用例，检查各状态解析出的描边，以及聚焦、选择关闭和 Escape 回焦时 Material 使用的描边；原键盘操作继续通过。
- 静态分析仍为 **37 条既有 info，0 error、0 warning**，命令因 info 返回非零；`git diff --check` 通过。
- 本轮**未重新构建、未运行实机截图复验**。现场为用户从 IDE 启动的正式 `lib/main.dart` 调试实例，未停止或重启该实例；当前窗口是否已自动重载尚未确认。若仍显示旧样式，需在原 IDE 中热重载后确认。第 15 节截图保留为历史证据，不作为本轮修复后截图。
- 原生文件打开端到端、VoiceOver 和性能检查本轮未运行，既有待办不变。


## 17. 选色后空格冲突修复与滚动输入回归

日期：2026-12-25。用户报告选色后素材列表无法滚动、空格不再播放/暂停。本轮区分已复现的问题与尚未复现的情况，不把二者直接归为同一原因。

### 已确认的原因与修复

- **空格冲突已实机复现**：选色成功后，菜单的 `onClose` 将焦点送回颜色按钮；此时空格触发标准按钮激活，重新打开颜色菜单，而不是播放。修复前新增的正常/紧凑窗口回归均因菜单意外重开失败。
- 新增 UI 层 `onBackgroundSelected` 回调，由 `BackgroundColorBar → LeftSideScreen → HomeScreen` 转交。沿用 MenuItemButton 的标准关闭流程，在其关闭菜单、内部恢复焦点后，将选色成功事件交回页面播放快捷键上下文；取消菜单仍保留原来的按钮焦点。
- 将既有播放 FocusNode 放在页面公共层，避免紧凑面板打开时被右侧 ExcludeFocus 一并禁用。页面本身聚焦时空格控制播放；所有控件子树仍使用标准 ActivateIntent，保留开关、打开文件及菜单按钮的空格行为。保留原来的 Tab 首个打开文件入口和紧凑面板 Escape 关闭行为。
- 不改控制器所有权、解析、播放器核心、模型、列表布局、滚动物理参数、原生工程、依赖或 SDK；选色不自动关闭紧凑素材面板。

### 滚动问题的确认边界

- 修复前在用户当前真实窗口进行选色后滚动，素材列表可以向上移动；即使空格误开菜单时，工具发送的素材区域滚动也能生效。因此**本轮没有稳定复现用户报告的“列表无法滚动”，不能断言其具体原因已修复**。
- 新增逐一切换五种背景后，在卡片区域发送鼠标滚轮和触控板 PanZoom 输入的回归，均通过。没有为了通过测试而更改 ScrollPhysics、滚动控制器或禁用菜单。
- 仍待确认用户遇到故障时使用的是鼠标滚轮、触控板还是拖动滚动条；若仍发生，需要按其输入方式继续复现。

### 文件与验证

源码修改：
- `lib/widgets/home_screen.dart`
- `lib/widgets/left_side/left_side_screen.dart`
- `lib/widgets/left_side/background_color_bar.dart`

测试修改：
- `test/widgets/desktop_ui_test.dart`：新增两个窗口尺寸的选色后空格回归及滚轮/触控板回归；同时确认控制器、videoItem、暂停进度、其他按钮空格激活和紧凑面板 Escape 不回归。
- `test/support/preview_fixture.dart`：检查发现旧 1×1 PNG 的 IDAT 校验值无效，修正测试资料的校验字节，避免滚动复用图片时出现无效测试输入导致的 Codec 错误；未改用户素材或生产解码路径。

全套 **57 项测试通过**；静态分析为 **37 条既有 info，0 error、0 warning**，命令因 info 返回非零；`git diff --check` 通过。

### 真实运行复验

- 通过当前 VS Code 的 Save and Hot Reload 应用改动，看到“Reloaded 5 of 1283 libraries”；未停止/重启用户的调试进程，未重新选择文件。
- 使用用户当时已打开的 `chat_seat_speaking_svid_9.svga`，270 帧、90 FPS、14 张图片；不是从这些信息推断文件打开授权已全部通过。
- 实测灰色切至白色后，空格暂停、再次空格继续，菜单不重开；在卡片上滚动后可见素材编号和位置变化。恢复灰色后再次验证空格暂停，最终恢复 104/270 帧、1.15s 及原列表底部位置。
- 实机触控板手势、滚动条拖动、紧凑窗口、Release 全量构建、VoiceOver 本轮未运行；对应触控板与紧凑窗口仅由 Widget 测试覆盖。VS Code 控制台在操作前已保留 animation library 的 setState-during-build 历史记录，本轮未将其宣称为已修复。

截图：
- [修复前：选色后空格误开菜单](../../Resources/ui-review-2026-12-25/color-space-regression-before.png)
- [修复后：空格暂停，菜单保持关闭](../../Resources/ui-review-2026-12-25/color-space-paused-after.png)
- [修复后：选色后素材区滚动](../../Resources/ui-review-2026-12-25/color-scroll-after.png)
