import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Presentation preferences only. Document and playback state stay in Dart.
class NativeUiBridge extends ChangeNotifier {
  NativeUiBridge({bool? enableNativeToolbar})
      : _enableNativeToolbarOverride = enableNativeToolbar;

  // Native creation succeeding does not prove real mouse hit testing works.
  // Keep platform-view controls experimental until that path is verified.
  static const enableNativeToolbar =
      bool.fromEnvironment('SVGA_ENABLE_NATIVE_TOOLBAR');
  final bool? _enableNativeToolbarOverride;

  bool get _nativeToolbarRequested =>
      !forceFlutterToolbar &&
      (_enableNativeToolbarOverride ?? enableNativeToolbar);
  static const channel = MethodChannel('svga_previewer/native_ui');
  static const toolbarViewType = 'svga_previewer/document_toolbar';
  static const _reduceTransparencyKey = 'ui_reduce_transparency';
  static const forceFlutterToolbar =
      bool.fromEnvironment('SVGA_FORCE_FLUTTER_TOOLBAR');

  bool _disposed = false;
  bool _nativeToolbarAvailable = false;
  bool _reduceTransparency = false;
  bool _systemReduceTransparency = false;
  bool _highContrast = false;
  bool _reduceMotion = false;
  bool _windowActive = true;
  String? _fallbackReason;

  bool get nativeToolbarAvailable =>
      _nativeToolbarRequested && _nativeToolbarAvailable;
  bool get reduceTransparency => _reduceTransparency;
  bool get effectiveReduceTransparency =>
      _reduceTransparency || _systemReduceTransparency || _highContrast;
  bool get highContrast => _highContrast;
  bool get reduceMotion => _reduceMotion;
  bool get windowActive => _windowActive;
  String? get fallbackReason => _fallbackReason;

  Future<void> initialize() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (_disposed) return;
      _reduceTransparency =
          preferences.getBool(_reduceTransparencyKey) ?? false;
    } on Exception {
      // Preferences being unavailable must never prevent opening a document.
    }
    if (_disposed) return;
    if (defaultTargetPlatform != TargetPlatform.macOS || kIsWeb) {
      notifyListeners();
      return;
    }
    channel.setMethodCallHandler((call) async {
      if (!_disposed && call.method == 'accessibilityChanged') {
        _readAccessibility(Map<Object?, Object?>.from(call.arguments as Map));
        notifyListeners();
      }
    });
    try {
      final environment = await channel.invokeMapMethod<Object?, Object?>(
        'getEnvironment',
      );
      if (_disposed) return;
      _readAccessibility(environment ?? {});
      if (_nativeToolbarRequested && environment?['toolbarAvailable'] == true) {
        // Catch an unsupported engine/factory before mounting AppKitView, whose
        // asynchronous platform-view creation does not expose an error callback.
        final probe = await PlatformViewsService.initAppKitView(
          id: platformViewsRegistry.getNextPlatformViewId(),
          viewType: toolbarViewType,
          layoutDirection: TextDirection.ltr,
          creationParams: const {'probe': true},
          creationParamsCodec: const StandardMessageCodec(),
        );
        await probe.dispose();
        if (_disposed) return;
        _nativeToolbarAvailable = true;
      }
    } on Exception catch (error) {
      _fallbackReason = error.toString();
      _nativeToolbarAvailable = false;
    }
    if (!_disposed) notifyListeners();
  }

  void _readAccessibility(Map<Object?, Object?> values) {
    _systemReduceTransparency = values['reduceTransparency'] == true;
    _highContrast = values['highContrast'] == true;
    _reduceMotion = values['reduceMotion'] == true;
  }

  /// Available even when platform-view composition has fallen back to Flutter.
  /// A null result means an explicit user cancellation; platform errors propagate.
  Future<String?> chooseSvgaFile() =>
      channel.invokeMethod<String>('chooseSvgaFile');

  Future<void> setReduceTransparency(bool value) async {
    if (_reduceTransparency == value || _disposed) return;
    _reduceTransparency = value;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_reduceTransparencyKey, value);
    } on Exception {
      // Keep the current session preference even when persistence fails.
    }
  }

  void setWindowActive(bool value) {
    if (_disposed || _windowActive == value) return;
    _windowActive = value;
    notifyListeners();
  }

  void useFlutterToolbar(String reason) {
    if (_disposed || !_nativeToolbarAvailable) return;
    _nativeToolbarAvailable = false;
    _fallbackReason = reason;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (defaultTargetPlatform == TargetPlatform.macOS && !kIsWeb) {
      channel.setMethodCallHandler(null);
    }
    super.dispose();
  }
}
