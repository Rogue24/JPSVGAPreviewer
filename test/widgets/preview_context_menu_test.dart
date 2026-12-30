import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/services/preview_export_service.dart';
import 'package:svga_previewer/widgets/common/preview_context_menu.dart';

void main() {
  const target = ValueKey('target');
  const menu = ValueKey('preview-context-menu');
  late ChangeNotifier changes;
  late int otherActions;
  late int saves;
  final revealCalls = <MethodCall>[];

  setUp(() {
    changes = ChangeNotifier();
    otherActions = 0;
    saves = 0;
    revealCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PreviewExportService.channel, (call) async {
      revealCalls.add(call);
      return null;
    });
  });
  tearDown(() {
    changes.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PreviewExportService.channel, null);
  });

  Future<void> mount(WidgetTester tester,
      {bool Function()? beforeOpen, Future<String?> Function()? onSave}) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.space): () =>
                otherActions++,
          },
          child: Focus(
            autofocus: true,
            child: Column(children: [
              PreviewContextMenu(
                label: '保存图片',
                dismissOnChange: changes,
                beforeOpen: beforeOpen,
                onSave: onSave ??
                    () async {
                      saves++;
                      return null;
                    },
                child: Container(
                    key: target,
                    width: 100,
                    height: 100,
                    color: Colors.transparent),
              ),
              TextButton(
                onPressed: () => otherActions++,
                child: const Text('其他操作'),
              ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byKey(target), buttons: kSecondaryMouseButton);
    await tester.pump();
    expect(find.byKey(menu), findsOneWidget);
  }

  testWidgets('只有右键打开；打开前可以暂停播放器', (tester) async {
    var pauses = 0;
    await mount(tester, beforeOpen: () {
      pauses++;
      return true;
    });
    await tester.tap(find.byKey(target));
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
    await open(tester);
    expect(pauses, 1);
    await tester.tap(find.text('其他操作'));
    await tester.pump();
  });

  testWidgets('点击外部关闭且同一次点击执行操作，不吞掉第一次点击', (tester) async {
    await mount(tester);
    await open(tester);
    await tester.tap(find.text('其他操作'));
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
    expect(otherActions, 1);
    expect(saves, 0);
  });

  testWidgets('空格关闭菜单且继续传给原有播放快捷键', (tester) async {
    await mount(tester);
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
    expect(otherActions, 1);
  });

  testWidgets('Escape 只关闭菜单，不保存', (tester) async {
    await mount(tester);
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
    expect(saves, 0);
  });

  testWidgets('程序更新素材、进度或设置时关闭菜单', (tester) async {
    await mount(tester);
    await open(tester);
    changes.notifyListeners();
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
  });

  testWidgets('滚动时关闭菜单', (tester) async {
    await mount(tester);
    await open(tester);
    tester.binding.handlePointerEvent(const PointerScrollEvent(
      position: Offset(400, 300),
      scrollDelta: Offset(0, 10),
    ));
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
  });

  testWidgets('取消保存后菜单关闭且没有成功提示', (tester) async {
    await mount(tester);
    await open(tester);
    await tester.tap(find.text('保存图片'));
    await tester.pump();
    expect(saves, 1);
    expect(find.byKey(menu), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(SnackBarAction), findsNothing);
    expect(revealCalls, isEmpty);
  });

  testWidgets('写入成功显示结果，失败显示错误', (tester) async {
    await mount(tester, onSave: () async => '/tmp/test.png');
    await open(tester);
    await tester.tap(find.text('保存图片'));
    await tester.pumpAndSettle();
    expect(find.text('已保存 test.png'), findsOneWidget);
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('已保存 test.png'), findsNothing);
    await mount(tester, onSave: () async {
      throw PlatformException(code: 'save_failed', message: '没有写入权限');
    });
    await open(tester);
    await tester.tap(find.text('保存图片'));
    await tester.pumpAndSettle();
    expect(find.text('保存失败：没有写入权限'), findsOneWidget);
    expect(find.byType(SnackBarAction), findsNothing);
    expect(revealCalls, isEmpty);
  });

  testWidgets('辅助功能导航模式保留保存提示及打开位置操作', (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue);
    const savedPath = '/tmp/accessible.png';
    await mount(tester, onSave: () async => savedPath);
    await open(tester);
    await tester.tap(find.text('保存图片'));
    await tester.pumpAndSettle();
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isTrue);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('已保存 accessible.png'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, '打开位置'), findsOneWidget);
    await tester.tap(find.text('打开位置'));
    await tester.pumpAndSettle();
    expect(revealCalls, hasLength(1));
    expect(revealCalls.single.method, 'revealFile');
    expect(revealCalls.single.arguments, {'path': savedPath});
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('成功提示提供打开位置按钮，点击时才传递保存文件的完整路径', (tester) async {
    const savedPath = '/tmp/我的 图片/截图 (1).png';
    await mount(tester, onSave: () async => savedPath);
    await open(tester);
    await tester.tap(find.text('保存图片'));
    await tester.pumpAndSettle();
    expect(find.text('已保存 截图 (1).png'), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, '打开位置'), findsOneWidget);
    expect(revealCalls, isEmpty);
    await tester.tap(find.text('打开位置'));
    await tester.pumpAndSettle();
    expect(revealCalls, hasLength(1));
    expect(revealCalls.single.method, 'revealFile');
    expect(revealCalls.single.arguments, {'path': savedPath});
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('打开位置失败时反馈错误，不误报成图片保存失败', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PreviewExportService.channel, (call) async {
      throw PlatformException(code: 'file_missing', message: '图片已移动或删除，无法定位');
    });
    await mount(tester, onSave: () async => '/tmp/moved.png');
    await open(tester);
    await tester.tap(find.text('保存图片'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开位置'));
    await tester.pumpAndSettle();
    expect(find.text('打开位置失败：图片已移动或删除，无法定位'), findsOneWidget);
    expect(find.byType(SnackBarAction), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄窗口保存长文件名后打开位置按钮仍可点击', (tester) async {
    tester.view.physicalSize = const Size(380, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const savedPath = '/tmp/很长的动画名称_image_002-01-1.png';
    await mount(tester, onSave: () async => savedPath);
    await open(tester);
    await tester.tap(find.text('保存图片'));
    await tester.pumpAndSettle();
    final action = find.widgetWithText(SnackBarAction, '打开位置');
    final rect = tester.getRect(action);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(380));
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(revealCalls.single.arguments, {'path': savedPath});
    expect(tester.takeException(), isNull);
  });

  testWidgets('素材未加载时不弹出可用菜单', (tester) async {
    await mount(tester, beforeOpen: () => false);
    await tester.tap(find.byKey(target), buttons: kSecondaryMouseButton);
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
  });

  testWidgets('重复右键不叠加菜单，卸载预览清理浮层与事件监听', (tester) async {
    await mount(tester);
    await open(tester);
    await open(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(find.byKey(menu), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    changes.notifyListeners();
    expect(tester.takeException(), isNull);
  });

  testWidgets('右下角打开菜单仍在窗口内', (tester) async {
    await mount(tester);
    // 将目标摆在右下角，检查菜单依据实际尺寸向内避让。
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomRight,
          child: PreviewContextMenu(
            label: '是否保存该帧到本地',
            dismissOnChange: changes,
            onSave: () async => null,
            child: Container(
                key: target, width: 10, height: 10, color: Colors.transparent),
          ),
        ),
      ),
    ));
    await open(tester);
    final rect = tester.getRect(find.byKey(menu));
    final screen = tester.getSize(find.byType(Scaffold));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(screen.width));
    expect(rect.bottom, lessThanOrEqualTo(screen.height));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
