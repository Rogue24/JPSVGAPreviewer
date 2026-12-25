import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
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
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('排版模式'),
      DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xxs),
          child: Row(
              children: List.generate(DisplayMode.values.length, (index) {
            final mode = DisplayMode.values[index];
            final selected = viewModel.mode == mode;
            final title = index == 0 ? '显示全部' : '只显示${_labels[index]}';
            return Expanded(
                child: Semantics(
              selected: selected,
              child: Tooltip(
                message: title,
                excludeFromSemantics: true,
                child: TextButton(
                  style: desktopButtonStyle(selected: selected).copyWith(
                    padding: WidgetStateProperty.all(
                        const EdgeInsets.symmetric(vertical: AppSpace.sm)),
                  ),
                  onPressed: () {
                    // 图片模式仍停止动画，其他模式沿用原有显示与播放行为。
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
                    semanticLabel: title,
                  ),
                ),
              ),
            ));
          })),
        ),
      ),
    ]);
  }
}
