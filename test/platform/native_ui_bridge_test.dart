import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  test('默认不启用未经真实鼠标验证的原生控件，但仍支持原生文件窗口', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, (call) async {
      calls.add(call.method);
      if (call.method == 'getEnvironment') return {'toolbarAvailable': true};
      if (call.method == 'chooseSvgaFile') return '/tmp/test.svga';
      return null;
    });
    messenger.setMockMethodCallHandler(
        SystemChannels.platform_views, (_) async => fail('正常启动不得挂载实验性原生工具栏'));
    final bridge = NativeUiBridge();
    addTearDown(bridge.dispose);
    await bridge.initialize();
    expect(bridge.nativeToolbarAvailable, isFalse);
    expect(await bridge.chooseSvgaFile(), '/tmp/test.svga');
    expect(calls, ['getEnvironment', 'chooseSvgaFile']);
  });

  test('没有原生插件时回退，不影响应用运行', () async {
    final bridge = NativeUiBridge(enableNativeToolbar: true);
    addTearDown(bridge.dispose);
    await bridge.initialize();
    expect(bridge.nativeToolbarAvailable, isFalse);
    expect(bridge.fallbackReason, isNotNull);
  });

  test('平台视图创建失败时回退，不把能力声明当作引擎验证', () async {
    messenger.setMockMethodCallHandler(
        NativeUiBridge.channel, (_) async => {'toolbarAvailable': true});
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (_) async => throw PlatformException(code: 'unsupported'));
    final bridge = NativeUiBridge(enableNativeToolbar: true);
    addTearDown(bridge.dispose);
    await bridge.initialize();
    expect(bridge.nativeToolbarAvailable, isFalse);
    expect(bridge.fallbackReason, contains('unsupported'));
  });

  test('创建并释放探测视图后，才开放原生工具栏', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(
        NativeUiBridge.channel, (_) async => {'toolbarAvailable': true});
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async {
      calls.add(call);
      return null;
    });
    final bridge = NativeUiBridge(enableNativeToolbar: true);
    addTearDown(bridge.dispose);
    await bridge.initialize();
    expect(bridge.nativeToolbarAvailable, isTrue);
    expect(calls.map((call) => call.method), ['create', 'dispose']);
    expect(calls.first.arguments['viewType'], NativeUiBridge.toolbarViewType);
    final preferences = await SharedPreferences.getInstance();
    await bridge.setReduceTransparency(true);
    expect(bridge.effectiveReduceTransparency, isTrue);
    expect(preferences.getBool('ui_reduce_transparency'), isTrue);
    bridge.useFlutterToolbar('用户选择');
    expect(bridge.nativeToolbarAvailable, isFalse);
    expect(bridge.fallbackReason, '用户选择');
  });

  test('系统减少透明度和增强对比度不能被应用选项关闭', () async {
    for (final setting in ['reduceTransparency', 'highContrast']) {
      messenger.setMockMethodCallHandler(NativeUiBridge.channel,
          (_) async => {'toolbarAvailable': false, setting: true});
      final bridge = NativeUiBridge(enableNativeToolbar: true);
      await bridge.initialize();
      await bridge.setReduceTransparency(false);
      expect(bridge.effectiveReduceTransparency, isTrue);
      bridge.dispose();
    }
  });

  test('非 macOS 不调用原生通道，仍加载应用内外观偏好', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    SharedPreferences.setMockInitialValues({'ui_reduce_transparency': true});
    messenger.setMockMethodCallHandler(
        NativeUiBridge.channel, (_) async => fail('非 macOS 不应调用原生通道'));
    final bridge = NativeUiBridge(enableNativeToolbar: true);
    addTearDown(bridge.dispose);
    await bridge.initialize();
    expect(bridge.nativeToolbarAvailable, isFalse);
    expect(bridge.reduceTransparency, isTrue);
  });
}
