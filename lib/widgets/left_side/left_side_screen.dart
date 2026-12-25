import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/player.dart';
import 'background_color_bar.dart';
import 'display_mode_bar.dart';
import 'frames_list.dart';
import 'svga_control_bar.dart';
import 'toggle_border_bar.dart';

class LeftSideScreen extends StatelessWidget {
  const LeftSideScreen(
      {super.key, required this.controller, this.onTogglePlayback});
  final SVGAAnimationController controller;
  final VoidCallback? onTogglePlayback;

  @override
  Widget build(BuildContext context) => DesktopChrome(
        sidebar: true,
        child: Consumer<SVGAViewModel>(
          builder: (context, document, child) => LayoutBuilder(
            builder: (context, constraints) => Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Row(children: [
                  const Icon(CupertinoIcons.square_grid_2x2,
                      size: 15, color: PreviewTheme.secondary),
                  const SizedBox(width: 8),
                  const Expanded(
                      child: Text('图片素材',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600))),
                  Text('${document.frames.length}',
                      style: const TextStyle(
                          fontSize: 12,
                          color: PreviewTheme.secondary,
                          fontFeatures: PreviewTheme.numberFeatures)),
                ]),
              ),
              Expanded(
                  child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: document.frames.isNotEmpty
                    ? FramesList(
                        key: ValueKey(document.svgaFile?.path),
                        viewModel: document)
                    : PreviewEmptyState(
                        icon: CupertinoIcons.photo,
                        loading: document.isLoading,
                        title: document.isLoading
                            ? '正在提取素材'
                            : (document.errorMessage != null
                                ? '加载失败'
                                : '暂无图片素材'),
                        message: document.svgaFile == null
                            ? '打开 SVGA 后，在这里浏览内嵌图片'
                            : '该动画没有可提取的内嵌图片',
                      ),
              )),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: math.max(120, constraints.maxHeight * 0.60)),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: PreviewTheme.surface.withOpacity(0.72),
                    border: const Border(
                        top: BorderSide(color: PreviewTheme.edgeHighlight)),
                  ),
                  child: SingleChildScrollView(
                    key: const PageStorageKey('preview-settings'),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (document.mode != DisplayMode.showBottom) ...[
                            SVGAControlBar(
                              viewModel: document,
                              controller: controller,
                              enabled: document.svgaFile != null &&
                                  !document.isLoading,
                              onTogglePlayback: onTogglePlayback,
                            ),
                            const Divider(height: 24, thickness: 1),
                          ],
                          const Padding(
                            padding: EdgeInsets.only(bottom: 4),
                            child: Text('预览设置',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: PreviewTheme.secondary)),
                          ),
                          PreviewToggleRow(
                            label: '允许绘制溢出',
                            icon: CupertinoIcons.crop,
                            tooltip: '仅影响动画：允许超出逻辑画布边界的内容绘制',
                            value: document.allowDrawingOverflow,
                            onChanged: document.svgaFile != null &&
                                    document.mode != DisplayMode.showBottom &&
                                    !document.isLoading
                                ? document.setAllowDrawingOverflow
                                : null,
                          ),
                          ToggleBorderBar(viewModel: document),
                          const SizedBox(height: 12),
                          BackgroundColorBar(viewModel: document),
                          const SizedBox(height: 12),
                          DisplayModeBar(
                              viewModel: document, controller: controller),
                        ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}
