import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:svgaplayer_flutter/player.dart';

/// 原尺寸 PNG 导出。只重绘播放器画布，不包含预览背景、边框或浮层。
abstract final class PreviewExportService {
  static const channel = MethodChannel('svga_viewer/export');

  static bool canCapture(
      GlobalKey previewKey, SVGAAnimationController controller) {
    return controller.videoItem != null && _painter(previewKey) != null;
  }

  static Future<Uint8List> captureAnimationFrame(
      GlobalKey previewKey, SVGAAnimationController controller) async {
    final movie = controller.videoItem;
    final painter = _painter(previewKey);
    if (movie == null || painter == null || controller.isAnimating) {
      throw StateError('请先暂停并等待动画加载完成');
    }
    final width = movie.params.viewBoxWidth.round();
    final height = movie.params.viewBoxHeight.round();
    if (width <= 0 || height <= 0) throw StateError('动画画布尺寸无效');

    // 复用 SVGAImage 正在使用的公开 CustomPainter 接口。在第一个 await 前
    // 记录当前帧，后续播放、切换文件不会改变本次导出的画面。
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(width.toDouble(), height.toDouble());
    canvas.clipRect(Offset.zero & size);
    try {
      painter.paint(canvas, size);
    } catch (_) {
      recorder.endRecording().dispose();
      rethrow;
    }
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = await picture.toImage(width, height);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('无法生成 PNG 图片');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image?.dispose();
      picture.dispose();
    }
  }

  // SVGAImage 的 CustomPaint 位于 IgnorePointer 下；不访问依赖的私有类。
  static CustomPainter? _painter(GlobalKey previewKey) {
    CustomPainter? result;
    void visit(RenderObject object) {
      if (object is RenderCustomPaint) {
        result ??= object.painter;
      } else {
        object.visitChildren(visit);
      }
    }

    final object = previewKey.currentContext?.findRenderObject();
    if (object != null) visit(object);
    return result;
  }

  /// 在 Finder 中打开所在文件夹，并选中已保存的图片。
  static Future<void> revealFile(String savedPath) {
    return channel.invokeMethod<void>('revealFile', {'path': savedPath});
  }

  /// macOS 在用户选择的 URL 上直接写入，取消保存返回 null。
  static Future<String?> savePng(Uint8List bytes, String suggestedName) {
    return channel.invokeMethod<String>('savePNG', {
      'bytes': bytes,
      'suggestedName': suggestedName,
    });
  }
}
