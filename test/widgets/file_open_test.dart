import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

class _RecordingDocument extends SVGAViewModel {
  final openedPaths = <String>[];

  @override
  Future<void> processSVGAFile(String filePath) async {
    openedPaths.add(filePath);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, null);
  });

  Future<_RecordingDocument> pumpApp(WidgetTester tester) async {
    final document = _RecordingDocument();
    addTearDown(document.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
      value: document,
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();
    return document;
  }

  testWidgets('Flutter 回退工具栏也通过原生面板选择文件，并复用处理入口', (tester) async {
    var pickerCalls = 0;
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, (call) async {
      if (call.method == 'getEnvironment') return {'toolbarAvailable': true};
      if (call.method == 'chooseSvgaFile') {
        pickerCalls++;
        return '/tmp/动画 测试.svga';
      }
      throw PlatformException(code: 'unexpected_call');
    });
    final document = await pumpApp(tester);
    await tester.tap(find.text('打开 SVGA'));
    await tester.pumpAndSettle();

    expect(pickerCalls, 1);
    expect(document.openedPaths, ['/tmp/动画 测试.svga']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('选择窗口未关闭时不重复打开，取消后可以再次打开', (tester) async {
    final pending = Completer<String?>();
    var pickerCalls = 0;
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, (call) async {
      if (call.method == 'getEnvironment') return {'toolbarAvailable': true};
      if (call.method == 'chooseSvgaFile') {
        pickerCalls++;
        return pickerCalls == 1 ? pending.future : null;
      }
      return null;
    });
    final document = await pumpApp(tester);
    await tester.tap(find.text('打开 SVGA'));
    await tester.pump();
    await tester.tap(find.text('打开 SVGA'));
    await tester.pump();
    expect(pickerCalls, 1);

    pending.complete(null);
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开 SVGA'));
    await tester.pumpAndSettle();
    expect(pickerCalls, 2);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'SVGA workspace');
    expect(document.openedPaths, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('面板异常显示错误，不伪装成用户取消，失败后仍可重试', (tester) async {
    var pickerCalls = 0;
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, (call) async {
      if (call.method == 'getEnvironment') return {'toolbarAvailable': true};
      if (call.method == 'chooseSvgaFile') {
        pickerCalls++;
        throw PlatformException(code: 'no_window', message: '无法找到宿主窗口');
      }
      return null;
    });
    final document = await pumpApp(tester);
    await tester.tap(find.text('打开 SVGA'));
    await tester.pumpAndSettle();
    expect(find.textContaining('无法打开文件：'), findsOneWidget);
    expect(document.openedPaths, isEmpty);
    await tester.tap(find.text('打开 SVGA'));
    await tester.pump();
    expect(pickerCalls, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('⌘O 与打开按钮使用同一个原生选择入口，按键只触发一次', (tester) async {
    var pickerCalls = 0;
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, (call) async {
      if (call.method == 'getEnvironment') return {'toolbarAvailable': true};
      if (call.method == 'chooseSvgaFile') pickerCalls++;
      return null;
    });
    await pumpApp(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(pickerCalls, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  testWidgets('文件名编辑焦点和导航作用域都能使用全局 ⌘O，Tab 默认导航仍存在', (tester) async {
    var pickerCalls = 0;
    messenger.setMockMethodCallHandler(NativeUiBridge.channel, (call) async {
      if (call.method == 'getEnvironment') return {'toolbarAvailable': true};
      if (call.method == 'chooseSvgaFile') pickerCalls++;
      return null;
    });
    await pumpApp(tester);
    await tester.tap(find.byType(SelectableText).first);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(pickerCalls, 1);

    FocusManager.instance.primaryFocus!.nearestScope!.requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(pickerCalls, 2);
    final before = FocusManager.instance.primaryFocus;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, isNot(same(before)));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
