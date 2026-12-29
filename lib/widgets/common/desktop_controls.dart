import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'native_control.dart';
import 'native_glass_surface.dart';

ButtonStyle desktopButtonStyle(
    {bool selected = false, bool prominent = false}) {
  return ButtonStyle(
    minimumSize: WidgetStateProperty.all(
        const Size(AppMetrics.controlHeight, AppMetrics.controlHeight)),
    padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: AppSpace.sm)),
    shape: WidgetStateProperty.all(RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
    )),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return AppColors.muted;
      return prominent
          ? AppColors.onAccent
          : (selected ? AppColors.accentText : AppColors.text);
    }),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return AppColors.panel;
      if (states.contains(WidgetState.pressed)) {
        return prominent
            ? AppColors.accentPressed
            : (selected ? AppColors.selectionPressed : AppColors.control);
      }
      if (states.contains(WidgetState.hovered)) {
        return prominent
            ? AppColors.accentHover
            : (selected ? AppColors.selectionHover : AppColors.elevated);
      }
      if (prominent) return AppColors.accentFill;
      return selected ? AppColors.selection : Colors.transparent;
    }),
    side: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.focused)) {
        return const BorderSide(color: AppColors.accent, width: 2);
      }
      return BorderSide(
          color: selected || prominent ? AppColors.accent : Colors.transparent);
    }),
    overlayColor: WidgetStateProperty.all(AppColors.hover),
    animationDuration: AppMetrics.motion,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.compact,
  );
}

class DesktopButton extends StatelessWidget {
  const DesktopButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.iconOnly = false,
    this.selected = false,
    this.prominent = false,
    this.focusNode,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool iconOnly;
  final bool selected;
  final bool prominent;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final button = TextButton(
      focusNode: focusNode,
      onPressed: onPressed,
      style: desktopButtonStyle(selected: selected, prominent: prominent),
      child: iconOnly
          ? Icon(icon, size: AppMetrics.iconSize, semanticLabel: label)
          : Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: AppMetrics.iconSize),
              const SizedBox(width: AppSpace.sm),
              Flexible(
                  child: Text(label,
                      style: AppType.label.copyWith(
                          color: onPressed == null
                              ? AppColors.muted
                              : (prominent
                                  ? AppColors.onAccent
                                  : (selected
                                      ? AppColors.accentText
                                      : AppColors.text))))),
            ]),
    );
    return Tooltip(message: tooltip ?? label, child: button);
  }
}

/// 紧凑桌面开关：复用标准按钮的键盘/焦点行为，提供明确的 toggled 语义。
class DesktopToggle extends StatelessWidget {
  const DesktopToggle(
      {super.key,
      required this.label,
      required this.value,
      required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (NativeGlassScope.enabledOf(context)) {
      return SizedBox(
        height: AppMetrics.controlHeight,
        child: Row(children: [
          Expanded(
            child: ExcludeSemantics(
              child: MouseRegion(
                cursor: onChanged == null
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onChanged == null ? null : () => onChanged!(!value),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(label,
                        style: AppType.body.copyWith(
                            color: onChanged == null
                                ? AppColors.muted
                                : AppColors.text)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          NativeControl(
            kind: NativeControlKind.toggle,
            label: label,
            value: value,
            onChanged: onChanged,
            size: const Size(
                AppMetrics.nativeToggleWidth, AppMetrics.nativeToggleHeight),
            fallback: Semantics(
              label: label,
              toggled: value,
              child: TextButton(
                onPressed: onChanged == null ? null : () => onChanged!(!value),
                style: desktopButtonStyle().copyWith(
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                ),
                child: _indicator(context),
              ),
            ),
          ),
        ]),
      );
    }
    return _flutterToggle(context);
  }

  Widget _flutterToggle(BuildContext context) {
    return MergeSemantics(
        child: Semantics(
      toggled: value,
      child: TextButton(
        onPressed: onChanged == null ? null : () => onChanged!(!value),
        style: desktopButtonStyle().copyWith(
          padding: WidgetStateProperty.all(EdgeInsets.zero),
        ),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: AppType.body.copyWith(
                      color: onChanged == null
                          ? AppColors.muted
                          : AppColors.text))),
          const SizedBox(width: AppSpace.sm),
          _indicator(context),
        ]),
      ),
    ));
  }

  Widget _indicator(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMetrics.motion;
    return AnimatedContainer(
      duration: motion,
      width: AppMetrics.toggleWidth,
      height: AppMetrics.toggleHeight,
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: value && onChanged != null
            ? AppColors.accentFill
            : AppColors.control,
        borderRadius: BorderRadius.circular(AppMetrics.toggleHeight / 2),
        border: Border.all(
            color: MediaQuery.highContrastOf(context)
                ? AppColors.secondary
                : (value && onChanged != null
                    ? AppColors.accent
                    : AppColors.controlOutline)),
      ),
      child: AnimatedAlign(
        duration: motion,
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: AppMetrics.toggleThumb,
          height: AppMetrics.toggleThumb,
          decoration: BoxDecoration(
            color: onChanged == null ? AppColors.muted : AppColors.text,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// 预览设置组之间共用的分隔线，避免局部间距和颜色漂移。
class ControlDivider extends StatelessWidget {
  const ControlDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context) ||
        NativeGlassScope.of(context).increaseContrast;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Divider(
        height: 1,
        thickness: highContrast ? 1 : AppMetrics.controlDividerThickness,
        color: highContrast ? AppColors.secondary : AppColors.controlSeparator,
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.label, {super.key, this.trailing});
  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(children: [
        Expanded(child: Text(label, style: AppType.label)),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

const previewIcons = (
  all: CupertinoIcons.square_split_1x2,
  animation: CupertinoIcons.play_rectangle,
  image: CupertinoIcons.photo,
);
