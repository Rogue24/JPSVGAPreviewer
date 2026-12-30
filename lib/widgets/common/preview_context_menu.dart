import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/services/preview_export_service.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';

/// 非模态右键菜单：不抢走播放快捷键，也不吞掉点击外部控件的第一次操作。
class PreviewContextMenu extends StatefulWidget {
  const PreviewContextMenu({
    super.key,
    required this.child,
    required this.label,
    required this.onSave,
    required this.dismissOnChange,
    this.beforeOpen,
  });

  final Widget child;
  final String label;
  final Future<String?> Function() onSave;
  final Listenable dismissOnChange;
  final bool Function()? beforeOpen;

  @override
  State<PreviewContextMenu> createState() => _PreviewContextMenuState();
}

class _PreviewContextMenuState extends State<PreviewContextMenu>
    with WidgetsBindingObserver {
  OverlayEntry? _entry;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    widget.dismissOnChange.addListener(_dismiss);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant PreviewContextMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dismissOnChange != widget.dismissOnChange) {
      oldWidget.dismissOnChange.removeListener(_dismiss);
      widget.dismissOnChange.addListener(_dismiss);
    }
  }

  void _dismiss() {
    final entry = _entry;
    if (entry == null) return;
    _entry = null;
    HardwareKeyboard.instance.removeHandler(_onKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    entry.remove();
    entry.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) _dismiss();
    return false; // 空格等事件继续传给原有快捷键和控件。
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerSignalEvent || event is PointerPanZoomStartEvent) {
      _dismiss();
    }
  }

  @override
  void didChangeMetrics() => _dismiss();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _dismiss();
  }

  void _open(TapDownDetails details) {
    _dismiss();
    if (_saving || !(widget.beforeOpen?.call() ?? true)) return;
    final overlay = Overlay.of(context);
    final box = overlay.context.findRenderObject()! as RenderBox;
    final anchor = box.globalToLocal(details.globalPosition);
    _entry = OverlayEntry(builder: (context) {
      final insets = MediaQuery.paddingOf(context);
      return Positioned.fill(
        child: CustomSingleChildLayout(
          delegate: _MenuPosition(anchor, insets),
          child: TapRegion(
            onTapOutside: (_) => _dismiss(),
            consumeOutsideTaps: false,
            child: Material(
              key: const ValueKey('preview-context-menu'),
              color: AppColors.elevated,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xs),
                child: DesktopButton(
                  icon: Icons.save_alt,
                  label: widget.label,
                  onPressed: _save,
                ),
              ),
            ),
          ),
        ),
      );
    });
    overlay.insert(_entry!);
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  Future<void> _save() async {
    _dismiss();
    if (_saving) return;
    _saving = true;
    try {
      final savedPath = await widget.onSave();
      if (mounted && savedPath != null) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            backgroundColor: AppColors.elevated,
            // 普通模式沿用自动消失，辅助功能导航模式保留操作机会。
            persist: MediaQuery.accessibleNavigationOf(context),
            content:
                Text('已保存 ${path.basename(savedPath)}', style: AppType.body),
            action: SnackBarAction(
              label: '打开位置',
              textColor: AppColors.accentText,
              onPressed: () => _revealFile(savedPath),
            ),
          ),
        );
      }
    } catch (error) {
      _showError('保存失败', error);
    } finally {
      _saving = false;
    }
  }

  Future<void> _revealFile(String savedPath) async {
    try {
      await PreviewExportService.revealFile(savedPath);
    } catch (error) {
      _showError('打开位置失败', error);
    }
  }

  void _showError(String action, Object error) {
    if (!mounted) return;
    final message = error is PlatformException ? error.message : '$error';
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.elevated,
        content: Text('$action：${message ?? '请重试'}', style: AppType.body),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: _open,
        child: widget.child,
      );

  @override
  void dispose() {
    _dismiss();
    widget.dismissOnChange.removeListener(_dismiss);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// 按菜单实际尺寸约束到窗口内，兼容右下角、窄窗口及放大字体。
class _MenuPosition extends SingleChildLayoutDelegate {
  const _MenuPosition(this.anchor, this.insets);
  final Offset anchor;
  final EdgeInsets insets;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.deflate(insets + const EdgeInsets.all(AppSpace.sm)).loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minX = insets.left + AppSpace.sm;
    final minY = insets.top + AppSpace.sm;
    final maxX = size.width - insets.right - AppSpace.sm - childSize.width;
    final maxY = size.height - insets.bottom - AppSpace.sm - childSize.height;
    return Offset(anchor.dx.clamp(minX, maxX), anchor.dy.clamp(minY, maxY));
  }

  @override
  bool shouldRelayout(covariant _MenuPosition oldDelegate) =>
      anchor != oldDelegate.anchor || insets != oldDelegate.insets;
}
