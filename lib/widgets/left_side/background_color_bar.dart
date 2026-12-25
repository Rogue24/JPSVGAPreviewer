import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

class BackgroundColorBar extends StatelessWidget {
  const BackgroundColorBar({super.key, required this.viewModel});
  final SVGAViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = <String, Color>{
      '透明': Colors.transparent,
      '黑色': Colors.black,
      '白色': Colors.white,
      '灰色': Colors.grey,
      '紫色': Colors.deepPurpleAccent.shade100,
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('预览背景', style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: PreviewSpacing.compact),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final entry in colors.entries)
          _ColorButton(
            label: entry.key,
            color: entry.value,
            selected: viewModel.previewBackgroundColor == entry.value,
            onPressed: () => viewModel.setPreviewBackgroundColor(entry.value),
          ),
      ]),
    ]);
  }
}

class _ColorButton extends StatelessWidget {
  const _ColorButton(
      {required this.label,
      required this.color,
      required this.selected,
      required this.onPressed});
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DesktopControl(
        label: '预览背景：$label',
        tooltip: label,
        selected: selected,
        onPressed: onPressed,
        builder: (context, hovered, pressed, focused) => AnimatedContainer(
          duration: previewTransition(context),
          width: 32,
          height: 32,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: hovered || pressed
                ? PreviewTheme.hoverFill
                : Colors.transparent,
            border: Border.all(
                color: focused
                    ? PreviewTheme.focus
                    : selected
                        ? PreviewTheme.accentLight
                        : Colors.transparent),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                  color: color == Colors.transparent
                      ? PreviewTheme.controlBorder
                      : PreviewTheme.secondary.withOpacity(0.4)),
            ),
            child: Icon(
              color == Colors.transparent
                  ? CupertinoIcons.slash_circle
                  : (selected ? CupertinoIcons.check_mark : null),
              size: 13,
              color: color == Colors.transparent
                  ? PreviewTheme.secondary
                  : color.computeLuminance() > 0.5
                      ? Colors.black
                      : Colors.white,
            ),
          ),
        ),
      );
}
