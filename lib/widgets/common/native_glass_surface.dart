import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:svga_previewer/services/native_glass_service.dart';

class NativeGlassScope extends InheritedNotifier<NativeGlassController> {
  const NativeGlassScope({
    super.key,
    required NativeGlassController controller,
    required super.child,
  }) : super(notifier: controller);

  static NativeGlassCapabilities of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NativeGlassScope>()
          ?.notifier
          ?.value ??
      const NativeGlassCapabilities();

  static bool enabledOf(BuildContext context) =>
      of(context).enabled && !MediaQuery.highContrastOf(context);

  static bool windowFrostedOf(BuildContext context) =>
      of(context).windowFrostedEnabled && !MediaQuery.highContrastOf(context);
}

/// 原生材质只负责背景；Flutter 继续负责文字、鼠标、快捷键和语义。
/// 不支持的系统直接返回调用方的旧组件，不改变旧布局。
class NativeGlassSurface extends StatelessWidget {
  const NativeGlassSurface({
    super.key,
    required this.child,
    required this.fallback,
    required this.cornerRadius,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final Widget fallback;
  final double cornerRadius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (!NativeGlassScope.enabledOf(context)) return fallback;
    final brightness = Theme.of(context).brightness;
    return ClipRRect(
      borderRadius: BorderRadius.circular(cornerRadius),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: ExcludeFocus(
                child: IgnorePointer(
                  child: AppKitView(
                    key: ValueKey((cornerRadius, brightness)),
                    viewType: 'svga_viewer/native_glass',
                    hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                    creationParamsCodec: const StandardMessageCodec(),
                    creationParams: <String, Object>{
                      'cornerRadius': cornerRadius,
                      'dark': brightness == Brightness.dark,
                      'interactive': true,
                    },
                  ),
                ),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}
