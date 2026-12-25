import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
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
          if (mode != DisplayMode.showBottom)
            Expanded(
              child: PanelSurface(
                  color: AppColors.canvas,
                  child: AnimationPreview(controller: controller)),
            ),
          if (mode == DisplayMode.showAll) const SizedBox(height: AppSpace.md),
          if (mode != DisplayMode.showTop)
            const Expanded(
              child:
                  PanelSurface(color: AppColors.canvas, child: FramePreview()),
            ),
        ]);
      }),
    );
  }
}
