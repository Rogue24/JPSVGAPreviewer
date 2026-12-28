import 'dart:ui' as ui;
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:svga_previewer/services/preview_export_service.dart';
import 'package:svga_previewer/widgets/common/preview_context_menu.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';

class FramePreview extends StatelessWidget {
  const FramePreview({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SVGAViewModel>(builder: (context, model, _) {
      final file = model.currentFrame;
      if (file == null) {
        return const EmptyPreview(
          icon: CupertinoIcons.photo_on_rectangle,
          title: '图片资源预览',
          detail: '从左侧选择一张图片查看详情',
        );
      }
      final info = model.currentFrameInfo;
      final name = file.uri.pathSegments.last;
      return LayoutBuilder(builder: (context, constraints) {
        return Column(children: [
          // 元数据独立占位，不再覆盖图片；矮窗口中可滚动查看全部信息。
          ConstrainedBox(
            constraints:
                BoxConstraints(maxHeight: constraints.maxHeight * 0.45),
            child: SingleChildScrollView(
                child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.xs),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(CupertinoIcons.photo,
                          size: AppMetrics.iconSize, color: AppColors.muted),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                          child: Tooltip(
                        message: name,
                        child: Text(name,
                            style:
                                AppType.label.copyWith(color: AppColors.text),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      )),
                      const SizedBox(width: AppSpace.sm),
                      Text(
                          '图 ${model.currentFrameIndex + 1} / ${model.frames.length}',
                          style: AppType.caption),
                    ]),
                    const SizedBox(height: AppSpace.xs),
                    if (info != null)
                      Wrap(
                          spacing: AppSpace.lg,
                          runSpacing: AppSpace.xs,
                          children: [
                            Metadata(
                                label: '尺寸',
                                value: '${info.width} × ${info.height}'),
                            Metadata(label: '文件大小', value: info.fileSizeText),
                            Metadata(
                                label: '内存',
                                value:
                                    '${info.memoryUsageMB.toStringAsFixed(2)}MB'),
                          ])
                    else
                      _ImageDimensions(filePath: file.path),
                  ]),
            )),
          ),
          Expanded(
              child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Center(
                child: PreviewContextMenu(
                    key: const ValueKey('image-context-target'),
                    label: '是否保存到本地',
                    dismissOnChange: model,
                    onSave: () async {
                      final animationName = path.basenameWithoutExtension(
                          model.currentFileName ?? 'animation');
                      final imageName =
                          path.basenameWithoutExtension(file.path);
                      final bytes = await file.readAsBytes();
                      return PreviewExportService.savePng(
                          bytes, '${animationName}_image_$imageName.png');
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: model.previewBackgroundColor,
                        border: model.showBorder
                            ? Border.all(color: AppColors.border)
                            : null,
                        borderRadius: model.showBorder
                            ? BorderRadius.circular(AppMetrics.previewRadius)
                            : null,
                      ),
                      child: Image.file(
                        file,
                        key: ValueKey(
                            'preview_${model.currentFileName}_${model.currentFrameIndex}'),
                        fit: BoxFit.contain,
                        gaplessPlayback: false,
                        semanticLabel: '图片资源 $name',
                        errorBuilder: (_, __, ___) => const EmptyPreview(
                          icon: CupertinoIcons.exclamationmark_triangle,
                          title: '无法显示这张图片',
                        ),
                      ),
                    ))),
          )),
        ]);
      });
    });
  }
}

/// 兼容只有文件、没有 FrameInfo 的既有调用；缓存 future，避免每次 build 重解码。
class _ImageDimensions extends StatefulWidget {
  const _ImageDimensions({required this.filePath});
  final String filePath;
  @override
  State<_ImageDimensions> createState() => _ImageDimensionsState();
}

class _ImageDimensionsState extends State<_ImageDimensions> {
  late Future<Size> _size;
  Future<Size> _readSize() async {
    final data = await File(widget.filePath).readAsBytes();
    final codec = await ui.instantiateImageCodec(data);
    try {
      final frame = await codec.getNextFrame();
      final size =
          Size(frame.image.width.toDouble(), frame.image.height.toDouble());
      frame.image.dispose();
      return size;
    } finally {
      codec.dispose();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _size = _readSize();
  }

  @override
  void didUpdateWidget(covariant _ImageDimensions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath != widget.filePath) _size = _readSize();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Size>(
        future: _size,
        builder: (_, snapshot) => snapshot.hasData
            ? Metadata(
                label: '尺寸',
                value:
                    '${snapshot.data!.width.toInt()} × ${snapshot.data!.height.toInt()}')
            : const SizedBox.shrink(),
      );
}
