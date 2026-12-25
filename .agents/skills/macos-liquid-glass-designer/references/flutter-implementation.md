# Flutter Widget 实现与平台边界

## 1. 先核对版本和既有分层

- 读取实际 Flutter SDK 版本和依赖锁文件；`pubspec.yaml` 中 Dart 下限不等于 Flutter 当前版本。新增 API 查当前 SDK 源码或对应版本文档，不能用最新在线示例反推旧 SDK 支持。
- 保留现有 `MaterialApp`、Provider、路由和业务状态管理。桌面风格来自布局、控件样式与交互，不取决于把入口改成 `CupertinoApp`；Cupertino 控件也不自动成为 AppKit 控件。
- 复用项目主题 → 共享组件 → 页面组合的结构。自定义主题有必要时使用 `ThemeExtension`，不要为一次视觉任务引入新的依赖注入或状态管理框架。
- 持续播放状态和控制器放在稳定生命周期中；构造方法/`build` 不创建重复监听、计时器或 `FocusNode`。监听及控制器由拥有者正确释放。

## 2. 三条实现路径

| 路径 | 能做什么 | 边界与成本 |
| --- | --- | --- |
| Flutter 标准 Widget + 样式 | 稳定内容面、macOS 桌面布局与完整输入行为 | 不会自动获得原生 AppKit 外观和响应链 |
| Flutter `BackdropFilter` 自绘 | 模糊 Flutter 后方已绘制内容，叠加语义填充/边界 | 不是桌面壁纸模糊、系统 vibrancy、原生折射或玻璃融合 |
| macOS 原生桥接 | 按版本接入 `NSVisualEffectView` 或 macOS 26+ `NSGlassEffectView` | 需要核对 Xcode SDK、OS 运行时、Flutter/插件兼容性、视图合成、输入及维护边界 |

默认前两条。原生能力确有必要时，先说明视图放在 Flutter 前/后哪一层，哪些区域透明，以及由谁接收输入。`AppKitView`、宿主层级或现有插件只是候选接入方式，不保证背后的 Flutter/桌面内容自动被正确采样。

原生路径必须先小范围验证：系统材质出现、前景可读、窗口拖拽/缩放/全屏、输入命中、弹层遮挡和辅助设置。旧 OS 用 `NSVisualEffectView` 只能宣称原生 vibrancy/标准材质降级，不是同等 Liquid Glass。禁止为外观目标直接替换 Flutter 主界面为 SwiftUI。

## 3. Flutter 玻璃表面最小模式

以下代码演示**窗口内部的视觉近似**，使用创建本 Skill 时核对的 Flutter 3.24.4 API。它不是完整设计系统，不自带对比度保证，也不自动读取 macOS“减少透明度”。`reduceTransparency` 必须由已存在的应用设置或经过验证的平台桥接输入；`solidFill` 必须是不透明颜色。

```dart
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

@immutable
class GlassSurfaceStyle {
  const GlassSurfaceStyle({
    required this.fill,
    required this.solidFill,
    required this.borderColor,
    this.radius = 12,
    this.sigma = 12,
  }) : assert(radius >= 0),
       assert(sigma >= 0);

  final Color fill;
  final Color solidFill;
  final Color borderColor;
  final double radius;
  final double sigma;
}

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.style,
    required this.reduceTransparency,
    required this.child,
  });

  final GlassSurfaceStyle style;
  final bool reduceTransparency;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.maybeOf(context)?.highContrast ?? false;
    final useSolid = reduceTransparency || highContrast;
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: useSolid ? style.solidFill : style.fill,
        border: Border.all(color: style.borderColor),
        borderRadius: BorderRadius.circular(style.radius),
      ),
      child: child,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(style.radius),
      child: useSolid
          ? surface
          : BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: style.sigma,
                sigmaY: style.sigma,
              ),
              child: surface,
            ),
    );
  }
}
```

- 父布局负责提供有界的实际尺寸；代码只包装需要玻璃的功能表面，不能套在整页或所有 Card 上。纯色后方没有纹理可以模糊，不需要人为添加花背景来证明效果。
- `ClipRRect → BackdropFilter → DecoratedBox → 前景` 限制采样区域，前景不模糊；外部阴影另放在裁剪外。降低透明度/高对比度路径完全不创建滤镜。
- 通过主题提供 `fill`、`solidFill`、边界及前景色，不能让使用方复制一套只适合深色背景的常量。该示例未包括窗口失活、焦点环或完整主题插值，需要按任务补齐。
- 若使用 `InkWell` 等 Material 交互，提供合适的 `Material` 祖先并核对反馈是否被绘制层遮住；普通布局容器不自动拥有按钮、焦点和语义行为。

## 4. 不要混用的 API

- `BackdropFilter` 处理后方内容；`ImageFiltered` 处理自己的 child。只想模糊单张图片时选后者，不能为省成本把前者替换后者并声称效果相同。
- 较新 Flutter 的 `BackdropGroup` / `BackdropFilter.grouped` 可在满足条件时减少重复工作，但本仓库创建时的 3.24.4 没有这些 API。先检查实际 SDK；不支持时减少滤镜数量/区域，而不是偷偷升级。
- 支持分组时也不能让互相重叠的滤镜共享同一 backdrop key；分组不会自动实现系统玻璃融合，也不保证所有滤镜合并成一次 blur。
- 新版颜色、输入和辅助设置 API 同样需要版本核实。样例和生产实现以项目 SDK 为准，不在兼容旧版任务中直接使用 `Color.withValues` 等未核实接口。
- `RepaintBoundary` 可以隔离部分重绘，但不能保证缓存持续变化的背景采样；不把它当修复所有模糊性能问题的开关。

## 5. 平台集成约束

- 在既有窗口插件/通道上扩展必要能力，不同时引入第二套窗口管理方案。保留系统标题栏和当前不透明背景决定，除非用户确认改变。
- 若需要系统“减少透明度”，AppKit 可读取 `NSWorkspace.accessibilityDisplayShouldReduceTransparency` 并监听 `accessibilityDisplayOptionsDidChangeNotification`；按现有通道传给 Dart，并管理订阅生命周期。其他辅助偏好和窗口激活事件也要验证实际映射。
- `MediaQuery.highContrast`、`disableAnimations` 等字段存在，不代表项目运行环境已完整同步所有 macOS 辅助设置。不能编造 `MediaQuery.reduceTransparency`；没有平台桥接时提供应用内“减少透明效果”选项并标明系统联动未实现。
- 新增包先核对来源、许可证、维护、版本、最低 OS 和 fallback；仅在平台桥接或依赖变更得到批准后落地。不把第三方包宣传文案当功能验证。

## 官方来源

2026-12-25 核对；在线最新版 API 与当前项目版本可能不同：

- [Flutter — BackdropFilter](https://api.flutter.dev/flutter/widgets/BackdropFilter-class.html)、[ImageFiltered](https://api.flutter.dev/flutter/widgets/ImageFiltered-class.html)
- [Flutter — macOS Platform Views](https://docs.flutter.dev/platform-integration/macos/platform-views)：宿主接入方式，不是材质合成效果保证。
- [Apple — NSGlassEffectView](https://developer.apple.com/documentation/appkit/nsglasseffectview)：macOS 26 起提供的原生动态玻璃视图。
- [Apple — NSVisualEffectView](https://developer.apple.com/documentation/appkit/nsvisualeffectview)：标准原生材质与 vibrancy。
- [Apple — accessibilityDisplayShouldReduceTransparency](https://developer.apple.com/documentation/appkit/nsworkspace/accessibilitydisplayshouldreducetransparency)
