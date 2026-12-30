import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/left_side/frames_list.dart';
import 'package:svga_previewer/widgets/right_side/svga_preview.dart';
import '../support/preview_fixture.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in [
    const Size(380, 300),
    const Size(619, 400),
    const Size(620, 400),
    const Size(760, 600),
    const Size(1280, 800),
    const Size(800, 320),
  ]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('已加载界面 $size，字体 $scale 无布局溢出', (tester) async {
        final model = await _fixtureModel(tester);
        _window(tester, size);
        await _pump(tester, model, scale: scale);
        if (size.width < AppMetrics.compactBreakpoint) {
          await tester.tap(find.text('素材与控制'));
          await tester.pump();
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('打开入口在文件名行右侧，总帧数与参数块居中对齐', (tester) async {
    final model = await _fixtureModel(tester);
    _window(tester, const Size(760, 600));
    for (final width in [380.0, 619.0, 620.0, 760.0, 1280.0]) {
      for (final scale in [1.0, 1.5]) {
        tester.view.physicalSize = Size(width, 600);
        await _pump(tester, model, scale: scale);
        final button = find.byTooltip('打开 SVGA 文件  ⌘O');
        final surface = find.byKey(const ValueKey('open-file-surface'));
        final title = find.text(model.currentFileName!);
        final metadata = find.byKey(const ValueKey('svga-metadata'));
        final count = find.text('80 帧');
        expect(button, findsOneWidget);
        expect(tester.getCenter(button).dy,
            closeTo(tester.getCenter(title).dy, 0.001));
        expect(tester.getRect(button).left,
            greaterThanOrEqualTo(tester.getRect(title).right));
        expect(tester.getCenter(count).dy,
            closeTo(tester.getCenter(metadata).dy, 0.001));
        expect(tester.getRect(count).top,
            greaterThan(tester.getRect(button).bottom));
        expect(tester.widget(surface), isA<GlassSurface>());
        expect(find.descendant(of: surface, matching: button), findsOneWidget);
        final openControl = tester.widget<DesktopButton>(
            find.descendant(of: surface, matching: find.byType(DesktopButton)));
        expect(openControl.iconOnly, width < AppMetrics.compactBreakpoint);
        expect(
            find.descendant(of: button, matching: find.text('打开文件')),
            width < AppMetrics.compactBreakpoint
                ? findsNothing
                : findsOneWidget);
        expect(
            find.descendant(of: surface, matching: find.byType(BackdropFilter)),
            findsOneWidget);
        expect(tester.getRect(surface).right,
            closeTo(tester.getRect(count).right, 0.001));
        expect(tester.getRect(surface).height,
            closeTo(tester.getRect(button).height + AppSpace.xs * 2, 0.001));
        expect(
            tester.widget<Scaffold>(find.byType(Scaffold)).floatingActionButton,
            isNull);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('背景菜单在窄窗口和放大字体下完整可达', (tester) async {
    final model = await _fixtureModel(tester);
    _window(tester, const Size(760, 600));
    for (final size in [const Size(380, 300), const Size(760, 600)]) {
      for (final scale in [1.0, 1.5]) {
        tester.view.physicalSize = size;
        await _pump(tester, model, scale: scale);
        if (size.width < AppMetrics.compactBreakpoint) {
          await tester.tap(find.text('素材与控制'));
          await tester.pumpAndSettle();
        }
        final selector =
            find.byKey(const ValueKey('background-color-selector'));
        await tester.ensureVisible(selector);
        await tester.pumpAndSettle();
        await tester.tap(selector);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton), findsNWidgets(5));
        for (var index = 0; index < 5; index++) {
          final rect =
              tester.getRect(find.byKey(ValueKey('background-option-$index')));
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThanOrEqualTo(size.height));
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(size.width));
        }
        await tester.tap(find.byKey(const ValueKey('background-option-4')));
        await tester.pumpAndSettle();
        expect(model.previewBackgroundColor, AppColors.previewCyan);
        if (size.width < AppMetrics.compactBreakpoint) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('图片选择、五种背景色、边框和排版仍连接原有模型', (tester) async {
    final model = await _fixtureModel(tester);
    _window(tester, const Size(760, 800));
    await _pump(tester, model);
    await tester.tap(find.text('图 2'));
    await tester.pump();
    expect(model.currentFrameIndex, 1);
    expect(find.text('resource-1.png'), findsOneWidget);
    for (final entry in <String, Color>{
      '透明': Colors.transparent,
      '黑色': Colors.black,
      '白色': Colors.white,
      '灰色': Colors.grey,
      '青色': AppColors.previewCyan,
    }.entries) {
      await tester.tap(find.byKey(const ValueKey('background-color-selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, entry.key));
      await tester.pumpAndSettle();
      expect(model.previewBackgroundColor, entry.value);
    }
    await tester.tap(find.text('显示边框'));
    await tester.pump();
    expect(model.showBorder, isFalse);
    await tester.tap(find.byTooltip('只显示图片'));
    await tester.pump();
    expect(model.mode, DisplayMode.showBottom);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_mode'), DisplayMode.showBottom.name);
    await tester.tap(find.byTooltip('显示全部'));
    await tester.pump();
    expect(model.mode, DisplayMode.showAll);
    expect(tester.takeException(), isNull);
  });

  testWidgets('键盘可操作开关，并提供 toggled 语义', (tester) async {
    var value = false;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: StatefulBuilder(
              builder: (_, setState) => SizedBox(
                    width: 224,
                    child: DesktopToggle(
                        label: '显示边框',
                        value: value,
                        onChanged: (next) => setState(() => value = next)),
                  )),
        )));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(
        tester.getSemantics(find.byType(DesktopToggle)),
        matchesSemantics(
          label: '显示边框',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasToggledState: true,
          isToggled: true,
          isFocusable: true,
          isFocused: true,
          hasTapAction: true,
          hasFocusAction: true,
        ));
    semantics.dispose();
  });

  testWidgets('高对比度或减少透明效果时使用不透明表面且不创建模糊', (tester) async {
    Future<void> pump({bool highContrast = false, bool reduced = false}) =>
        tester.pumpWidget(MaterialApp(
          home: MediaQuery(
              data: MediaQueryData(highContrast: highContrast),
              child: GlassSurface(
                reduceTransparency: reduced,
                child: const SizedBox(width: 120, height: 40),
              )),
        ));
    await pump();
    expect(find.byType(BackdropFilter), findsOneWidget);
    await pump(highContrast: true);
    expect(find.byType(BackdropFilter), findsNothing);
    final surface = tester
        .widget<DecoratedBox>(find.byType(DecoratedBox).last)
        .decoration as BoxDecoration;
    expect(surface.color!.alpha, 255);
    await pump(reduced: true);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  for (final size in [const Size(760, 600), const Size(380, 300)]) {
    testWidgets('选色后空格恢复播放暂停且不重开菜单 $size', (tester) async {
      final model = await _fixtureModel(tester, withMovie: true);
      _window(tester, size);
      await _pumpLoadedPreview(tester, model);
      final controller =
          tester.widget<SVGAPreview>(find.byType(SVGAPreview)).controller;
      final movie = controller.videoItem;
      controller.value = 0.5;
      await tester.pump();
      if (size.width < AppMetrics.compactBreakpoint) {
        await tester.tap(find.text('素材与控制'));
        await tester.pumpAndSettle();
      }
      final selector = find.byKey(const ValueKey('background-color-selector'));
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('background-option-2')));
      await tester.pumpAndSettle();
      expect(model.previewBackgroundColor, Colors.white);
      expect(controller.videoItem, same(movie));
      expect(controller.value, 0.5);
      expect(find.byType(MenuItemButton), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(controller.isAnimating, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.isAnimating, isFalse);
      expect(find.byType(MenuItemButton), findsNothing);
      expect(controller.videoItem, same(movie));
      if (size.width < AppMetrics.compactBreakpoint) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byTooltip('关闭面板'), findsNothing);
      } else {
        final border = model.showBorder;
        Focus.of(tester.element(find.text('显示边框'))).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(model.showBorder, !border);
        expect(controller.isAnimating, isFalse);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }

  testWidgets('切换背景后素材卡片区域仍响应滚轮和触控板', (tester) async {
    final model = await _fixtureModel(tester, withMovie: true);
    _window(tester, const Size(760, 600));
    await _pumpLoadedPreview(tester, model);
    final scrollable = find.descendant(
        of: find.byType(FramesList), matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    for (final index in [1, 2, 3, 4, 0]) {
      await tester.tap(find.byKey(const ValueKey('background-color-selector')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('background-option-$index')));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      position.jumpTo(0);
      await tester.pumpAndSettle();
      final metadata = find.byKey(const ValueKey('frame-metadata-0'));
      final card =
          find.ancestor(of: metadata, matching: find.byType(TextButton)).first;
      final target = tester.getCenter(card);
      await tester.sendEventToBinding(PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: target,
        scrollDelta: const Offset(0, 60),
      ));
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
      position.jumpTo(0);
      await tester.pumpAndSettle();
      final trackpad =
          await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await trackpad.panZoomStart(target);
      await trackpad.panZoomUpdate(target, pan: const Offset(0, -80));
      await trackpad.up();
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
      expect(find.byType(MenuItemButton), findsNothing);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('播放中暂停、缩放至紧凑窗口、打开面板不重载播放器', (tester) async {
    final model = await _fixtureModel(tester, withMovie: true);
    _window(tester, const Size(760, 800));
    await tester.runAsync(() async {
      await _pump(tester, model);
      final controller =
          tester.widget<SVGAPreview>(find.byType(SVGAPreview)).controller;
      if (controller.videoItem == null) {
        final loaded = Completer<void>();
        void listener() {
          if (controller.videoItem != null && !loaded.isCompleted) {
            loaded.complete();
          }
        }

        controller.addListener(listener);
        try {
          await loaded.future.timeout(const Duration(seconds: 10));
        } finally {
          controller.removeListener(listener);
        }
      }
      controller.stop();
    });
    final preview = tester.widget<SVGAPreview>(find.byType(SVGAPreview));
    final controller = preview.controller;
    final movie = controller.videoItem;
    await tester.tap(find.byType(SVGAPreview));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.isAnimating, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.isAnimating, isFalse);
    controller.value = 0.5;
    await tester.pump();
    tester.view.physicalSize = const Size(380, 300);
    await tester.pump();
    final resized = tester.widget<SVGAPreview>(find.byType(SVGAPreview));
    expect(resized.controller, same(controller));
    expect(controller.videoItem, same(movie));
    expect(controller.value, 0.5);
    await tester.tap(find.text('素材与控制'));
    await tester.pump();
    expect(controller.value, 0.5);
    expect(find.text('当前时间: 2.00s'), findsOneWidget);
    await tester.ensureVisible(find.text('允许绘制溢出'));
    await tester.pump();
    await tester.tap(find.text('允许绘制溢出'));
    await tester.pump();
    expect(model.allowDrawingOverflow, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('主题重建后保留素材选择和列表组件', (tester) async {
    final model = await _fixtureModel(tester);
    _window(tester, const Size(760, 800));
    await _pump(tester, model);
    model.setCurrentFrameIndex(1);
    await _pump(tester, model, scale: 1.5);
    expect(model.currentFrameIndex, 1);
    expect(find.byType(FramesList), findsOneWidget);
    expect(find.text('resource-1.png'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<PreviewTestModel> _fixtureModel(WidgetTester tester,
    {bool withMovie = false}) async {
  final fixture = (await tester.runAsync(PreviewFixture.create))!;
  final model = PreviewTestModel(fixture,
      withMovie: withMovie, name: '很长的中文动画文件名称用于验证窗口缩放与省略显示能力.svga');
  addTearDown(() async {
    model.dispose();
    await fixture.dispose();
  });
  return model;
}

void _window(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> _pump(WidgetTester tester, SVGAViewModel model,
    {double scale = 1}) async {
  await tester.pumpWidget(ChangeNotifierProvider.value(
    value: model,
    child: MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: const MyHomePage(),
    ),
  ));
}

Future<void> _pumpLoadedPreview(
    WidgetTester tester, SVGAViewModel model) async {
  await tester.runAsync(() async {
    await _pump(tester, model);
    final controller =
        tester.widget<SVGAPreview>(find.byType(SVGAPreview)).controller;
    if (controller.videoItem == null) {
      final loaded = Completer<void>();
      void listener() {
        if (controller.videoItem != null && !loaded.isCompleted) {
          loaded.complete();
        }
      }

      controller.addListener(listener);
      try {
        await loaded.future.timeout(const Duration(seconds: 10));
      } finally {
        controller.removeListener(listener);
      }
    }
    controller.stop();
  });
}
