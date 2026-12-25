import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/ui/document_actions.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/ui/playback_actions.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/player.dart';
import 'svga_preview.dart';

class AnimationPreview extends StatefulWidget {
  const AnimationPreview(
      {super.key, required this.controller, this.onTogglePlayback});
  final SVGAAnimationController controller;
  final VoidCallback? onTogglePlayback;

  @override
  State<AnimationPreview> createState() => _AnimationPreviewState();
}

class _AnimationPreviewState extends State<AnimationPreview> {
  final _focus = FocusNode(debugLabel: '动画画布');
  bool _focused = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final document = context.read<SVGAViewModel>();
    if (document.isLoading || document.svgaFile == null) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.space ||
        widget.controller.frames <= 0 ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (widget.onTogglePlayback != null) {
      widget.onTogglePlayback!();
    } else {
      setState(() => togglePreviewPlayback(widget.controller));
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final document = context.watch<SVGAViewModel>();
    return ColoredBox(
      color: PreviewTheme.background,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          child: Row(children: [
            const ExcludeSemantics(
                child: Icon(CupertinoIcons.play_rectangle,
                    size: 16, color: PreviewTheme.secondary)),
            const SizedBox(width: PreviewSpacing.compact),
            Expanded(
                child: Text('动画预览',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600))),
            Flexible(
                child: Text('空格键  播放 / 暂停',
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodySmall)),
          ]),
        ),
        Expanded(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Focus(
                  focusNode: _focus,
                  onFocusChange: (value) => setState(() => _focused = value),
                  onKeyEvent: _key,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _focus.requestFocus,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: PreviewTheme.canvas,
                        borderRadius:
                            BorderRadius.circular(PreviewTheme.controlRadius),
                        border: _focused
                            ? Border.all(color: PreviewTheme.focus, width: 2)
                            : Border.all(color: PreviewTheme.separator),
                      ),
                      child: Semantics(
                          label: '动画画布',
                          focusable: true,
                          focused: _focused,
                          child: _content(context, document)),
                    ),
                  ),
                ))),
      ]),
    );
  }

  Widget _content(BuildContext context, SVGAViewModel document) {
    if (document.isLoading) {
      return const PreviewEmptyState(
          title: '正在加载 SVGA', message: '解析动画并准备内嵌图片', loading: true);
    }
    if (document.svgaFile == null) {
      return PreviewEmptyState(
        title: document.errorMessage == null ? '打开一个 SVGA 文件' : '无法加载动画',
        message: document.errorMessage ?? '拖入 SVGA 文件，或选择一个文件开始预览',
        action: DesktopButton(
          primary: true,
          onPressed:
              Actions.handler<OpenSvgaIntent>(context, const OpenSvgaIntent()),
          icon: CupertinoIcons.folder,
          label: document.errorMessage == null ? '选择文件…' : '重新选择文件',
        ),
      );
    }
    if (document.frameWidth <= 0 || document.frameHeight <= 0) {
      return const PreviewEmptyState(
          title: '画布尺寸不可用', message: '该文件没有有效的动画画布尺寸');
    }
    return Padding(
      padding: const EdgeInsets.all(PreviewSpacing.panel),
      child: LayoutBuilder(builder: (context, constraints) {
        final size = fitPreviewSize(
          Size(document.frameWidth.toDouble(), document.frameHeight.toDouble()),
          constraints.biggest,
        );
        if (size == Size.zero) return const SizedBox.shrink();
        final border = document.showBorder ? 2.0 : 0.0;
        final preferredSize = Size(math.max(1, size.width - border),
            math.max(1, size.height - border));
        return Center(
            child: SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                SVGAPreview(
                    controller: widget.controller,
                    file: document.svgaFile!,
                    preferredSize: preferredSize),
                if (document.showBorder)
                  Positioned.fill(
                      child: IgnorePointer(
                          child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: PreviewTheme.secondary),
                      borderRadius: BorderRadius.circular(
                          PreviewTheme.logicalFrameRadius),
                    ),
                  ))),
              ]),
        ));
      }),
    );
  }
}
