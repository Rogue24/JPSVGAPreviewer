import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/common/native_glass_surface.dart';

class SVGAInfoBar extends StatelessWidget {
  const SVGAInfoBar({super.key, this.onOpenFile});
  final VoidCallback? onOpenFile;

  @override
  Widget build(BuildContext context) {
    return Consumer<SVGAViewModel>(builder: (context, model, _) {
      final nativeGlass = NativeGlassScope.enabledOf(context);
      final openButton = Padding(
        padding: const EdgeInsets.all(AppSpace.xs),
        child: DesktopButton(
          icon: CupertinoIcons.folder_open,
          label: '打开文件',
          tooltip: '打开 SVGA 文件  ⌘O',
          iconOnly:
              MediaQuery.sizeOf(context).width < AppMetrics.compactBreakpoint,
          onPressed: onOpenFile,
        ),
      );
      final toolbar = Row(children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: AppColors.selection,
            borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
          ),
          child: const Icon(CupertinoIcons.film,
              color: AppColors.accentText, size: AppSpace.xl),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
            child: Tooltip(
          message: model.currentFileName ?? 'SVGA 预览器',
          child: Text(model.currentFileName ?? 'SVGA 预览器',
              style: AppType.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        )),
        const SizedBox(width: AppSpace.sm),
        // 覆盖预览区的空格播放绑定，聚焦按钮时仍执行标准按钮动作。
        Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          child: nativeGlass
              ? KeyedSubtree(
                  key: const ValueKey('open-file-surface'),
                  child: openButton,
                )
              : GlassSurface(
                  key: const ValueKey('open-file-surface'),
                  child: openButton,
                ),
        ),
      ]);
      return Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.xs, AppSpace.xs, AppSpace.xs, AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NativeGlassSurface(
            key: const ValueKey('native-toolbar-surface'),
            cornerRadius: AppMetrics.panelRadius,
            padding: const EdgeInsets.all(AppSpace.sm),
            fallback: toolbar,
            child: toolbar,
          ),
          const SizedBox(height: AppSpace.sm),
          if (model.currentFileName == null)
            const Text('拖入 SVGA 文件，或点击上方的打开文件按钮', style: AppType.caption)
          else if (model.totalFrames == 0)
            const Text('正在读取动画信息…', style: AppType.caption)
          else
            Row(children: [
              Expanded(
                child: Column(
                  key: const ValueKey('svga-metadata'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                        spacing: AppSpace.lg,
                        runSpacing: AppSpace.xs,
                        children: [
                          Metadata(
                              label: '帧率',
                              value: '${model.fps.toStringAsFixed(1)} FPS'),
                          Metadata(
                              label: '时长',
                              value: '${model.duration.toStringAsFixed(2)}s'),
                          Metadata(
                              label: '分辨率',
                              value:
                                  '${model.frameWidth} × ${model.frameHeight}'),
                        ]),
                    const SizedBox(height: AppSpace.xs),
                    Wrap(
                        spacing: AppSpace.lg,
                        runSpacing: AppSpace.xs,
                        children: [
                          Metadata(
                              label: 'SVGA', value: model.svgaFileSizeText),
                          Metadata(
                              label: '临时文件',
                              value:
                                  '${model.totalFileSizeMB.toStringAsFixed(1)}MB'),
                          Tooltip(
                            message: '图片解码内存估算：宽 × 高 × 4 字节，并非 App 实时内存',
                            child: Metadata(
                                label: '内存',
                                value:
                                    '${model.memoryUsage.toStringAsFixed(1)}MB'),
                          ),
                        ]),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Text('${model.totalFrames} 帧',
                  style: AppType.number.copyWith(color: AppColors.secondary)),
            ]),
        ]),
      );
    });
  }
}
