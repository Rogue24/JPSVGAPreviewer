import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'package:svga_previewer/ui/document_actions.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

class DocumentToolbar extends StatelessWidget {
  const DocumentToolbar({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<SVGAViewModel, NativeUiBridge>(
      builder: (context, document, appearance, child) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final payload = <String, Object>{
          'title': document.currentFileName ?? 'SVGA 预览器',
          'frames':
              document.svgaFile == null ? '' : '总帧数 ${document.totalFrames}',
          'details': document.svgaFile == null
              ? '拖入 SVGA 文件，或打开文件开始预览'
              : '帧率 ${document.fps.toStringAsFixed(1)} FPS    时长 ${document.duration.toStringAsFixed(2)} 秒    分辨率 ${document.frameWidth} × ${document.frameHeight}',
          'storage': document.svgaFile == null
              ? ''
              : 'SVGA ${document.svgaFileSizeText}    临时图片 ${document.totalFileSizeMB.toStringAsFixed(1)} MB    图片内存（估算）${document.memoryUsage.toStringAsFixed(1)} MB',
          'textScale': scale,
          'reduceTransparency': appearance.effectiveReduceTransparency ||
              MediaQuery.highContrastOf(context),
          'appReduceTransparency': appearance.reduceTransparency,
        };
        return LayoutBuilder(builder: (context, constraints) {
          // Platform-view controls remain opt-in after the real-mouse regression.
          if (appearance.nativeToolbarAvailable &&
              scale <= 1.25 &&
              constraints.maxWidth >= 580) {
            return SizedBox(
                height: 132 * scale,
                child:
                    _NativeToolbar(payload: payload, appearance: appearance));
          }
          return _FlutterToolbar(document: document, appearance: appearance);
        });
      },
    );
  }
}

class _NativeToolbar extends StatefulWidget {
  const _NativeToolbar({required this.payload, required this.appearance});
  final Map<String, Object> payload;
  final NativeUiBridge appearance;

  @override
  State<_NativeToolbar> createState() => _NativeToolbarState();
}

class _NativeToolbarState extends State<_NativeToolbar> {
  MethodChannel? _channel;
  Timer? _creationTimeout;

  @override
  void initState() {
    super.initState();
    _creationTimeout = Timer(const Duration(seconds: 5), () {
      if (mounted && _channel == null) {
        widget.appearance.useFlutterToolbar('原生工具栏创建超时');
      }
    });
  }

  @override
  void didUpdateWidget(covariant _NativeToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(oldWidget.payload, widget.payload)) unawaited(_update());
  }

  Future<void> _update() async {
    try {
      await _channel?.invokeMethod<void>('update', widget.payload);
    } on Exception catch (error) {
      if (mounted) widget.appearance.useFlutterToolbar(error.toString());
    }
  }

  void _created(int id) {
    _creationTimeout?.cancel();
    if (!mounted) return;
    _channel = MethodChannel('svga_previewer/native_ui/toolbar/$id');
    _channel!.setMethodCallHandler((call) async {
      if (!mounted) return;
      switch (call.method) {
        case 'open':
          Actions.maybeInvoke(
              context, OpenSvgaIntent(call.arguments as String?));
        case 'toggleTransparency':
          await widget.appearance
              .setReduceTransparency(!widget.appearance.reduceTransparency);
        case 'useFlutterToolbar':
          widget.appearance.useFlutterToolbar('用户选择 Flutter 工具栏');
      }
    });
    unawaited(_update());
  }

  @override
  void dispose() {
    _creationTimeout?.cancel();
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppKitView(
      viewType: NativeUiBridge.toolbarViewType,
      creationParams: widget.payload,
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: _created,
    );
  }
}

class _FlutterToolbar extends StatelessWidget {
  const _FlutterToolbar({required this.document, required this.appearance});
  final SVGAViewModel document;
  final NativeUiBridge appearance;

  Future<void> _appearanceMenu(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final origin =
        box.localToGlobal(Offset(0, box.size.height + 4), ancestor: overlay);
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
          Rect.fromLTWH(origin.dx, origin.dy, box.size.width, 0),
          Offset.zero & overlay.size),
      color: PreviewTheme.elevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: PreviewTheme.controlBorder)),
      items: [
        PopupMenuItem(
          value: 'transparency',
          height: 32,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
                appearance.reduceTransparency
                    ? CupertinoIcons.check_mark
                    : null,
                size: 14),
            const SizedBox(width: 8),
            const Text('减少透明效果', style: TextStyle(fontSize: 13)),
          ]),
        )
      ],
    );
    if (selected != null) {
      await appearance.setReduceTransparency(!appearance.reduceTransparency);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = document.svgaFile != null && !document.isLoading;
    return DesktopChrome(
      key: const ValueKey('flutter-document-toolbar'),
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              const ExcludeSemantics(
                  child: Icon(CupertinoIcons.film,
                      size: 24, color: PreviewTheme.secondary)),
              const SizedBox(width: 12),
              Expanded(
                  child: Tooltip(
                message: document.currentFileName ?? 'SVGA 预览器',
                child: SelectableText(document.currentFileName ?? 'SVGA 预览器',
                    maxLines: 1, style: Theme.of(context).textTheme.titleLarge),
              )),
              const SizedBox(width: 16),
              DesktopButton(
                onPressed: document.isLoading
                    ? null
                    : Actions.handler<OpenSvgaIntent>(
                        context, const OpenSvgaIntent()),
                icon: CupertinoIcons.folder,
                label: '打开 SVGA',
                tooltip: '打开 SVGA（⌘O）',
              ),
              const SizedBox(width: 8),
              Builder(
                  builder: (buttonContext) => DesktopButton(
                        onPressed: () => _appearanceMenu(buttonContext),
                        icon: CupertinoIcons.slider_horizontal_3,
                        tooltip: '外观设置',
                        quiet: true,
                      )),
            ]),
            const SizedBox(height: 12),
            if (loaded) ...[
              Wrap(spacing: 20, runSpacing: 4, children: [
                PreviewMetadata('帧率', '${document.fps.toStringAsFixed(1)} FPS'),
                PreviewMetadata(
                    '时长',
                    document.duration.isFinite
                        ? '${document.duration.toStringAsFixed(2)} 秒'
                        : '—'),
                PreviewMetadata(
                    '分辨率', '${document.frameWidth} × ${document.frameHeight}'),
                PreviewMetadata('总帧数', '${document.totalFrames}'),
              ]),
              const SizedBox(height: 6),
              Wrap(spacing: 20, runSpacing: 4, children: [
                PreviewMetadata('SVGA', document.svgaFileSizeText),
                PreviewMetadata('临时图片',
                    '${document.totalFileSizeMB.toStringAsFixed(1)} MB'),
                PreviewMetadata('图片内存（估算）',
                    '${document.memoryUsage.toStringAsFixed(1)} MB'),
              ]),
            ] else
              Text(document.isLoading ? '正在解析动画并提取图片…' : '拖入 SVGA 文件，或打开文件开始预览',
                  style: Theme.of(context).textTheme.bodySmall),
          ]),
    );
  }
}
