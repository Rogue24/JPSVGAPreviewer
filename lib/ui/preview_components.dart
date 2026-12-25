import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'preview_theme.dart';
import 'desktop_controls.dart';
export 'preview_motion.dart' show previewTransition;

/// A layered Flutter surface, not native Liquid Glass. No dynamic preview is
/// sampled or blurred, and content is deliberately not clipped by this shell.
class PreviewSurface extends StatelessWidget {
  const PreviewSurface({
    super.key,
    required this.child,
    this.glass = false,
    this.padding = const EdgeInsets.all(PreviewSpacing.panel),
  });

  final Widget child;
  final bool glass;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<NativeUiBridge?>();
    final solid = (appearance?.effectiveReduceTransparency ?? false) ||
        MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: glass ? PreviewTheme.elevated : PreviewTheme.background,
        gradient: glass && !solid
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [PreviewTheme.glassHighlight, PreviewTheme.surface],
              )
            : null,
        borderRadius: BorderRadius.circular(PreviewTheme.panelRadius),
        border: Border.all(
          color: MediaQuery.highContrastOf(context)
              ? PreviewTheme.secondary
              : PreviewTheme.separator,
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class PreviewSectionTitle extends StatelessWidget {
  const PreviewSectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
        if (trailing != null) trailing!,
      ]);
}

class PreviewToggleRow extends StatelessWidget {
  const PreviewToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.tooltip,
    this.icon,
  });
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? tooltip;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(children: [
        if (icon != null) ...[
          ExcludeSemantics(
              child: Icon(icon, size: 15, color: PreviewTheme.secondary)),
          const SizedBox(width: PreviewSpacing.compact),
        ],
        Expanded(
            child: GestureDetector(
          onTap: onChanged == null ? null : () => onChanged!(!value),
          child: Text(label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: onChanged == null
                        ? PreviewTheme.disabled
                        : PreviewTheme.text,
                  )),
        )),
        const SizedBox(width: PreviewSpacing.compact),
        DesktopSwitch(value: value, onChanged: onChanged, label: label),
      ]),
    );
    return tooltip == null ? row : Tooltip(message: tooltip!, child: row);
  }
}

class PreviewMetadata extends StatelessWidget {
  const PreviewMetadata(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SelectableText.rich(TextSpan(
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontFeatures: PreviewTheme.numberFeatures,
            ),
        text: '$label  ',
        children: [
          TextSpan(
              text: value, style: const TextStyle(color: PreviewTheme.text))
        ],
      ));
}

class PreviewEmptyState extends StatelessWidget {
  const PreviewEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = CupertinoIcons.film,
    this.action,
    this.loading = false,
  });
  final String title;
  final String message;
  final IconData icon;
  final Widget? action;
  final bool loading;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(PreviewSpacing.panel),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (loading)
              const CupertinoActivityIndicator(
                  radius: 10, color: PreviewTheme.secondary)
            else
              ExcludeSemantics(
                  child: Icon(icon, size: 32, color: PreviewTheme.secondary)),
            const SizedBox(height: PreviewSpacing.section),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
            if (action != null) ...[
              const SizedBox(height: PreviewSpacing.panel),
              action!
            ],
          ]),
        ),
      );
}

/// Fit both axes, without changing the source pixels or the player's renderer.
Size fitPreviewSize(Size source, Size viewport) {
  if (!source.width.isFinite ||
      !source.height.isFinite ||
      !viewport.width.isFinite ||
      !viewport.height.isFinite ||
      source.width <= 0 ||
      source.height <= 0 ||
      viewport.width <= 0 ||
      viewport.height <= 0) {
    return Size.zero;
  }
  final scale =
      math.min(viewport.width / source.width, viewport.height / source.height);
  return Size(source.width * scale, source.height * scale);
}

/// The player can synchronously reset while a preview widget is being mounted.
/// Keep UI listeners from calling setState during another widget's build. Ticker
/// callbacks in the normal transient phase still update without an extra frame.
class PlaybackBuilder extends StatefulWidget {
  const PlaybackBuilder(
      {super.key, required this.animation, required this.builder});
  final Listenable animation;
  final WidgetBuilder builder;

  @override
  State<PlaybackBuilder> createState() => _PlaybackBuilderState();
}

class _PlaybackBuilderState extends State<PlaybackBuilder> {
  bool _queued = false;

  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant PlaybackBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeListener(_changed);
      widget.animation.addListener(_changed);
    }
  }

  void _changed() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_queued) return;
      _queued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _queued = false;
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.animation.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
