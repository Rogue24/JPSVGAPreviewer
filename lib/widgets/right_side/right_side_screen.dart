import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/display_mode_transition.dart';
import 'package:svga_previewer/widgets/right_side/animation_preview.dart';
import 'package:svga_previewer/widgets/right_side/frame_preview.dart';
import 'package:svga_previewer/widgets/right_side/svga_info_bar.dart';
import 'package:svgaplayer_flutter/player.dart';

class RightSideScreen extends StatelessWidget {
  const RightSideScreen({super.key, required this.controller, this.onOpenFile});
  final SVGAAnimationController controller;
  final VoidCallback? onOpenFile;

  @override
  Widget build(BuildContext context) {
    return Selector<SVGAViewModel, DisplayMode>(
      selector: (_, model) => model.mode,
      builder: (context, mode, _) =>
          LayoutBuilder(builder: (context, constraints) {
        return Column(children: [
          ConstrainedBox(
            constraints:
                BoxConstraints(maxHeight: constraints.maxHeight * 0.38),
            child: SingleChildScrollView(
                child: SVGAInfoBar(onOpenFile: onOpenFile)),
          ),
          const SizedBox(height: AppSpace.md),
          Expanded(child: _PreviewPanels(mode: mode, controller: controller)),
        ]);
      }),
    );
  }
}

class _PreviewPanels extends StatefulWidget {
  const _PreviewPanels({required this.mode, required this.controller});
  final DisplayMode mode;
  final SVGAAnimationController controller;

  @override
  State<_PreviewPanels> createState() => _PreviewPanelsState();
}

class _PreviewPanelsState extends State<_PreviewPanels> {
  late bool _animationMounted = widget.mode != DisplayMode.showBottom;
  late bool _imageMounted = widget.mode != DisplayMode.showTop;

  @override
  void didUpdateWidget(covariant _PreviewPanels oldWidget) {
    super.didUpdateWidget(oldWidget);
    _animationMounted |= widget.mode != DisplayMode.showBottom;
    _imageMounted |= widget.mode != DisplayMode.showTop;
  }

  @override
  Widget build(BuildContext context) {
    final motion = DisplayModeTransition.maybeOf(context);
    // 子树只在模式/数据变化时更新，不由动画时钟逐帧重新创建。
    final animation = _animationMounted
        ? PanelSurface(
            key: const ValueKey('animation-preview-panel'),
            color: AppColors.canvas,
            blendsWithWindow: true,
            frostedColor: AppColors.frostedCanvas,
            child: RepaintBoundary(
                child: AnimationPreview(controller: widget.controller)),
          )
        : const SizedBox.shrink();
    final image = _imageMounted
        ? const PanelSurface(
            key: ValueKey('image-preview-panel'),
            color: AppColors.canvas,
            blendsWithWindow: true,
            frostedColor: AppColors.frostedCanvas,
            child: RepaintBoundary(child: FramePreview()),
          )
        : const SizedBox.shrink();
    return LayoutBuilder(builder: (_, constraints) {
      Widget panels(DisplayModeMotionData data, bool moving) => ClipRect(
            // 只在过渡中约束退出内容；静止时仍尊重原来的绘制溢出选项。
            clipBehavior: moving ? Clip.hardEdge : Clip.none,
            child: Stack(fit: StackFit.expand, children: [
              _panel(
                data: data.animation,
                height: constraints.maxHeight,
                bottom: false,
                visible: widget.mode != DisplayMode.showBottom,
                child: animation,
              ),
              _panel(
                data: data.image,
                height: constraints.maxHeight,
                bottom: true,
                visible: widget.mode != DisplayMode.showTop,
                child: image,
              ),
            ]),
          );
      if (motion == null) {
        return panels(DisplayModeMotionData.forMode(widget.mode), false);
      }
      return AnimatedBuilder(
        animation: motion,
        builder: (_, __) => panels(motion.value, motion.isAnimating),
      );
    });
  }

  Widget _panel({
    required PreviewPanelMotion data,
    required double height,
    required bool bottom,
    required bool visible,
    required Widget child,
  }) {
    final panelHeight = math
        .max(1.0, height * data.extent - AppSpace.md * 0.5 * data.gap)
        .clamp(0.0, height);
    final opacity = data.opacity.clamp(0.0, 1.0);
    return Positioned(
      top: (bottom ? height - panelHeight : 0) + data.offset,
      left: 0,
      right: 0,
      height: panelHeight,
      child: Offstage(
        offstage: !visible && opacity == 0,
        child: TickerMode(
          enabled: visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: ExcludeFocus(
              excluding: !visible,
              child: IgnorePointer(
                ignoring: !visible,
                child: Opacity(opacity: opacity, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
