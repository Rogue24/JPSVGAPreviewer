# macOS 工作台重做与部分验收记录

日期：2026-12-25

## 结论与边界

本轮针对“仍然像 Android / Material”的反馈重做了工作台结构和控件，不再保留上一轮的多层大圆角卡片、紫色圆形播放按钮和手机尺寸开关。代码与自动化回归已完成，真实视觉验收为**部分完成**，不能宣称整个改造方案全部验收通过。

这是 Flutter 自绘的深色桌面材质降级路径，**不是原生 Liquid Glass**。不重新启用已发生鼠标命中问题的嵌入式 AppKit 工具栏。系统文件选择仍使用已修复的 NSOpenPanel 入口。

### 参考资料

- 用户最新文档：`/Users/aa/.codex/attachments/607c0213-8806-41bf-a2be-37e1af36562b/已粘贴的文本.txt`。
- 用户视觉参考：`/Users/aa/Documents/d22e9c71-6232-4aa1-9aaa-43e89c5e4de5.png`。
- 三项技能：项目 `apple-design`、`macos-liquid-glass-designer`，以及本机 `macos-visual-reviewer`。
- 参考是整体方向；本轮截图中使用的素材和模式并非都与参考图一致，不作像素级评分。

## 本轮实际修改

### 结构

- 保留系统窗口、260 宽素材侧栏；侧栏与文档工作区连续分栏，不再把每个区域包成一张卡片。
- 文件工具栏与工作区整合；文件名与两行可换行元数据分层，打开操作改为中性桌面按钮。
- 素材缩略图改为图片井、独立编号/大小；选中同时有边框、勾选和语义标记。
- 控制区作为侧栏底部的独立滚动区域，使用细分隔与分组标签，不使用大卡片外壳。
- 动画和图片仍为 65:35；图片信息独立成栏，与图像之间用细分隔建立关系。

### 控件

- 新增统一 `DesktopControl` 输入基础：鼠标悬停、按下、键盘焦点、选中、禁用、语义和生命周期清理。
- 新增中性带细边缘高光的 `DesktopButton`，替代 FilledButton、圆形高饱和播放按钮。
- 新增 30×18 外观的 `DesktopSwitch`，保留 36×32 命中范围，替代 iOS 尺寸 CupertinoSwitch。
- 分段控件改为内嵌式中性桌面选中表面，移除 TextButton 拼接外观及水波纹。
- 进度条改为细轨、白色小滑块，无 Material 大光晕；继续使用现有 Slider 的进度、键盘和语义机制。
- 背景色改为小色样加选择框，保留五种实际颜色，不改颜色含义。
- 图标继续使用项目已有的统一 Cupertino 线性图标，不增加第三方图标依赖。打开/播放/暂停等含义保留，素材区使用统一网格符号。
- 外观菜单、Tooltip 和异常通知采用统一深色稳定表面。
- 修复长按空格/回车的重复事件落入 Flutter 默认 ActivateIntent 导致操作重复执行的问题。

### Design Tokens 与材质

- 保留已确认的窗口底色、深色内容色、紫色强调和主次文字色。
- 增加侧栏、控件填充/高光/悬停/边界、失活与禁用的语义颜色。
- 显式使用 macOS 系统字体，动态数值保持等宽数字；数值不再无意义地分别涂成蓝色与紫色。
- 共享 32 控件高度与 8/10/14 圆角角色；复用 4/8/12/16/24 间距体系。
- 材质使用稳定填充、细边、高光和受限渐变，不使用 BackdropFilter、不采样动画像素。
- 减少透明效果/增强对比度时移除材质渐变；减少动态效果只关闭装饰过渡，不干预 SVGA 时间线。
- 默认动作按钮渐变的两个端点均有普通文字 4.5:1 对比度测试，不仅检查一个底色。

## 文件清单（本轮）

### UI 基础

- `lib/ui/preview_theme.dart`
- `lib/ui/preview_components.dart`
- `lib/ui/desktop_controls.dart`（新增）
- `lib/ui/preview_motion.dart`（新增）

### 页面与素材/控制区域

- `lib/widgets/home_screen.dart`
- `lib/widgets/left_side/left_side_screen.dart`
- `lib/widgets/left_side/frames_list.dart`
- `lib/widgets/left_side/svga_control_bar.dart`
- `lib/widgets/left_side/background_color_bar.dart`
- `lib/widgets/left_side/display_mode_bar.dart`

### 文档与预览区域

- `lib/widgets/right_side/document_toolbar.dart`
- `lib/widgets/right_side/right_side_screen.dart`
- `lib/widgets/right_side/animation_preview.dart`
- `lib/widgets/right_side/frame_preview.dart`

### 测试

- `test/widgets/desktop_controls_test.dart`（新增）
- `test/widgets/appearance_menu_test.dart`（新增）
- `test/widgets/svga_control_bar_test.dart`
- `test/widgets/preview_settings_test.dart`
- `test/widgets/document_ui_status_test.dart`
- `test/widgets/preview_components_test.dart`

新增控件后仅更新受影响的 Widget 类型及视觉颜色断言，保留进度、末帧、时间、缓存和状态不重置等业务断言。

本轮未修改解析、提取、临时文件或统计逻辑，也未修改原生宿主、依赖版本或窗口规格。`svga_preview.dart`、`single_instance.dart`、`AppDelegate.swift`、`pubspec.yaml`、`pubspec.lock` 相对 HEAD 无差异。工作区还包含上一轮未提交的原生桥接和加载状态修改，不能将整个 git diff 都归为本轮新修改。

## 已执行的自动化验证

| 验证 | 结果 |
|---|---|
| `flutter test --no-pub` | 58 项通过 |
| `flutter analyze --no-pub` | 37 条原有 info，退出码 1；没有新增 error/warning，不能写成零问题通过 |
| `flutter build macos --debug --no-pub` | 构建成功；仍有工具链路径/双架构目的地提示 |
| `git diff --check` | 通过 |
| 900×620 / 1200×800 / 1440×900，字体 1.0 / 1.5 | Widget 布局测试通过，不代替真实截图 |

回归包含：文件打开与取消重试、全局 Cmd-O 的统一动作入口、加载和错误恢复、播放暂停、进度拖动后暂停、末帧保留与从头重播、连续时间计算、单帧、无图片、长名称、大量素材、五种背景原值、溢出和边框、图片模式停播、排版缓存、选择和外观切换不重载播放器。

新增测试包含：按钮 hover/pressed/focus 的独立反馈和尺寸稳定、Tab/Space/Enter、禁用跳过、重复按键抑制、开关语义与命中尺寸、实体表面降级、外观菜单位置和 Escape 关闭。

## 真实运行观察

本机 macOS 27.2，使用现有 VS Code 调试进程（没有另开实例）。更换旧控件树后热重载出现断言，因此进行过一次 Flutter 热重启；没有停止并重启 macOS 原生进程。随后继续热重载验证。

已观察：

- 坐标鼠标点击打开按钮能出现系统选择器；取消后再次鼠标点击能打开；选中真实 SVGA 后显示动画与素材。
- `blindBox_hidePrizes.svga` 的真实文件信息、4 项素材及动画显示。
- `myring.svga` 的 16 项素材、选中/方向键移动、独立图片信息和动画显示。
- 点击画布后 Space 可切换暂停，画面和当前值保持，按钮反馈改变。
- 已观察仅图片模式；没有将动画画面用滤镜或背景模糊处理。
- 外观菜单出现于工具按钮下方，不被原生平台视图盖住；Escape 可关闭。
- 全屏进入与恢复窗口；全屏截图保持布局，没有持久白边。
- 900×620、1200×800 的真实截图已查看。900×620 图仍保持控制、信息与两块预览可见；素材区独立滚动。

### 有效截图

目录：`.codex/Resources/visual-review/`

- `before-macos-redesign.png`：本轮开始时的真实基线（1200×800）。
- `desktop-final-1200x800.png`：重做后的全部模式与画布焦点（1200×800）。
- `desktop-900x620-all.png`：真实小窗口全部模式（900×620；2 倍像素为 1800×1240）。
- `desktop-fullscreen.png`：真实全屏（截图 3840×2100 像素）。
- `appearance-menu-final.png`：真实外观菜单。

目录中其他截图为中间检查/调整尝试，名称不等于已验证的窗口规格；以此处列出的尺寸证据为准。

## 尚未关闭的问题与未运行项

1. **当前会话的辅助功能树异常尚未排除。** 热重启后日志出现 `Failed to update ui::AXTree`，工具读到旧节点。不能凭 Widget 语义测试判定真实 VoiceOver 正常，也不能未经新进程复现就断言是 SDK 问题。
2. 当前会话的 Cmd-O 实测尝试没有得到稳定的弹窗结果；自动化动作入口测试通过，**真实快捷键完整验收仍未通过**，需要在干净进程继续复核，而非宣称所有键盘输入正常。
3. 精确 1440×900、真实 1.5 倍字体截图未取得；只有对应布局测试结果。
4. Finder 文件关联、拖放边界和完整 VoiceOver 回归本轮未运行。
5. Profile 性能对比本轮未运行。本机 SDK profile 快照工具文件检查仍为 x86_64；不安装 Rosetta、不升级 Flutter、不声称已有性能提升数据。
6. macOS 12–25 和原生 Glass 工具栏实机材质本轮未运行；不重新启用鼠标命中未通过的 AppKitView。
7. 最终外观仍待用户确认；“使用 macOS 风格”不等于用户已经认可设计。

下一步：经用户允许后，停止并重新启动一次当前预览器（重置播放位置，不改原始素材），先复核 AXTree 与 Cmd-O，再补其余真实状态和性能证据。
