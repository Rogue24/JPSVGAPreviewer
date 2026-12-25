import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

class FramesList extends StatefulWidget {
  const FramesList({super.key, required this.viewModel});
  final SVGAViewModel viewModel;

  @override
  State<FramesList> createState() => _FramesListState();
}

class _FramesListState extends State<FramesList> {
  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: '图片素材');
  bool _focused = false;
  double _rowExtent = 1;
  Duration _transitionDuration = PreviewTheme.transition;

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed) {
      return KeyEventResult.ignored;
    }
    final current = widget.viewModel.currentFrameIndex;
    final count = widget.viewModel.frames.length;
    if (count == 0) return KeyEventResult.ignored;
    int? next;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) next = current - 1;
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) next = current + 1;
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) next = current - 2;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) next = current + 2;
    if (event.logicalKey == LogicalKeyboardKey.home) next = 0;
    if (event.logicalKey == LogicalKeyboardKey.end) next = count - 1;
    if (next == null) return KeyEventResult.ignored;
    final index = next.clamp(0, count - 1).toInt();
    widget.viewModel.setCurrentFrameIndex(index);
    _reveal(index);
    return KeyEventResult.handled;
  }

  void _reveal(int index) {
    if (!_scroll.hasClients) return;
    final top = (index ~/ 2) * _rowExtent;
    final bottom = top + _rowExtent;
    final viewport = _scroll.position.viewportDimension;
    final target = top < _scroll.offset
        ? top
        : (bottom > _scroll.offset + viewport
            ? bottom - viewport
            : _scroll.offset);
    final offset =
        target.clamp(0.0, _scroll.position.maxScrollExtent).toDouble();
    final duration = _transitionDuration;
    if (duration == Duration.zero) {
      _scroll.jumpTo(offset);
    } else {
      _scroll.animateTo(offset, duration: duration, curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: _focus,
        onFocusChange: (value) => setState(() => _focused = value),
        onKeyEvent: _key,
        child: Semantics(
          label: '图片素材列表，使用方向键选择图片',
          focusable: true,
          focused: _focused,
          child: LayoutBuilder(builder: (context, constraints) {
            _transitionDuration = previewTransition(context);
            final tileWidth = math.max(1.0, (constraints.maxWidth - 12) / 2);
            _rowExtent = tileWidth / 0.82 + 8;
            return Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: GridView.builder(
                key: PageStorageKey(
                    'resources_${widget.viewModel.svgaFile?.path}'),
                controller: _scroll,
                padding: const EdgeInsets.only(right: 4, bottom: 4),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 0.82,
                ),
                itemCount: widget.viewModel.frames.length,
                itemBuilder: (context, index) => _ResourceTile(
                  document: widget.viewModel,
                  index: index,
                  keyboardFocus:
                      _focused && index == widget.viewModel.currentFrameIndex,
                  decodeWidth:
                      (tileWidth * MediaQuery.devicePixelRatioOf(context))
                          .ceil(),
                  onPressed: () {
                    _focus.requestFocus();
                    widget.viewModel.setCurrentFrameIndex(index);
                  },
                ),
              ),
            );
          }),
        ),
      );
}

class _ResourceTile extends StatefulWidget {
  const _ResourceTile(
      {required this.document,
      required this.index,
      required this.keyboardFocus,
      required this.decodeWidth,
      required this.onPressed});
  final SVGAViewModel document;
  final int index;
  final bool keyboardFocus;
  final int decodeWidth;
  final VoidCallback onPressed;

  @override
  State<_ResourceTile> createState() => _ResourceTileState();
}

class _ResourceTileState extends State<_ResourceTile> {
  @override
  Widget build(BuildContext context) => _ResourceTileContent(
        document: widget.document,
        index: widget.index,
        keyboardFocus: widget.keyboardFocus,
        decodeWidth: widget.decodeWidth,
        onPressed: widget.onPressed,
      );
}

class _ResourceTileContent extends StatelessWidget {
  const _ResourceTileContent(
      {required this.document,
      required this.index,
      required this.keyboardFocus,
      required this.decodeWidth,
      required this.onPressed});
  final SVGAViewModel document;
  final int index;
  final bool keyboardFocus;
  final int decodeWidth;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final selected = index == document.currentFrameIndex;
    final file = document.frames[index];
    final info =
        index < document.frameInfos.length ? document.frameInfos[index] : null;
    final active =
        context.select<NativeUiBridge?, bool>((a) => a?.windowActive ?? true);
    return DesktopControl(
      label:
          '图片 ${index + 1}，${file.uri.pathSegments.last}${info == null ? '' : '，${info.fileSizeText}'}',
      tooltip: file.uri.pathSegments.last,
      selected: selected,
      canRequestFocus: false,
      onPressed: onPressed,
      builder: (context, hovered, pressed, focused) => Column(children: [
        Expanded(
            child: AnimatedContainer(
          duration: previewTransition(context),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected
                ? PreviewTheme.selectionFill
                : hovered || pressed
                    ? PreviewTheme.hoverFill
                    : PreviewTheme.window.withOpacity(0.5),
            borderRadius: BorderRadius.circular(PreviewTheme.tileRadius),
            border: Border.all(
              color: keyboardFocus
                  ? PreviewTheme.focus
                  : selected
                      ? active
                          ? PreviewTheme.accentLight
                          : PreviewTheme.secondary
                      : PreviewTheme.separator.withOpacity(0.65),
              width: keyboardFocus || selected ? 2 : 1,
            ),
          ),
          child: Stack(fit: StackFit.expand, children: [
            Image.file(
              file,
              key: ValueKey('resource_${document.currentFileName}_$index'),
              fit: BoxFit.contain,
              cacheWidth:
                  info != null && info.width > decodeWidth ? decodeWidth : null,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const Icon(CupertinoIcons.photo,
                  color: PreviewTheme.secondary),
            ),
            if (selected)
              Align(
                alignment: Alignment.topRight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: active
                          ? PreviewTheme.accentFill
                          : PreviewTheme.controlFill,
                      shape: BoxShape.circle),
                  child: const Padding(
                      padding: EdgeInsets.all(3),
                      child: Icon(CupertinoIcons.check_mark,
                          color: Colors.white, size: 10)),
                ),
              ),
          ]),
        )),
        const SizedBox(height: 4),
        Text('图 ${index + 1}',
            style: TextStyle(
                fontSize: 12,
                color: selected ? PreviewTheme.text : PreviewTheme.secondary,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
        if (info != null)
          Text(info.fileSizeText,
              style: const TextStyle(
                  fontSize: 11,
                  color: PreviewTheme.secondary,
                  fontFeatures: PreviewTheme.numberFeatures)),
      ]),
    );
  }
}
