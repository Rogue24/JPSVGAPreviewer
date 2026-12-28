import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

/// 只协调排版呈现，不持有播放器，也不改变模式的持久化行为。
/// 所有通道共用一个时钟；重新定向时继承当前位置和速度。
class DisplayModeTransition extends StatefulWidget {
  const DisplayModeTransition(
      {super.key, required this.mode, required this.child});

  final DisplayMode mode;
  final Widget child;

  static DisplayModeMotion? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DisplayModeScope>()?.motion;

  @override
  State<DisplayModeTransition> createState() => _DisplayModeTransitionState();
}

class _DisplayModeTransitionState extends State<DisplayModeTransition>
    with SingleTickerProviderStateMixin {
  late final DisplayModeMotion _motion;
  late final Ticker _ticker;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _motion = DisplayModeMotion._(widget.mode);
    _ticker = createTicker((elapsed) {
      if (!_motion._advance(elapsed)) _ticker.stop();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _ticker.stop();
      _motion._finish();
    }
  }

  @override
  void didUpdateWidget(covariant DisplayModeTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode == widget.mode) return;
    _ticker.stop();
    _motion._retarget(widget.mode);
    if (_reduceMotion) {
      _motion._finish();
    } else {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _DisplayModeScope(motion: _motion, child: widget.child);
}

// Scope 只传递时钟，不逐帧重建整页；各动画边界单独监听 motion。
class _DisplayModeScope extends InheritedWidget {
  const _DisplayModeScope({required this.motion, required super.child});
  final DisplayModeMotion motion;

  @override
  bool updateShouldNotify(_DisplayModeScope oldWidget) =>
      oldWidget.motion != motion;
}

@immutable
class PreviewPanelMotion {
  const PreviewPanelMotion(this.extent, this.gap, this.offset, this.opacity);
  final double extent;
  final double gap;
  final double offset;
  final double opacity;

  List<double> get _channels => [extent, gap, offset, opacity];

  PreviewPanelMotion _leaving(double direction) =>
      PreviewPanelMotion(extent, gap, direction * AppMotion.panelTravel, 0);
}

@immutable
class DisplayModeMotionData {
  const DisplayModeMotionData(
      this.animation, this.image, this.controls, this.selection);

  factory DisplayModeMotionData.forMode(DisplayMode mode) {
    final split = mode == DisplayMode.showAll;
    final extent = split ? 0.5 : 1.0;
    final gap = split ? 1.0 : 0.0;
    return DisplayModeMotionData(
      PreviewPanelMotion(
          extent, gap, 0, mode != DisplayMode.showBottom ? 1 : 0),
      PreviewPanelMotion(extent, gap, 0, mode != DisplayMode.showTop ? 1 : 0),
      mode != DisplayMode.showBottom ? 1 : 0,
      mode.index.toDouble(),
    );
  }

  factory DisplayModeMotionData._fromChannels(List<double> values) =>
      DisplayModeMotionData(
        PreviewPanelMotion(values[0], values[1], values[2], values[3]),
        PreviewPanelMotion(values[4], values[5], values[6], values[7]),
        values[8],
        values[9],
      );

  final PreviewPanelMotion animation;
  final PreviewPanelMotion image;
  final double controls;
  final double selection;

  List<double> get _channels =>
      [...animation._channels, ...image._channels, controls, selection];
}

class DisplayModeMotion extends ChangeNotifier {
  DisplayModeMotion._(this.mode)
      : value = DisplayModeMotionData.forMode(mode),
        _target = DisplayModeMotionData.forMode(mode);

  DisplayMode mode;
  DisplayModeMotionData value;
  DisplayModeMotionData _target;
  List<SpringSimulation>? _springs;
  double _seconds = 0;

  bool get isAnimating => _springs != null;

  void _retarget(DisplayMode next) {
    final target = DisplayModeMotionData.forMode(next);
    final start = value._channels;
    final velocity = _springs?.map((spring) => spring.dx(_seconds)).toList() ??
        List<double>.filled(start.length, 0);

    // 已退场的面板从目标尺寸附近出现，不在不可见时挤压内部内容。
    // 尚未退完的面板则保留当前几何和速度，连续点击也不会跳位。
    void preparePanel(int index, PreviewPanelMotion panel, double direction) {
      if (start[index + 3] == 0 && panel.opacity == 1) {
        start[index] = panel.extent;
        start[index + 1] = panel.gap;
        start[index + 2] = direction * AppMotion.panelTravel;
        for (var channel = index; channel < index + 4; channel++) {
          velocity[channel] = 0;
        }
      }
    }

    preparePanel(0, target.animation, -1);
    preparePanel(4, target.image, 1);
    final current = DisplayModeMotionData._fromChannels(start);
    _target = DisplayModeMotionData(
      target.animation.opacity == 0
          ? current.animation._leaving(-1)
          : target.animation,
      target.image.opacity == 0 ? current.image._leaving(1) : target.image,
      target.controls,
      target.selection,
    );
    final end = _target._channels;
    _springs = List.generate(
        start.length,
        (index) => SpringSimulation(
              index == 3 || index == 7
                  ? AppMotion.fadeSpring
                  : AppMotion.layoutSpring,
              start[index],
              end[index],
              velocity[index],
              tolerance: AppMotion.settleTolerance,
            ));
    value = current;
    mode = next;
    _seconds = 0;
    notifyListeners();
  }

  bool _advance(Duration elapsed) {
    final springs = _springs;
    if (springs == null) return false;
    _seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    if (springs.every((spring) => spring.isDone(_seconds))) {
      _finish();
      return false;
    }
    value = DisplayModeMotionData._fromChannels(
        springs.map((spring) => spring.x(_seconds)).toList());
    notifyListeners();
    return true;
  }

  void _finish() {
    if (_springs == null) return;
    value = _target;
    _springs = null;
    notifyListeners();
  }
}

/// 播放区按自然高度收展；底部排版按钮保持锚定，素材列表同步让出空间。
class ModeControlsReveal extends StatelessWidget {
  const ModeControlsReveal({
    super.key,
    required this.visible,
    required this.child,
    this.horizontalClipOutset = 0,
  }) : assert(horizontalClipOutset >= 0);

  final bool visible;
  final Widget child;

  /// 借用外层已有的水平留白容纳绘制溢出，不改变布局和上下收展范围。
  final double horizontalClipOutset;

  @override
  Widget build(BuildContext context) {
    final motion = DisplayModeTransition.maybeOf(context);
    if (motion == null) return visible ? child : const SizedBox.shrink();
    return AnimatedBuilder(
      animation: motion,
      child: child,
      builder: (_, child) {
        final amount = motion.value.controls.clamp(0.0, 1.0);
        return ClipRect(
          clipper: _ControlsRevealClipper(horizontalClipOutset),
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: amount,
            child: Offstage(
              offstage: amount == 0,
              child: ExcludeSemantics(
                excluding: !visible,
                child: ExcludeFocus(
                  excluding: !visible,
                  child: IgnorePointer(
                    ignoring: !visible,
                    child: Opacity(opacity: amount, child: child),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 只扩展左右绘制边界；退场内容仍按收展后的高度裁剪。
class _ControlsRevealClipper extends CustomClipper<Rect> {
  const _ControlsRevealClipper(this.horizontalOutset);

  final double horizontalOutset;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
      -horizontalOutset, 0, size.width + horizontalOutset, size.height);

  @override
  bool shouldReclip(_ControlsRevealClipper oldClipper) =>
      horizontalOutset != oldClipper.horizontalOutset;
}
