import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/common/native_control.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

class SVGAControlBar extends StatelessWidget {
  const SVGAControlBar(
      {super.key, required this.viewModel, required this.controller});
  final SVGAViewModel viewModel;
  final SVGAAnimationController controller;
  static const _fallbackFramesPerSecond = 20;
  static const _infoTextStyle = TextStyle(
    fontSize: 11,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  String get _currentTimeText {
    final fps = controller.videoItem?.params.fps ?? 0;
    final effectiveFps = fps > 0 ? fps : _fallbackFramesPerSecond;
    // 保留原有语义：用进度计算时间，起点为零，终点为完整时长。
    final seconds = controller.value * controller.frames / effectiveFps;
    return '${seconds.toStringAsFixed(2)}s';
  }

  Widget _infoLine(String label, String value, Color color) {
    return Text.rich(TextSpan(
      text: '$label: ',
      style: _infoTextStyle.copyWith(color: AppColors.secondary),
      children: [
        TextSpan(
          text: value,
          style: _infoTextStyle.copyWith(
              fontWeight: FontWeight.w600, color: color),
        )
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
            child: AnimatedBuilder(
          animation: controller,
          builder: (_, __) {
            final frame =
                controller.frames > 0 ? controller.currentFrame + 1 : 0;
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoLine('当前帧', '$frame / ${controller.frames}',
                      AppColors.frameValue),
                  const SizedBox(height: AppSpace.xs),
                  _infoLine('当前时间', _currentTimeText, AppColors.timeValue),
                ]);
          },
        )),
        const SizedBox(width: AppSpace.sm),
        _PlayButton(controller: controller),
      ]),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackShape: const _EdgeAlignedSliderTrackShape(),
        ),
        child: AnimatedBuilder(
          animation: controller,
          builder: (_, __) => Slider(
            min: 0,
            max: 1,
            value: controller.value,
            semanticFormatterCallback: (_) =>
                '当前时间 $_currentTimeText，${(controller.value * 100).round()}%',
            onChanged: controller.frames > 0
                ? (value) {
                    if (controller.isAnimating) controller.stop();
                    controller.value = value;
                  }
                : null,
          ),
        ),
      ),
      const ControlDivider(),
      DesktopToggle(
        label: '允许绘制溢出',
        value: viewModel.allowDrawingOverflow,
        onChanged: viewModel.setAllowDrawingOverflow,
      ),
    ]);
  }
}

class _PlayButton extends StatefulWidget {
  const _PlayButton({required this.controller});
  final SVGAAnimationController controller;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (_, __) {
        final playing = widget.controller.isAnimating;
        final label = playing ? '暂停' : '播放';
        final VoidCallback? activate = widget.controller.frames == 0
            ? null
            : () {
                if (widget.controller.isAnimating) {
                  widget.controller.stop();
                } else {
                  if (widget.controller.isCompleted) widget.controller.reset();
                  widget.controller.repeat();
                }
                setState(() {});
              };
        return NativeControl(
          kind: NativeControlKind.play,
          label: label,
          value: playing,
          onChanged: activate == null ? null : (_) => activate(),
          size: const Size(AppMetrics.controlHeight, AppMetrics.controlHeight),
          fallback: IconButton(
            tooltip: label,
            style: desktopButtonStyle(prominent: true).copyWith(
              shape: const WidgetStatePropertyAll(CircleBorder()),
            ),
            onPressed: activate,
            icon: Icon(
                playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill),
            iconSize: AppMetrics.iconSize,
          ),
        );
      },
    );
  }
}

/// 只调整轨道与交互坐标的布局，不通过负边距放大滑块。
/// 两端与控制区内容边缘对齐，圆形 thumb/overlay 仍保留原有尺寸。
class _EdgeAlignedSliderTrackShape extends RoundedRectSliderTrackShape {
  const _EdgeAlignedSliderTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final height = sliderTheme.trackHeight ?? 0;
    return Rect.fromLTWH(
      offset.dx,
      // 只在原占位内下移轨道和滑块，控制区高度、左右命中位置不变。
      offset.dy +
          (parentBox.size.height - height) / 2 +
          AppMetrics.progressTrackOffset,
      parentBox.size.width,
      height,
    );
  }
}
