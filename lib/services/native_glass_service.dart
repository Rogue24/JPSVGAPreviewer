import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 系统能力由 AppKit 的 #available 判断，不用机型或屏幕尺寸猜测。
@immutable
class NativeGlassCapabilities {
  const NativeGlassCapabilities({
    this.supported = false,
    this.windowFrostedSupported = false,
    this.reduceTransparency = false,
    this.increaseContrast = false,
  });

  factory NativeGlassCapabilities.fromMap(Map<Object?, Object?>? map) =>
      NativeGlassCapabilities(
        supported: map?['supported'] == true,
        windowFrostedSupported: map?['windowFrostedSupported'] == true,
        reduceTransparency: map?['reduceTransparency'] == true,
        increaseContrast: map?['increaseContrast'] == true,
      );

  final bool supported;
  final bool windowFrostedSupported;
  final bool reduceTransparency;
  final bool increaseContrast;
  bool get enabled => supported && !reduceTransparency && !increaseContrast;
  bool get windowFrostedEnabled =>
      windowFrostedSupported && !reduceTransparency && !increaseContrast;
}

class NativeGlassController extends ValueNotifier<NativeGlassCapabilities> {
  NativeGlassController({
    MethodChannel channel = const MethodChannel('svga_viewer/native_glass'),
    TargetPlatform? platform,
  })  : _channel = channel,
        _platform = platform ?? defaultTargetPlatform,
        super(const NativeGlassCapabilities());

  final MethodChannel _channel;
  final TargetPlatform _platform;
  bool _initialized = false;
  bool _disposed = false;

  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    _initialized = true;
    if (kIsWeb || _platform != TargetPlatform.macOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'capabilitiesChanged' && !_disposed) {
        value = NativeGlassCapabilities.fromMap(
            (call.arguments as Map?)?.cast<Object?, Object?>());
      }
    });
    try {
      final map =
          await _channel.invokeMapMethod<Object?, Object?>('getCapabilities');
      if (!_disposed) value = NativeGlassCapabilities.fromMap(map);
    } on MissingPluginException {
      // 旧宿主、其他平台或没有原生桥接的测试环境保留原界面。
    } on PlatformException {
      // 能力查询失败时不阻挡 App 启动。
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_initialized && !kIsWeb && _platform == TargetPlatform.macOS) {
      _channel.setMethodCallHandler(null);
    }
    super.dispose();
  }
}
