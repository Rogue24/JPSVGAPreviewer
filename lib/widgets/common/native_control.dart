import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'native_glass_surface.dart';

enum NativeControlKind { play, toggle }

/// 只有支持的系统创建真正的 AppKit 控件，业务值仍由 Flutter 持有。
class NativeControl extends StatelessWidget {
  const NativeControl({
    super.key,
    required this.kind,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.size,
    required this.fallback,
  });

  final NativeControlKind kind;
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Size size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (!NativeGlassScope.enabledOf(context)) return fallback;
    return SizedBox.fromSize(
      size: size,
      child: _NativeControlView(
        kind: kind,
        label: label,
        value: value,
        onChanged: onChanged,
        dark: Theme.of(context).brightness == Brightness.dark,
        fallback: fallback,
      ),
    );
  }
}

class _NativeControlView extends StatefulWidget {
  const _NativeControlView({
    required this.kind,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.dark,
    required this.fallback,
  });

  final NativeControlKind kind;
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool dark;
  final Widget fallback;

  @override
  State<_NativeControlView> createState() => _NativeControlViewState();
}

class _NativeControlViewState extends State<_NativeControlView> {
  MethodChannel? _channel;
  bool _failed = false;

  Map<String, Object> get _parameters => {
        'kind': widget.kind.name,
        'label': widget.label,
        'value': widget.value,
        'enabled': widget.onChanged != null,
        'dark': widget.dark,
        'tint': AppColors.accentFill.toARGB32(),
      };

  Future<void> _created(int id) async {
    _channel?.setMethodCallHandler(null);
    final channel = MethodChannel('svga_viewer/native_control/$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (mounted && call.method == 'changed' && call.arguments is bool) {
        widget.onChanged?.call(call.arguments as bool);
      }
    });
    // 创建期间业务值也可能改变，连接后用最新值再同步一次。
    await _synchronize();
  }

  Future<void> _synchronize() async {
    final channel = _channel;
    if (channel == null) return;
    try {
      await channel.invokeMethod<void>('update', _parameters);
    } on MissingPluginException {
      _useFallback();
    } on PlatformException {
      _useFallback();
    }
  }

  Future<void> _activate() async {
    final channel = _channel;
    if (channel == null || widget.onChanged == null) return;
    try {
      // macOS 平台视图的默认指针通路不能替代 Flutter 手势处理。
      // 统一由 Flutter 捕获点击，再执行原生动作，回调仍只从 changed 返回。
      await channel.invokeMethod<void>('activate');
    } on MissingPluginException {
      _useFallback();
    } on PlatformException {
      _useFallback();
    }
  }

  void _useFallback() {
    if (!mounted || _failed) return;
    _channel?.setMethodCallHandler(null);
    _channel = null;
    setState(() => _failed = true);
  }

  @override
  void didUpdateWidget(covariant _NativeControlView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value ||
        oldWidget.label != widget.label ||
        oldWidget.dark != widget.dark ||
        (oldWidget.onChanged == null) != (widget.onChanged == null)) {
      unawaited(_synchronize());
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return widget.fallback;
    return ExcludeFocus(
      excluding: widget.onChanged == null,
      child: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        },
        child: Actions(
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
              unawaited(_activate());
              return null;
            }),
          },
          child: MouseRegion(
            cursor: widget.onChanged == null
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
            child: GestureDetector(
              key: const ValueKey('native-control-pointer'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onChanged == null ? null : _activate,
              child: IgnorePointer(
                child: AppKitView(
                  key: ValueKey(widget.kind),
                  viewType: 'svga_viewer/native_control',
                  creationParamsCodec: const StandardMessageCodec(),
                  creationParams: _parameters,
                  onPlatformViewCreated: _created,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
