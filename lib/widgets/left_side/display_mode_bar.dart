import 'package:flutter/material.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/player.dart';

class DisplayModeBar extends StatelessWidget {
  const DisplayModeBar(
      {super.key, required this.viewModel, required this.controller});
  final SVGAViewModel viewModel;
  final SVGAAnimationController controller;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('排版模式', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: PreviewTheme.window.withOpacity(0.7),
              borderRadius: BorderRadius.circular(PreviewTheme.controlRadius),
              border: Border.all(color: PreviewTheme.separator),
            ),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Row(children: [
                for (final entry in const {
                  DisplayMode.showAll: '全部',
                  DisplayMode.showTop: '动画',
                  DisplayMode.showBottom: '图片',
                }.entries)
                  Expanded(
                      child: DesktopControl(
                    label: entry.value,
                    selected: entry.key == viewModel.mode,
                    onPressed: () {
                      if (entry.key == viewModel.mode) return;
                      if (entry.key == DisplayMode.showBottom &&
                          controller.isAnimating) controller.stop();
                      viewModel.setMode(entry.key);
                    },
                    builder: (context, hovered, pressed, focused) =>
                        AnimatedContainer(
                      duration: previewTransition(context),
                      constraints: const BoxConstraints(minHeight: 32),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 6),
                      decoration: BoxDecoration(
                        color: entry.key == viewModel.mode
                            ? PreviewTheme.controlHighlight
                            : hovered || pressed
                                ? PreviewTheme.hoverFill
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: focused
                                ? PreviewTheme.focus
                                : entry.key == viewModel.mode
                                    ? PreviewTheme.controlBorder
                                    : Colors.transparent),
                        boxShadow: entry.key == viewModel.mode
                            ? const [
                                BoxShadow(
                                    color: Color(0x40000000),
                                    blurRadius: 2,
                                    offset: Offset(0, 1))
                              ]
                            : null,
                      ),
                      child: Text(entry.value,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: entry.key == viewModel.mode
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: entry.key == viewModel.mode
                                ? PreviewTheme.text
                                : PreviewTheme.secondary,
                          )),
                    ),
                  )),
              ]),
            ),
          ),
        ],
      );
}
