import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'preview_motion.dart';
import 'preview_theme.dart';

/// Keyboard, pointer and accessibility behaviour shared by the desktop controls.
/// There is deliberately no Material ink, scale animation or touch-sized chrome.
class DesktopControl extends StatefulWidget {
  const DesktopControl({
    super.key,
    required this.builder,
    required this.onPressed,
    this.label,
    this.tooltip,
    this.selected,
    this.toggled,
    this.button = true,
    this.canRequestFocus = true,
  });

  final Widget Function(BuildContext, bool hovered, bool pressed, bool focused)
      builder;
  final VoidCallback? onPressed;
  final String? label;
  final String? tooltip;
  final bool? selected;
  final bool? toggled;
  final bool button;
  final bool canRequestFocus;

  @override
  State<DesktopControl> createState() => _DesktopControlState();
}

class _DesktopControlState extends State<DesktopControl> {
  late final _focus = FocusNode(canRequestFocus: widget.canRequestFocus);

  @override
  void didUpdateWidget(covariant DesktopControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    _focus.canRequestFocus = widget.canRequestFocus;
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  bool _hasFocus = false;
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final control = Semantics(
      button: widget.button,
      focusable: enabled && widget.canRequestFocus,
      focused: _hasFocus,
      enabled: enabled,
      selected: widget.selected,
      toggled: widget.toggled,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: widget.label != null,
      child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          descendantsAreFocusable: widget.canRequestFocus,
          onKeyEvent: (_, event) {
            // Rejected repeats must not fall through to WidgetsApp's default
            // ActivateIntent mapping and execute the same operation a second time.
            if (event is KeyRepeatEvent &&
                (event.logicalKey == LogicalKeyboardKey.space ||
                    event.logicalKey == LogicalKeyboardKey.enter) &&
                !HardwareKeyboard.instance.isMetaPressed &&
                !HardwareKeyboard.instance.isControlPressed &&
                !HardwareKeyboard.instance.isAltPressed &&
                !HardwareKeyboard.instance.isShiftPressed) {
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: MouseRegion(
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: FocusableActionDetector(
                enabled: enabled,
                descendantsAreFocusable: false,
                focusNode: _focus,
                mouseCursor: enabled
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.basic,
                onFocusChange: (value) => setState(() => _hasFocus = value),
                onShowFocusHighlight: (v) => setState(() => _focused = v),
                shortcuts: const {
                  SingleActivator(LogicalKeyboardKey.space,
                      includeRepeats: false): ActivateIntent(),
                  SingleActivator(LogicalKeyboardKey.enter,
                      includeRepeats: false): ActivateIntent(),
                },
                actions: {
                  ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
                    widget.onPressed?.call();
                    return null;
                  }),
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: enabled
                      ? () {
                          if (widget.canRequestFocus) _focus.requestFocus();
                          widget.onPressed!();
                        }
                      : null,
                  onTapDown:
                      enabled ? (_) => setState(() => _pressed = true) : null,
                  onTapUp:
                      enabled ? (_) => setState(() => _pressed = false) : null,
                  onTapCancel: () => setState(() => _pressed = false),
                  child: widget.builder(context, enabled && _hovered,
                      enabled && _pressed, enabled && _focused),
                ),
              ))),
    );
    return widget.tooltip == null
        ? control
        : Tooltip(message: widget.tooltip!, child: control);
  }
}

/// A small neutral, bevelled macOS-style toolbar/transport button.
/// The only coloured button variant is reserved for the empty-state default action.
class DesktopButton extends StatelessWidget {
  const DesktopButton({
    super.key,
    required this.onPressed,
    this.label,
    this.icon,
    this.tooltip,
    this.primary = false,
    this.quiet = false,
    this.width,
  });

  final VoidCallback? onPressed;
  final String? label;
  final IconData? icon;
  final String? tooltip;
  final bool primary;
  final bool quiet;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final solid = context.select<NativeUiBridge?, bool>(
            (a) => a?.effectiveReduceTransparency ?? false) ||
        MediaQuery.highContrastOf(context);
    final active =
        context.select<NativeUiBridge?, bool>((a) => a?.windowActive ?? true);
    final enabled = onPressed != null;
    return DesktopControl(
      label: label ?? tooltip,
      tooltip: tooltip,
      onPressed: onPressed,
      builder: (context, hovered, pressed, focused) {
        final tint = primary && active;
        return AnimatedContainer(
          duration: previewTransition(context),
          width: width,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          padding: EdgeInsets.symmetric(
              horizontal: label == null ? 7 : 12, vertical: 6),
          decoration: BoxDecoration(
            color: quiet && !hovered && !pressed
                ? Colors.transparent
                : (tint ? PreviewTheme.accentFill : PreviewTheme.controlFill),
            gradient: solid || (quiet && !hovered && !pressed)
                ? null
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: tint
                        ? [
                            PreviewTheme.accentButtonHighlight,
                            PreviewTheme.accentFill
                          ]
                        : pressed
                            ? [PreviewTheme.surface, PreviewTheme.controlFill]
                            : [
                                hovered
                                    ? PreviewTheme.controlHover
                                    : PreviewTheme.controlHighlight,
                                PreviewTheme.controlFill,
                              ],
                  ),
            borderRadius: BorderRadius.circular(PreviewTheme.controlRadius),
            border: Border.all(
              color: focused
                  ? PreviewTheme.focus
                  : quiet && !hovered && !pressed
                      ? Colors.transparent
                      : PreviewTheme.controlBorder,
              width: 1,
            ),
            boxShadow: quiet || pressed || solid
                ? null
                : const [
                    BoxShadow(
                        color: Color(0x30000000),
                        offset: Offset(0, 1),
                        blurRadius: 2)
                  ],
          ),
          child: IconTheme(
            data: IconThemeData(
                size: 16,
                color: enabled ? PreviewTheme.text : PreviewTheme.disabled),
            child: DefaultTextStyle(
              style: TextStyle(
                fontFamily: PreviewTheme.systemFont,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: enabled ? PreviewTheme.text : PreviewTheme.disabled,
              ),
              child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) Icon(icon),
                    if (icon != null && label != null) const SizedBox(width: 6),
                    if (label != null) Text(label!),
                  ]),
            ),
          ),
        );
      },
    );
  }
}

/// The switch is 30×18 inside a 36×32 hit target, not an iOS-sized switch.
class DesktopSwitch extends StatelessWidget {
  const DesktopSwitch(
      {super.key,
      required this.value,
      required this.onChanged,
      required this.label});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  @override
  Widget build(BuildContext context) => DesktopControl(
        label: label,
        button: false,
        toggled: value,
        onPressed: onChanged == null ? null : () => onChanged!(!value),
        builder: (context, hovered, pressed, focused) => Container(
          width: 36,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PreviewTheme.controlRadius),
            border: focused
                ? Border.all(color: PreviewTheme.focus, width: 2)
                : null,
          ),
          child: AnimatedContainer(
            duration: previewTransition(context),
            width: 30,
            height: 18,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: value && onChanged != null
                  ? PreviewTheme.accentFill
                  : (hovered
                      ? PreviewTheme.controlHover
                      : PreviewTheme.controlFill),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                  color: value && onChanged != null
                      ? PreviewTheme.accentLight
                      : PreviewTheme.controlBorder),
            ),
            child: AnimatedAlign(
              duration: previewTransition(context),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: onChanged == null
                      ? PreviewTheme.disabled
                      : PreviewTheme.text,
                  shape: BoxShape.circle,
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 1,
                        offset: Offset(0, 1))
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Flutter-painted chrome. This is intentionally not described as native glass.
/// It never reads, blurs or tints pixels from the animated canvas.
class DesktopChrome extends StatelessWidget {
  const DesktopChrome(
      {super.key,
      required this.child,
      this.sidebar = false,
      this.padding = EdgeInsets.zero});
  final Widget child;
  final bool sidebar;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final solid = context.select<NativeUiBridge?, bool>(
            (a) => a?.effectiveReduceTransparency ?? false) ||
        MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PreviewTheme.surface,
        gradient: solid
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: sidebar
                    ? [PreviewTheme.sidebarHighlight, PreviewTheme.sidebar]
                    : [PreviewTheme.glassHighlight, PreviewTheme.surface],
              ),
        border: Border(
          top: BorderSide(
              color:
                  solid ? PreviewTheme.separator : PreviewTheme.edgeHighlight),
          bottom: const BorderSide(color: PreviewTheme.chromeEdge),
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
