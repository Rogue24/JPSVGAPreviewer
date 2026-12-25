import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/ui/document_actions.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

class FramePreview extends StatelessWidget {
  const FramePreview({super.key});

  @override
  Widget build(BuildContext context) => Consumer<SVGAViewModel>(
        builder: (context, document, child) {
          final file = document.currentFrame;
          if (file == null) {
            if (document.errorMessage != null &&
                document.mode == DisplayMode.showBottom) {
              return ColoredBox(
                  color: PreviewTheme.background,
                  child: PreviewEmptyState(
                    icon: CupertinoIcons.photo,
                    title: '无法加载图片资源',
                    message: document.errorMessage!,
                    action: DesktopButton(
                      onPressed: Actions.handler<OpenSvgaIntent>(
                          context, const OpenSvgaIntent()),
                      label: '重新选择文件',
                    ),
                  ));
            }
            return ColoredBox(
                color: PreviewTheme.background,
                child: PreviewEmptyState(
                  icon: CupertinoIcons.photo,
                  title: document.isLoading
                      ? '正在准备图片资源'
                      : (document.svgaFile == null ? '图片检视' : '没有内嵌图片'),
                  message: document.svgaFile == null
                      ? '选择左侧素材，查看原图和资源信息'
                      : '这个文件仍可在“动画”模式中预览',
                ));
          }
          final info = document.currentFrameInfo;
          if (info != null) {
            return _ImageInspector(
                document: document,
                size: Size(info.width.toDouble(), info.height.toDouble()));
          }
          return _ImageSizeFallback(
              key: ValueKey(file.path), file: file, document: document);
        },
      );
}

class _ImageSizeFallback extends StatefulWidget {
  const _ImageSizeFallback(
      {super.key, required this.file, required this.document});
  final File file;
  final SVGAViewModel document;

  @override
  State<_ImageSizeFallback> createState() => _ImageSizeFallbackState();
}

class _ImageSizeFallbackState extends State<_ImageSizeFallback> {
  late final _size = _readSize();

  Future<Size?> _readSize() async {
    try {
      final image = await decodeImageFromList(await widget.file.readAsBytes());
      try {
        return Size(image.width.toDouble(), image.height.toDouble());
      } finally {
        image.dispose();
      }
    } on Exception {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Size?>(
        future: _size,
        builder: (context, snapshot) => snapshot.data == null
            ? const ColoredBox(
                color: PreviewTheme.background,
                child: PreviewEmptyState(
                    icon: CupertinoIcons.photo,
                    title: '读取图片尺寸',
                    message: '若图片无法读取，请重新打开文件'))
            : _ImageInspector(document: widget.document, size: snapshot.data!),
      );
}

class _ImageInspector extends StatelessWidget {
  const _ImageInspector({required this.document, required this.size});
  final SVGAViewModel document;
  final Size size;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: PreviewTheme.background,
        child: Padding(
            padding: const EdgeInsets.all(PreviewSpacing.panel),
            child: LayoutBuilder(builder: (context, constraints) {
              final info = _details(context);
              final image = _image();
              if (constraints.maxWidth >= 480) {
                return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 2, child: info),
                      const SizedBox(width: 16),
                      const VerticalDivider(width: 1, thickness: 1),
                      const SizedBox(width: 16),
                      Expanded(flex: 3, child: image),
                    ]);
              }
              return Column(children: [
                Flexible(flex: 1, child: info),
                const SizedBox(height: PreviewSpacing.compact),
                Expanded(flex: 2, child: image),
              ]);
            })),
      );

  Widget _details(BuildContext context) {
    final name = document.currentFrame!.uri.pathSegments.last;
    final info = document.currentFrameInfo;
    return SingleChildScrollView(
        child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const ExcludeSemantics(
              child: Icon(CupertinoIcons.photo,
                  size: 18, color: PreviewTheme.secondary)),
          const SizedBox(width: PreviewSpacing.compact),
          Expanded(
              child: Tooltip(
                  message: name,
                  child: SelectableText(name,
                      maxLines: 2,
                      style: Theme.of(context).textTheme.titleMedium))),
        ]),
        const SizedBox(height: PreviewSpacing.section),
        PreviewMetadata('图片',
            '${document.currentFrameIndex + 1} / ${document.frames.length}'),
        const SizedBox(height: PreviewSpacing.micro),
        PreviewMetadata('尺寸', '${size.width.toInt()} × ${size.height.toInt()}'),
        const SizedBox(height: PreviewSpacing.compact),
        PreviewMetadata('文件大小', info?.fileSizeText ?? '—'),
        const SizedBox(height: PreviewSpacing.micro),
        PreviewMetadata('图片内存（估算）',
            info == null ? '—' : '${info.memoryUsageMB.toStringAsFixed(2)} MB'),
      ],
    ));
  }

  Widget _image() => DecoratedBox(
        decoration: BoxDecoration(
            color: PreviewTheme.canvas,
            borderRadius: BorderRadius.circular(PreviewTheme.controlRadius),
            border: Border.all(color: PreviewTheme.separator)),
        child: Padding(
          padding: const EdgeInsets.all(PreviewSpacing.section),
          child: LayoutBuilder(builder: (context, constraints) {
            final fitted = fitPreviewSize(size, constraints.biggest);
            if (fitted == Size.zero) return const SizedBox.shrink();
            return Center(
                child: Container(
              width: fitted.width,
              height: fitted.height,
              decoration: BoxDecoration(
                color: document.previewBackgroundColor,
                border: document.showBorder
                    ? Border.all(color: PreviewTheme.secondary)
                    : null,
                borderRadius: document.showBorder
                    ? BorderRadius.circular(PreviewTheme.logicalFrameRadius)
                    : null,
              ),
              child: Image.file(
                document.currentFrame!,
                key: ValueKey(
                    'preview_${document.currentFileName}_${document.currentFrameIndex}'),
                fit: BoxFit.contain,
                gaplessPlayback: false,
                errorBuilder: (_, __, ___) => const Center(
                    child: Icon(CupertinoIcons.exclamationmark_triangle,
                        color: PreviewTheme.secondary)),
              ),
            ));
          }),
        ),
      );
}
