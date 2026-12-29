import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/right_side/svga_info_bar.dart';
import 'package:svga_previewer/services/native_glass_service.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/native_glass_surface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late NativeGlassController controller;

  setUp(() {
    controller = NativeGlassController(platform: TargetPlatform.macOS);
    messenger.setMockMethodCallHandler(
        SystemChannels.platform_views, (call) async => null);
  });
  tearDown(() {
    controller.dispose();
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  Future<void> mount(WidgetTester tester, NativeGlassCapabilities capabilities,
      {bool highContrast = false, VoidCallback? onPressed}) async {
    controller.value = capabilities;
    await tester.pumpWidget(NativeGlassScope(
      controller: controller,
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: MediaQueryData(highContrast: highContrast),
          child: Scaffold(
            body: GlassSurface(
              child: SizedBox(
                width: 200,
                height: 60,
                child: TextButton(
                    onPressed: onPressed ?? () {}, child: const Text('操作')),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  void glassTest(String description, WidgetTesterCallback callback) {
    testWidgets(description, callback,
        variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }

  glassTest('旧系统保留原有模糊表面及尺寸', (tester) async {
    await mount(tester, const NativeGlassCapabilities());
    expect(find.byType(AppKitView), findsNothing);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.getSize(find.byType(GlassSurface)), const Size(200, 60));
  });

  glassTest('新系统使用原生背景，点击仍由 Flutter 控件接收', (tester) async {
    var taps = 0;
    await mount(tester, const NativeGlassCapabilities(supported: true),
        onPressed: () => taps++);
    expect(find.byType(AppKitView), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    final view = tester.widget<AppKitView>(find.byType(AppKitView));
    expect(view.viewType, 'svga_viewer/native_glass');
    expect(view.hitTestBehavior, PlatformViewHitTestBehavior.transparent);
    expect((view.creationParams! as Map)['dark'], isTrue);
    await tester.tap(find.text('操作'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  glassTest('Tab 和反向 Tab 跳过原生背景，只聚焦 Flutter 控件', (tester) async {
    final before = FocusNode();
    final action = FocusNode();
    final after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(action.dispose);
    addTearDown(after.dispose);
    controller.value = const NativeGlassCapabilities(supported: true);
    await tester.pumpWidget(NativeGlassScope(
      controller: controller,
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Column(
            children: [
              TextButton(
                  focusNode: before, onPressed: () {}, child: const Text('之前')),
              GlassSurface(
                child: TextButton(
                    focusNode: action,
                    onPressed: () {},
                    child: const Text('操作')),
              ),
              TextButton(
                  focusNode: after, onPressed: () {}, child: const Text('之后')),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(AppKitView), findsOneWidget);
    before.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(action.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(after.hasPrimaryFocus, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(action.hasPrimaryFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  glassTest('减少透明度时不用原生视图和 Flutter 模糊', (tester) async {
    await mount(
        tester,
        const NativeGlassCapabilities(
            supported: true, reduceTransparency: true));
    expect(find.byType(AppKitView), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  glassTest('系统或 Flutter 高对比度均降级为实体表面', (tester) async {
    await mount(tester,
        const NativeGlassCapabilities(supported: true, increaseContrast: true));
    expect(find.byType(AppKitView), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
    await mount(tester, const NativeGlassCapabilities(supported: true),
        highContrast: true);
    expect(find.byType(AppKitView), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  glassTest('能力变化会移除原生背景并保留控件内容', (tester) async {
    await mount(tester, const NativeGlassCapabilities(supported: true));
    controller.value = const NativeGlassCapabilities(
        supported: true, reduceTransparency: true);
    await tester.pumpAndSettle();
    expect(find.byType(AppKitView), findsNothing);
    expect(find.text('操作'), findsOneWidget);
  });
  for (final width in [380.0, 760.0, 1120.0]) {
    glassTest('原生工具条在 $width 宽度下无溢出，打开入口不嵌套玻璃', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final model = SVGAViewModel();
      addTearDown(model.dispose);
      var opened = 0;
      controller.value = const NativeGlassCapabilities(supported: true);
      await tester.pumpWidget(NativeGlassScope(
        controller: controller,
        child: ChangeNotifierProvider.value(
          value: model,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(body: SVGAInfoBar(onOpenFile: () => opened++)),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(AppKitView), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.byTooltip('打开 SVGA 文件  ⌘O'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
