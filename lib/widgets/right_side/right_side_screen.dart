import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/player.dart';
import 'animation_preview.dart';
import 'frame_preview.dart';
import 'svga_info_bar.dart';

class RightSideScreen extends StatelessWidget {
  const RightSideScreen(
      {super.key, required this.controller, this.onTogglePlayback});
  final SVGAAnimationController controller;
  final VoidCallback? onTogglePlayback;

  @override
  Widget build(BuildContext context) => Selector<SVGAViewModel, DisplayMode>(
        selector: (_, document) => document.mode,
        builder: (context, mode, child) => Column(children: [
          const SVGAInfoBar(),
          if (mode != DisplayMode.showBottom)
            Expanded(
              key: const ValueKey('animation-pane'),
              flex: mode == DisplayMode.showAll ? 65 : 1,
              child: AnimationPreview(
                  controller: controller, onTogglePlayback: onTogglePlayback),
            ),
          if (mode == DisplayMode.showAll)
            const SizedBox(
                height: 1, child: ColoredBox(color: PreviewTheme.separator)),
          if (mode != DisplayMode.showTop)
            const Expanded(
                key: ValueKey('image-pane'), flex: 35, child: FramePreview()),
        ]),
      );
}
