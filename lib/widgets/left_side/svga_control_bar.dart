import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:svga_previewer/ui/playback_actions.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

class SVGAControlBar extends StatelessWidget {
  const SVGAControlBar({
    super.key,
    required this.viewModel,
    required this.controller,
    this.enabled = true,
    this.onTogglePlayback,
  });

  final SVGAViewModel viewModel;
  final SVGAAnimationController controller;
  final bool enabled;
  final VoidCallback? onTogglePlayback;

  bool get _ready => enabled && !viewModel.isLoading && controller.frames > 0;
  int get _effectiveFps {
    final fps = controller.videoItem?.params.fps ?? 0;
    return fps > 0 ? fps : 20;
  }

  String get _currentTimeText => _ready
      ? '${(controller.value * controller.frames / _effectiveFps).toStringAsFixed(2)}s'
      : '0.00s';

  Widget _infoLine(
          BuildContext context, String label, String value, Color color) =>
      Text.rich(TextSpan(
        text: '$label: ',
        style: PreviewTheme.controlTextStyle.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        children: [
          TextSpan(
            text: value,
            style: PreviewTheme.controlTextStyle
                .copyWith(color: color, fontWeight: FontWeight.w600),
          )
        ],
      ));

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(
                child: PlaybackBuilder(
                    animation: controller,
                    builder: (context) {
                      final frames = _ready ? controller.frames : 0;
                      final frame = _ready ? controller.currentFrame + 1 : 0;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoLine(context, '当前帧', '$frame / $frames',
                              PreviewTheme.frameValue),
                          const SizedBox(height: PreviewSpacing.micro),
                          _infoLine(context, '当前时间', _currentTimeText,
                              PreviewTheme.timeValue),
                        ],
                      );
                    })),
            const SizedBox(width: PreviewSpacing.compact),
            _PlayButton(
                controller: controller,
                enabled: enabled && !viewModel.isLoading,
                onToggle: onTogglePlayback),
          ]),
          const SizedBox(height: PreviewSpacing.compact),
          PlaybackBuilder(
              animation: controller,
              builder: (context) => Semantics(
                    label: '播放进度',
                    child: SliderTheme(
                        data: Theme.of(context).sliderTheme.copyWith(
                              trackHeight: 3,
                              thumbColor: PreviewTheme.text,
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6, elevation: 1),
                              overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 0),
                              trackShape: const RectangularSliderTrackShape(),
                            ),
                        child: Slider(
                          min: 0,
                          max: 1,
                          value: _ready ? controller.value : 0,
                          activeColor: PreviewTheme.accentLight,
                          thumbColor: PreviewTheme.text,
                          semanticFormatterCallback: (value) =>
                              '${(value * controller.frames / _effectiveFps).toStringAsFixed(2)} 秒',
                          onChanged: _ready
                              ? (value) {
                                  if (controller.isAnimating) controller.stop();
                                  controller.value = value;
                                }
                              : null,
                        )),
                  )),
        ],
      );
}

class _PlayButton extends StatefulWidget {
  const _PlayButton(
      {required this.controller, required this.enabled, this.onToggle});
  final SVGAAnimationController controller;
  final bool enabled;
  final VoidCallback? onToggle;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  @override
  Widget build(BuildContext context) => PlaybackBuilder(
        animation: widget.controller,
        builder: (context) => DesktopButton(
          tooltip: widget.controller.isAnimating ? '暂停' : '播放',
          width: 36,
          onPressed: widget.enabled && widget.controller.frames > 0
              ? () {
                  if (widget.onToggle != null) {
                    widget.onToggle!();
                  } else {
                    togglePreviewPlayback(widget.controller);
                  }
                  setState(() {});
                }
              : null,
          icon: widget.controller.isAnimating
              ? CupertinoIcons.pause_fill
              : CupertinoIcons.play_fill,
        ),
      );
}
