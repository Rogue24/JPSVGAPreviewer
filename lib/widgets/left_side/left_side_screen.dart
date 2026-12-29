import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/common/display_mode_transition.dart';
import 'package:svga_previewer/widgets/common/scroll_edge_fade.dart';
import 'package:svga_previewer/widgets/left_side/background_color_bar.dart';
import 'package:svga_previewer/widgets/left_side/display_mode_bar.dart';
import 'package:svga_previewer/widgets/left_side/frames_list.dart';
import 'package:svga_previewer/widgets/left_side/svga_control_bar.dart';
import 'package:svga_previewer/widgets/left_side/toggle_border_bar.dart';
import 'package:svgaplayer_flutter/player.dart';

class LeftSideScreen extends StatelessWidget {
  const LeftSideScreen(
      {super.key, required this.controller, this.onBackgroundSelected});
  final SVGAAnimationController controller;
  final VoidCallback? onBackgroundSelected;

  @override
  Widget build(BuildContext context) {
    return Consumer<SVGAViewModel>(builder: (context, model, _) {
      final resources = model.frames.isEmpty
          ? EmptyPreview(
              icon: CupertinoIcons.square_grid_2x2,
              title: model.svgaFile == null ? '图片素材' : '暂无图片素材',
              detail: model.svgaFile == null
                  ? '打开或拖入 SVGA 文件\n查看其中的图片资源'
                  : '该文件未包含图片资源',
            )
          : FramesList(viewModel: model);
      final resourceViewport = _ResourceViewport(
        key: const ValueKey('resource-viewport'),
        enabled: model.frames.isNotEmpty,
        child: resources,
      );
      final controls = Padding(
        // 列表在自己的区域内淡出，控制面板位置和整体高度保持不变。
        padding:
            const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
        child: GlassSurface(
            child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (model.svgaFile != null)
              ModeControlsReveal(
                key: const ValueKey('playback-controls-reveal'),
                visible: model.mode != DisplayMode.showBottom,
                // 两端滑块和光晕可以画入面板已有的内边距。
                horizontalClipOutset: AppSpace.md,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SVGAControlBar(viewModel: model, controller: controller),
                  const ControlDivider(),
                ]),
              ),
            ToggleBorderBar(viewModel: model),
            const ControlDivider(),
            BackgroundColorBar(
                viewModel: model, onBackgroundSelected: onBackgroundSelected),
            const ControlDivider(),
            DisplayModeBar(viewModel: model, controller: controller),
          ]),
        )),
      );
      return Column(children: [
        Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(children: [
            const Icon(CupertinoIcons.square_grid_2x2,
                size: AppMetrics.iconSize, color: AppColors.secondary),
            const SizedBox(width: AppSpace.sm),
            const Expanded(child: Text('图片素材', style: AppType.label)),
            Text('${model.frames.length}',
                style: AppType.number.copyWith(color: AppColors.muted)),
          ]),
        ),
        Expanded(child: LayoutBuilder(builder: (context, constraints) {
          // 矮窗口整体可滚动；正常窗口将空间优先留给素材，控制区固定在下方。
          final textScale =
              MediaQuery.textScalerOf(context).scale(AppType.body.fontSize!) /
                  AppType.body.fontSize!;
          if (constraints.maxHeight <
              AppMetrics.shortSidebarHeight * textScale) {
            return SingleChildScrollView(
                child: Column(children: [
              SizedBox(
                  height: AppMetrics.shortGridHeight, child: resourceViewport),
              controls,
            ]));
          }
          return Column(
              children: [Expanded(child: resourceViewport), controls]);
        })),
      ]);
    });
  }
}

/// 根据实际滚动余量淡出上下边缘，不向透明面板叠加实体色条。
class _ResourceViewport extends StatefulWidget {
  const _ResourceViewport(
      {super.key, required this.child, required this.enabled});
  final Widget child;
  final bool enabled;

  @override
  State<_ResourceViewport> createState() => _ResourceViewportState();
}

class _ResourceViewportState extends State<_ResourceViewport> {
  final _edges =
      ValueNotifier<({bool top, bool bottom})>((top: false, bottom: false));

  ({bool top, bool bottom}) _pendingEdges = (top: false, bottom: false);
  bool _edgeUpdateScheduled = false;

  void _setEdges(({bool top, bool bottom}) next) {
    _pendingEdges = next;
    void commit() {
      if (mounted && _edges.value != _pendingEdges) {
        _edges.value = _pendingEdges;
      }
    }

    // 窗口缩放导致滚动位置校正时，通知可能在布局中到达。
    // 只延后装饰层更新，合并同帧通知，不在布局期间触发重建。
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_edgeUpdateScheduled) return;
      _edgeUpdateScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _edgeUpdateScheduled = false;
        commit();
      });
    } else {
      commit();
    }
  }

  void _updateEdges(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    _setEdges((
      top: widget.enabled && metrics.extentBefore > 0,
      bottom: widget.enabled && metrics.extentAfter > 0,
    ));
  }

  @override
  void didUpdateWidget(covariant _ResourceViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _setEdges((top: false, bottom: false));
    }
  }

  @override
  void dispose() {
    _edges.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<({bool top, bool bottom})>(
      valueListenable: _edges,
      builder: (_, edges, child) => ScrollEdgeFade(
        fadeTop: widget.enabled && edges.top,
        fadeBottom: widget.enabled && edges.bottom,
        child: child!,
      ),
      // 只刷新透明度蒙版，保留列表子树和滚动状态。
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) _updateEdges(notification.metrics);
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth == 0) _updateEdges(notification.metrics);
            return false;
          },
          child: widget.child,
        ),
      ),
    );
  }
}
