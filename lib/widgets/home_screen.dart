import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/common/display_mode_transition.dart';
import 'package:svga_previewer/widgets/left_side/left_side_screen.dart';
import 'package:svga_previewer/widgets/right_side/right_side_screen.dart';
import 'package:svgaplayer_flutter/player.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenFile});
  final VoidCallback? onOpenFile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final SVGAAnimationController _controller;
  final _previewFocus = FocusNode(debugLabel: '动画预览');
  final _panelButtonFocus = FocusNode(debugLabel: '素材与控制入口');
  final _panelScope = FocusScopeNode(debugLabel: '素材与控制');
  final _panelCloseFocus = FocusNode(debugLabel: '关闭素材面板');
  bool _panelOpen = false;

  @override
  void initState() {
    super.initState();
    _controller = SVGAAnimationController(vsync: this);
  }

  @override
  void dispose() {
    _controller.dispose();
    _previewFocus.dispose();
    _panelButtonFocus.dispose();
    _panelScope.dispose();
    _panelCloseFocus.dispose();
    super.dispose();
  }

  void _togglePlayback() {
    if (_controller.frames == 0 ||
        context.read<SVGAViewModel>().mode == DisplayMode.showBottom) return;
    if (_controller.isAnimating) {
      _controller.stop();
    } else {
      if (_controller.isCompleted) _controller.reset();
      _controller.repeat();
    }
    setState(() {});
  }

  void _setPanelOpen(bool open) {
    setState(() => _panelOpen = open);
    if (open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _panelOpen) _panelCloseFocus.requestFocus();
      });
    } else {
      _panelButtonFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => Selector<SVGAViewModel, DisplayMode>(
        selector: (_, model) => model.mode,
        builder: (_, mode, child) =>
            DisplayModeTransition(mode: mode, child: child!),
        child: _buildLayout(context),
      );

  Widget _buildLayout(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < AppMetrics.compactBreakpoint;
      final sidebarWidth = constraints.maxWidth >= AppMetrics.wideBreakpoint
          ? AppMetrics.wideSidebarWidth
          : AppMetrics.sidebarWidth;
      final inset = compact ? AppSpace.sm : AppSpace.md;
      final sidebarVisible = !compact || _panelOpen;
      final content = Stack(fit: StackFit.expand, children: [
        const Positioned.fill(
            child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.panel, AppColors.window, AppColors.window],
          )),
        )),
        Positioned(
          top: compact ? AppMetrics.toolbarHeight + inset : inset,
          bottom: inset,
          right: inset,
          left: compact ? inset : sidebarWidth + inset * 2,
          child: ExcludeFocus(
            excluding: compact && _panelOpen,
            child: Listener(
              onPointerDown: (_) => _previewFocus.requestFocus(),
              child: FocusTraversalGroup(
                  child: RightSideScreen(
                      controller: _controller, onOpenFile: widget.onOpenFile)),
            ),
          ),
        ),
        if (compact)
          Positioned(
            top: AppSpace.xs,
            left: AppSpace.sm,
            right: AppSpace.sm,
            child: Row(children: [
              DesktopButton(
                focusNode: _panelButtonFocus,
                icon: CupertinoIcons.sidebar_left,
                label: '素材与控制',
                onPressed: () => _setPanelOpen(!_panelOpen),
              ),
            ]),
          ),
        if (compact && _panelOpen)
          Positioned.fill(
            child: ModalBarrier(
              dismissible: true,
              onDismiss: () => _setPanelOpen(false),
              color: AppColors.scrim,
              semanticsLabel: '关闭素材与控制面板',
            ),
          ),
        // 预览组件和控制器始终在同一位置；缩放窗口不会重新解析并重播。
        Positioned(
          top: inset,
          bottom: inset,
          left: inset,
          width: sidebarWidth,
          child: Offstage(
            offstage: !sidebarVisible,
            child: ExcludeFocus(
              excluding: !sidebarVisible,
              child: FocusScope(
                node: _panelScope,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): () {
                      if (compact && _panelOpen) _setPanelOpen(false);
                    },
                  },
                  child: PanelSurface(
                      child: Column(children: [
                    if (compact)
                      Padding(
                        padding: const EdgeInsets.all(AppSpace.xs),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: DesktopButton(
                            focusNode: _panelCloseFocus,
                            icon: CupertinoIcons.xmark,
                            label: '关闭面板',
                            iconOnly: true,
                            onPressed: () => _setPanelOpen(false),
                          ),
                        ),
                      ),
                    Expanded(
                      child: LeftSideScreen(
                        controller: _controller,
                        onBackgroundSelected: _previewFocus.requestFocus,
                      ),
                    ),
                  ])),
                ),
              ),
            ),
          ),
        ),
        Selector<SVGAViewModel, bool>(
          selector: (_, model) => model.isDragging,
          builder: (_, dragging, __) => dragging
              ? const Positioned.fill(
                  child: IgnorePointer(
                      child: ColoredBox(
                    color: AppColors.scrim,
                    child: Center(
                        child: GlassSurface(
                            child: Padding(
                      padding: EdgeInsets.all(AppSpace.xl),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(CupertinoIcons.tray_arrow_down,
                            color: AppColors.accentText, size: AppSpace.xxl),
                        SizedBox(height: AppSpace.md),
                        Text('释放以打开 SVGA 文件', style: AppType.title),
                        SizedBox(height: AppSpace.xs),
                        Text('预览动画与全部图片素材', style: AppType.label),
                      ]),
                    ))),
                  )),
                )
              : const SizedBox.shrink(),
        ),
      ]);
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): _togglePlayback,
          if (compact && _panelOpen)
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                _setPanelOpen(false),
        },
        child: Focus(
          focusNode: _previewFocus,
          autofocus: true,
          // 控件聚焦时沿用标准按钮激活；页面自身聚焦时空格才控制播放。
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            },
            child: FocusTraversalGroup(
              policy: WidgetOrderTraversalPolicy(),
              child: content,
            ),
          ),
        ),
      );
    });
  }
}
