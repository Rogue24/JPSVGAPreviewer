import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/services/native_glass_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('svga_viewer/native_glass');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  NativeGlassController? controller;

  tearDown(() {
    controller?.dispose();
    controller = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('旧系统或未知能力保持原界面', () {
    expect(const NativeGlassCapabilities().enabled, isFalse);
    expect(
        NativeGlassCapabilities.fromMap({'supported': false}).enabled, isFalse);
    expect(NativeGlassCapabilities.fromMap(null).enabled, isFalse);
  });

  test('只有新系统且未开启透明度或对比度降级时启用', () {
    expect(const NativeGlassCapabilities(supported: true).enabled, isTrue);
    expect(
        const NativeGlassCapabilities(supported: true, reduceTransparency: true)
            .enabled,
        isFalse);
    expect(
        const NativeGlassCapabilities(supported: true, increaseContrast: true)
            .enabled,
        isFalse);
  });

  test('整窗磨砂能力单独判断，不要求 macOS 26 控件可用', () {
    final value = NativeGlassCapabilities.fromMap({
      'supported': false,
      'windowFrostedSupported': true,
    });
    expect(value.enabled, isFalse);
    expect(value.windowFrostedEnabled, isTrue);
    expect(const NativeGlassCapabilities().windowFrostedEnabled, isFalse);
    expect(
        const NativeGlassCapabilities(
                windowFrostedSupported: true, reduceTransparency: true)
            .windowFrostedEnabled,
        isFalse);
    expect(
        const NativeGlassCapabilities(
                windowFrostedSupported: true, increaseContrast: true)
            .windowFrostedEnabled,
        isFalse);
  });

  test('查询原生能力且重复初始化不重复请求', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getCapabilities');
      calls++;
      return {'supported': true, 'reduceTransparency': false};
    });
    controller = NativeGlassController(platform: TargetPlatform.macOS);
    await controller!.initialize();
    await controller!.initialize();
    expect(controller!.value.enabled, isTrue);
    expect(calls, 1);
  });

  test('原生桥接缺失不阻挡 App 启动', () async {
    controller = NativeGlassController(platform: TargetPlatform.macOS);
    await controller!.initialize();
    expect(controller!.value.enabled, isFalse);
  });

  test('原生查询失败保留旧组件', () async {
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'unavailable');
    });
    controller = NativeGlassController(platform: TargetPlatform.macOS);
    await controller!.initialize();
    expect(controller!.value.enabled, isFalse);
  });

  test('系统辅助设置变化通过原生事件更新能力', () async {
    messenger.setMockMethodCallHandler(
        channel, (_) async => {'supported': true});
    controller = NativeGlassController(platform: TargetPlatform.macOS);
    await controller!.initialize();
    final reply = Completer<void>();
    ServicesBinding.instance.channelBuffers.push(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(const MethodCall(
        'capabilitiesChanged',
        {'supported': true, 'reduceTransparency': true},
      )),
      (_) => reply.complete(),
    );
    await reply.future;
    expect(controller!.value.reduceTransparency, isTrue);
    expect(controller!.value.enabled, isFalse);
  });

  test('非 macOS 平台不调用原生通道', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (_) async {
      calls++;
      return {'supported': true};
    });
    controller = NativeGlassController(platform: TargetPlatform.iOS);
    await controller!.initialize();
    expect(calls, 0);
    expect(controller!.value.enabled, isFalse);
  });
}
