import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';
import 'dart:io';

class SVGAPreview extends StatefulWidget {
  final SVGAAnimationController controller;
  final File file;
  final Size preferredSize;
  final GlobalKey? canvasKey;
  final ValueChanged<String>? onLoaded;
  
  const SVGAPreview({super.key, required this.controller, required this.file, required this.preferredSize, this.canvasKey, this.onLoaded});
  
  @override
  State<SVGAPreview> createState() => _SVGAPreviewState();
}

class _SVGAPreviewState extends State<SVGAPreview> {
  
  @override
  void initState() {
    super.initState();
    _scheduleLoadSVGA();
  }

  @override
  void didUpdateWidget(SVGAPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file.path != widget.file.path) {
      print("SVGAPreview didUpdateWidget: SVGA文件【已】变化");
      _scheduleLoadSVGA();
    }
  }
  
  void _scheduleLoadSVGA() {
    // 首次从图片模式展开时，侧栏可能已监听控制器；不要在布局中 reset。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSVGA();
    });
  }

  Future<void> _loadSVGA() async {
    try {
      widget.controller.reset();
      final parser = SVGAParser(); // 如果使用的是const parser，这里会是同一个实例
      print("SVGAPreview parser.hashCode: ${parser.hashCode}");
      final file = widget.file;
      final videoItem = await parser.decodeFromBuffer(
        await file.readAsBytes(),
      );
      if (mounted && widget.file.path == file.path) {
        widget.controller.videoItem = videoItem;
        widget.onLoaded?.call(file.path);
        if (context.read<SVGAViewModel>().mode != DisplayMode.showBottom) {
          print("SVGAPreview 开始播放");
          widget.controller.repeat();
        }
      } else {
        videoItem.dispose();
      }
    } catch (e) {
      print('SVGAPreview 加载SVGA文件失败: $e');
    }
  }
  
  @override
  void dispose() {
    // 一旦Widget中展示的数据发生变化，就会销毁现在这个Widget，然后重新构建整个Widget，因此：
    // ❌ 不能在这里释放controller，因为它是由父组件管理的
    // widget.controller.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Consumer<SVGAViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          width: widget.preferredSize.width,
          height: widget.preferredSize.height,
          decoration: BoxDecoration(
            color: viewModel.previewBackgroundColor,
            borderRadius: viewModel.showBorder ? BorderRadius.circular(6) : null,
          ),
          clipBehavior: viewModel.allowDrawingOverflow ? Clip.none : Clip.hardEdge,
          child: SVGAImage(
            widget.controller,
            key: widget.canvasKey,
            fit: BoxFit.contain,
            // 进度到达 100% 时保留末帧，避免完成状态触发自动清屏。
            clearsAfterStop: false,
            filterQuality: FilterQuality.high, 
            // allowDrawingOverflow: viewModel.allowDrawingOverflow,
            preferredSize: widget.preferredSize,
          ),
        );
      }
    );
  }
} 