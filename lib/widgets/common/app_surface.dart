import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'native_glass_surface.dart';

/// 新系统使用局部 AppKit 玻璃；旧系统保留原有 Flutter 表面。
class GlassSurface extends StatelessWidget {
  const GlassSurface(
      {super.key, required this.child, this.reduceTransparency = false});

  final Widget child;
  final bool reduceTransparency;

  @override
  Widget build(BuildContext context) {
    final capabilities = NativeGlassScope.of(context);
    final solid = reduceTransparency ||
        MediaQuery.highContrastOf(context) ||
        capabilities.reduceTransparency ||
        capabilities.increaseContrast;
    final radius = BorderRadius.circular(AppMetrics.panelRadius);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: solid ? AppColors.glassSolid : AppColors.glass,
        borderRadius: radius,
        border: Border.all(
            color: solid ? AppColors.secondary : AppColors.highlight),
        gradient: solid
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.glassHighlight, AppColors.glassClear],
              ),
      ),
      child: child,
    );
    final fallback = ClipRRect(
      borderRadius: radius,
      child: solid
          ? surface
          : BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: AppMetrics.blurSigma,
                sigmaY: AppMetrics.blurSigma,
              ),
              child: surface,
            ),
    );
    if (solid) return fallback;
    return NativeGlassSurface(
      cornerRadius: AppMetrics.panelRadius,
      fallback: fallback,
      child: child,
    );
  }
}

/// 页面只承担深色染色，真实背景模糊由窗口底部的 AppKit 材质完成。
class WindowBackground extends StatelessWidget {
  const WindowBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final frosted = NativeGlassScope.windowFrostedOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: frosted
              ? const [
                  AppColors.frostedWindowTop,
                  AppColors.frostedWindow,
                  AppColors.frostedWindow
                ]
              : const [AppColors.panel, AppColors.window, AppColors.window],
        ),
      ),
    );
  }
}

class PanelSurface extends StatelessWidget {
  const PanelSurface(
      {super.key,
      required this.child,
      this.color = AppColors.panel,
      this.blendsWithWindow = false,
      this.frostedColor = AppColors.frostedSidebar});
  final Widget child;
  // 未启用磨砂或辅助功能要求实体背景时使用原有底色。
  final Color color;
  final bool blendsWithWindow;
  final Color frostedColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: blendsWithWindow && NativeGlassScope.windowFrostedOf(context)
            ? frostedColor
            : color,
        borderRadius: BorderRadius.circular(AppMetrics.panelRadius),
        border: Border.all(color: AppColors.separator),
      ),
      // 面板本身不裁剪动画的绘制溢出，是否裁剪仍由播放器的业务选项决定。
      child: child,
    );
  }
}

class EmptyPreview extends StatelessWidget {
  const EmptyPreview(
      {super.key, required this.icon, required this.title, this.detail});
  final IconData icon;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
                child: Icon(icon, color: AppColors.muted, size: AppSpace.xxl)),
            const SizedBox(height: AppSpace.md),
            Text(title, style: AppType.label, textAlign: TextAlign.center),
            if (detail != null) ...[
              const SizedBox(height: AppSpace.xs),
              Text(detail!,
                  style: AppType.caption, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}

class Metadata extends StatelessWidget {
  const Metadata({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text.rich(TextSpan(
      text: '$label ',
      style: AppType.caption,
      children: [
        TextSpan(
            text: value,
            style: AppType.number.copyWith(color: AppColors.secondary))
      ],
    ));
  }
}
