import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/common/display_mode_transition.dart';
import 'package:svgaplayer_flutter/player.dart';

class DisplayModeBar extends StatelessWidget {
  const DisplayModeBar(
      {super.key, required this.viewModel, required this.controller});
  final SVGAViewModel viewModel;
  final SVGAAnimationController controller;

  static const _labels = ['全部', '动画', '图片'];
  static final _icons = [
    previewIcons.all,
    previewIcons.animation,
    previewIcons.image
  ];

  @override
  Widget build(BuildContext context) {
    final motion = DisplayModeTransition.maybeOf(context);
    Widget segments(double selection) => Stack(children: [
          Positioned.fill(
            child: IgnorePointer(
              child: FractionallySizedBox(
                alignment: Alignment(selection.clamp(0.0, 2.0) - 1, 0),
                widthFactor: 1 / DisplayMode.values.length,
                child: DecoratedBox(
                  key: const ValueKey('display-mode-selection'),
                  decoration: BoxDecoration(
                    color: AppColors.selection,
                    border: Border.all(color: AppColors.accent),
                    borderRadius:
                        BorderRadius.circular(AppMetrics.controlRadius),
                  ),
                ),
              ),
            ),
          ),
          Row(
              children: List.generate(DisplayMode.values.length, (index) {
            final mode = DisplayMode.values[index];
            final selected = viewModel.mode == mode;
            final title = index == 0 ? '显示全部' : '只显示${_labels[index]}';
            final emphasis = (1 - (selection - index).abs()).clamp(0.0, 1.0);
            return Expanded(
              child: Semantics(
                selected: selected,
                child: Tooltip(
                  message: title,
                  excludeFromSemantics: true,
                  child: TextButton(
                    style: desktopButtonStyle().copyWith(
                      // 悬停层保持半透明，不能盖住后方移动的选中底板。
                      backgroundColor:
                          WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.pressed)) {
                          return AppColors.pressed;
                        }
                        if (states.contains(WidgetState.hovered)) {
                          return AppColors.hover;
                        }
                        return Colors.transparent;
                      }),
                      padding: WidgetStateProperty.all(
                          const EdgeInsets.symmetric(vertical: AppSpace.sm)),
                    ),
                    onPressed: () {
                      if (selected) return;
                      // 图片模式仍停止动画，其他模式不因排版过渡重置播放。
                      if (mode == DisplayMode.showBottom &&
                          controller.videoItem != null &&
                          controller.isAnimating) {
                        controller.stop();
                      }
                      viewModel.setMode(mode);
                    },
                    child: Icon(
                      _icons[index],
                      size: AppMetrics.iconSize,
                      color: Color.lerp(
                          AppColors.text, AppColors.accentText, emphasis),
                      semanticLabel: title,
                    ),
                  ),
                ),
              ),
            );
          })),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('排版模式'),
      DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xxs),
          child: motion == null
              ? segments(viewModel.mode.index.toDouble())
              : AnimatedBuilder(
                  animation: motion,
                  builder: (_, __) => segments(motion.value.selection),
                ),
        ),
      ),
    ]);
  }
}
