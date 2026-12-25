---
name: macos-liquid-glass-designer
description: 为 Flutter macOS 桌面应用设计、改造和评审 Liquid Glass 风格界面；适用于侧栏、工具栏、卡片、对话框、明暗主题、窗口适配及桌面交互的视觉优化。以 Flutter Widget 实现为主，区分视觉近似与 macOS 原生系统材质；不用于纯 iOS、UIKit 或 SwiftUI 界面实现。
---

# macOS Liquid Glass Designer

设计有 macOS 桌面秩序的 Flutter 界面：内容清楚、控制层轻盈、鼠标和键盘操作完整。Liquid Glass 是建立层级的材质，不是把每个容器变成半透明卡片。

## 工作方式

1. **先读现状**：读取项目 `AGENTS.md`、已有 `.codex/MEMORY/MEMORY.md`，按需检查 Wiki、Resources 和相关历史决定；检查 `pubspec.yaml`、锁文件、实际 Flutter/Dart 版本、`lib/` 的主题及状态管理、`macos/Runner/` 的窗口配置、相关组件和测试。文件不存在时不要补造历史。
2. **分清任务**：设计咨询输出方案和取舍；评审输出有证据的问题及优先级；明确要求改造时才修改代码。已有界面先基于截图或运行证据分析；仅有源码时，说明尚未验证真实外观。不要因调用 Skill 自动升级 SDK、安装依赖、改架构、修改窗口宿主或启动服务。
3. **确定实现层级**：默认复用 Flutter Widget，在窗口内部近似玻璃。只有明确需要桌面背景穿透、系统 vibrancy（前景增艳）或原生 Liquid Glass 时，才提出最小 macOS 桥接方案，说明版本、合成和维护成本，并在修改宿主或依赖前确认。
4. **先定结构，再定材质**：列出 Sidebar、Toolbar、内容区、可选 Inspector 的职责及窗口收缩顺序，再定义语义颜色、尺寸、状态和材质 token。复用现有组件，不给整个应用套手机式导航或装饰性玻璃背景。
5. **按需落地和验证**：读取下表中与任务有关的参考，补齐交互、主题、布局和降级状态。只做本次任务需要的修改，遵守项目的可逆性及确认规则。

## 按需参考

| 当前任务 | 读取文件 | 覆盖内容 |
| --- | --- | --- |
| 整体视觉、材质、明暗主题、窗口适配 | [桌面设计系统](references/desktop-design-system.md) | macOS 布局、Liquid Glass 分层、设计 token、响应式规则 |
| Widget 实现、技术选型、原生材质边界 | [Flutter 实现](references/flutter-implementation.md) | 兼容性、模糊与裁剪、可复用表面示例、原生桥接边界 |
| Sidebar、Toolbar、Card、Dialog | [组件规范](references/components.md) | 组件职责、结构、状态、紧凑模式和错误用法 |
| Hover、Focus、Keyboard、性能、无障碍及验收 | [交互与验证](references/interaction-performance-accessibility.md) | 桌面输入、辅助设置、性能测量和验收矩阵 |

不要无条件加载所有参考。做局部改造时，读取对应组件及其实现、交互规则；做完整界面改造时，覆盖四份参考。

## 不可混淆的边界

- `BackdropFilter` 模糊的是 Flutter 已绘制的后方内容，不等于 macOS 桌面穿透、系统 vibrancy 或原生 Liquid Glass；单一纯色背板上可能看不出模糊，不能用更大的 sigma 掩盖问题。
- Apple 的 `glassEffect`、`GlassEffectContainer`、`NavigationSplitView`、UIKit 材质 API 不是 Dart API。可以借鉴视觉原则，不能照抄调用或把 Flutter 工程改写成 SwiftUI 工程。
- `NSVisualEffectView`、macOS 26+ 的 `NSGlassEffectView` 和 Flutter 自绘玻璃属于不同实现路径。宣称“原生”前必须核对 OS、SDK、宿主合成和实际运行表现。
- 玻璃优先用于导航与控制层；阅读内容、预览画布、数据卡片和密集列表优先使用稳定内容表面。减少透明度、高对比度和性能降级时，允许完全移除模糊与透色。
- 悬停、选中、按下、键盘焦点、禁用、窗口失活是不同状态。不要以 Hover 代替 Focus，也不要以透明度降低代替所有禁用反馈。
- 参考中的尺寸、阈值、颜色和模糊强度是可调整的起点，不是 Apple 官方数值，也不是自动通过无障碍验收的保证。

## 当前仓库的落点

以下是 2026-12-25 的静态检查快照，使用时重新核对，不把快照当永久要求：

- 应用名 `svga_previewer`；实际本机 SDK 为 Flutter **3.24.4 / Dart 3.5.4**。不要直接采用新版 `BackdropGroup`、`BackdropFilter.grouped` 或其他未在当前 SDK 核实的 API，也不要擅自升级 SDK。
- `lib/main.dart` 使用 `MaterialApp`、`ThemeData` 深色主题、Provider 和 `window_manager`；初始窗口 760×600，最小窗口配置 380×300，保留标准标题栏。`MaterialApp` 可以承载桌面设计，不需要为“像 Mac”整体迁移到 `CupertinoApp`。
- 提交 `1c08162` 明确把窗口背景从透明改为不透明深色 `0xFF141218`。默认保持这个决定；内部玻璃不需要推翻它。新要求如与此冲突，先说明影响并确认。
- `lib/widgets/home_screen.dart` 当前以固定 200 宽的左栏和右侧预览组成；子组件在 `left_side/`、`right_side/`。先判断帧列表属于资源面板而非导航，不要为了“Sidebar”命名强塞导航语义。
- `HomeScreen` 持有 `SVGAAnimationController`；调整布局时保持控制器、播放状态、进度、帧选择、文件拖放和打开文件链路，避免响应式切换导致重建播放器或重复监听。
- 复用 `test/` 下已有播放控制和预览测试。Skill 本身不代表已经改造应用；不要为了建立设计系统先创建空壳业务组件或修改状态管理。

## 交付与验收

设计交付至少说明：布局层级、玻璃应用位置、Flutter 实现路径、窗口降级方式，以及关键取舍。局部任务只说明相关部分，不机械生成长篇规格。

代码交付说明修改文件、实际执行的分析/测试/运行检查及结果，并分别列出：

- 已验证：例如静态分析、Widget 测试、指定尺寸/主题截图。
- 未验证：例如真实 macOS 桌面合成、VoiceOver、原生辅助设置同步、profile 性能。
- 剩余风险或需要确认的事项。

构建通过不能代替视觉验证，Widget 测试不能证明真实桌面背景穿透，单张截图不能证明交互和性能。不得把 Flutter 视觉近似标注为“已实现系统级 Liquid Glass”。
