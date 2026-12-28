import 'dart:math' as math;
import 'package:path/path.dart' as path;
import 'package:svga_previewer/services/preview_export_service.dart';
import 'package:svga_previewer/widgets/common/preview_context_menu.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/right_side/svga_preview.dart';
import 'package:svgaplayer_flutter/player.dart';

class AnimationPreview extends StatefulWidget {
  const AnimationPreview({super.key, required this.controller});
  final SVGAAnimationController controller;

  @override
  State<AnimationPreview> createState() => _AnimationPreviewState();
}

class _AnimationPreviewState extends State<AnimationPreview> {
  final _canvasKey = GlobalKey(debugLabel: 'SVGA 导出画布');
  String? _loadedFilePath;
  SVGAAnimationController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    return Consumer<SVGAViewModel>(builder: (context, model, _) {
      if (model.svgaFile == null) {
        return const EmptyPreview(
          icon: CupertinoIcons.play_rectangle,
          title: '动画预览',
          detail: '打开文件后，在这里查看动画',
        );
      }
      if (model.frameWidth <= 0 || model.frameHeight <= 0) {
        return const EmptyPreview(
            icon: CupertinoIcons.ellipsis, title: '正在准备预览…');
      }
      return LayoutBuilder(builder: (context, constraints) {
        final available = Size(
          math.max(1, constraints.maxWidth - AppMetrics.previewInset * 2),
          math.max(1, constraints.maxHeight - AppMetrics.previewInset * 2),
        );
        // 同时受宽和高约束，防止横向/纵向素材在窄窗口越界；不改变素材比例。
        final fitted = applyBoxFit(
          BoxFit.contain,
          Size(model.frameWidth.toDouble(), model.frameHeight.toDouble()),
          available,
        ).destination;
        final preferred =
            Size(math.max(1, fitted.width - 2), math.max(1, fitted.height - 2));
        return Stack(children: [
          const Positioned(
            top: AppSpace.sm,
            left: AppSpace.md,
            child: IgnorePointer(child: Text('动画预览', style: AppType.caption)),
          ),
          Center(
              child: SizedBox(
            width: fitted.width,
            height: fitted.height,
            child: PreviewContextMenu(
              key: const ValueKey('animation-context-target'),
              label: '是否保存该帧到本地',
              dismissOnChange: Listenable.merge([model, controller]),
              beforeOpen: () {
                if (controller.isAnimating) {
                  controller.stop();
                  // stop 本身不通知监听者；保留同一进度并刷新侧栏播放图标。
                  controller.value = controller.value;
                }
                return _loadedFilePath == model.svgaFile?.path &&
                    PreviewExportService.canCapture(_canvasKey, controller);
              },
              onSave: () async {
                final frame =
                    (controller.currentFrame + 1).toString().padLeft(4, '0');
                final name = path.basenameWithoutExtension(
                    model.currentFileName ?? 'animation');
                final bytes = await PreviewExportService.captureAnimationFrame(
                    _canvasKey, controller);
                return PreviewExportService.savePng(
                    bytes, '${name}_frame_$frame.png');
              },
              child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    SVGAPreview(
                        controller: controller,
                        file: model.svgaFile!,
                        preferredSize: preferred,
                        canvasKey: _canvasKey,
                        onLoaded: (filePath) => _loadedFilePath = filePath),
                    IgnorePointer(
                        child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: model.showBorder
                            ? Border.all(color: AppColors.border)
                            : null,
                        borderRadius:
                            BorderRadius.circular(AppMetrics.previewRadius),
                      ),
                      child:
                          SizedBox(width: fitted.width, height: fitted.height),
                    )),
                  ]),
            ),
          )),
        ]);
      });
    });
  }
}
