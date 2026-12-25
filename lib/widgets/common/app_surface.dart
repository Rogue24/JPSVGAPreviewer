import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';

/// 仅在 Flutter 内容内部近似玻璃，不采样桌面，不用于滤镜处理预览内容。
class GlassSurface extends StatelessWidget {
  const GlassSurface(
      {super.key, required this.child, this.reduceTransparency = false});

  final Widget child;
  final bool reduceTransparency;

  @override
  Widget build(BuildContext context) {
    final solid = reduceTransparency || MediaQuery.highContrastOf(context);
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
    return ClipRRect(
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
  }
}

class PanelSurface extends StatelessWidget {
  const PanelSurface(
      {super.key, required this.child, this.color = AppColors.panel});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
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
