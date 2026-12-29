import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/left_side/display_mode_bar.dart';
import 'package:svga_previewer/widgets/left_side/background_color_bar.dart';
import 'package:svga_previewer/widgets/left_side/frames_list.dart';
import 'package:svga_previewer/widgets/left_side/toggle_border_bar.dart';
import 'package:svga_previewer/widgets/left_side/left_side_screen.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';
import '../support/preview_fixture.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final height in [720.0, 300.0]) {
    testWidgets('侧栏高度 $height：到顶不遮罩、底部溢出有遮罩且控制区无空隙', (tester) async {
      await _pumpSidebar(tester, height: height);
      final viewport = find.byKey(const ValueKey('resource-viewport'));
      final fade = find.byKey(const ValueKey('resource-bottom-fade'));
      expect(fade, findsOneWidget);
      expect(find.byKey(const ValueKey('resource-top-fade')), findsNothing);
      final decoration =
          tester.widget<DecoratedBox>(fade).decoration as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;
      expect(gradient.begin, Alignment.topCenter);
      expect(gradient.end, Alignment.bottomCenter);
      expect(gradient.colors.first.alpha, 0);
      expect(gradient.colors.last, AppColors.panel);
      expect(tester.getSize(fade).height, AppMetrics.resourceFadeHeight);
      expect(tester.getSize(fade).height, lessThanOrEqualTo(AppSpace.lg));
      expect(tester.getRect(fade).left,
          tester.getRect(viewport).left + AppSpace.sm);
      expect(tester.getRect(fade).right,
          tester.getRect(viewport).right - AppSpace.sm);
      final pointer =
          find.ancestor(of: fade, matching: find.byType(IgnorePointer)).first;
      expect(tester.widget<IgnorePointer>(pointer).ignoring, isTrue);
      expect(tester.getBottomRight(viewport).dy,
          closeTo(tester.getTopLeft(find.byType(GlassSurface)).dy, 0.001));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('遮罩随列表到顶、中间、到底正确切换，拖动后仍可选择素材', (tester) async {
    final scene = await _pumpSidebar(tester);
    final top = find.byKey(const ValueKey('resource-top-fade'));
    final bottom = find.byKey(const ValueKey('resource-bottom-fade'));
    final position = _resourcePosition(tester);
    expect(position.maxScrollExtent, greaterThan(0));
    expect(top, findsNothing);
    expect(bottom, findsOneWidget);
    position.jumpTo(position.maxScrollExtent / 2);
    await tester.pumpAndSettle();
    expect(top, findsOneWidget);
    expect(bottom, findsOneWidget);
    final topGradient =
        (tester.widget<DecoratedBox>(top).decoration as BoxDecoration).gradient!
            as LinearGradient;
    expect(topGradient.colors.first, AppColors.panel);
    expect(topGradient.colors.last.alpha, 0);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(top, findsOneWidget);
    expect(bottom, findsNothing);
    position.jumpTo(position.minScrollExtent);
    await tester.pumpAndSettle();
    expect(top, findsNothing);
    expect(bottom, findsOneWidget);
    await tester.tap(find.text('图 2'));
    await tester.pumpAndSettle();
    expect(scene.model.currentFrameIndex, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('内容不足一屏不显示遮罩，窗口收缩与展开后重新计算边界', (tester) async {
    final scene = await _pumpSidebar(tester, resourceCount: 4);
    final top = find.byKey(const ValueKey('resource-top-fade'));
    final bottom = find.byKey(const ValueKey('resource-bottom-fade'));
    expect(top, findsNothing);
    expect(bottom, findsNothing);
    scene.height.value = 300;
    await tester.pumpAndSettle();
    expect(top, findsNothing);
    expect(bottom, findsOneWidget);
    final position = _resourcePosition(tester);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(top, findsOneWidget);
    expect(bottom, findsNothing);
    scene.height.value = 720;
    await tester.pumpAndSettle();
    expect(top, findsNothing);
    expect(bottom, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('资源数量减少或清空后，不保留旧滚动遮罩', (tester) async {
    final scene = await _pumpSidebar(tester);
    final top = find.byKey(const ValueKey('resource-top-fade'));
    final bottom = find.byKey(const ValueKey('resource-bottom-fade'));
    final position = _resourcePosition(tester);
    position.jumpTo(position.maxScrollExtent / 2);
    await tester.pumpAndSettle();
    expect(top, findsOneWidget);
    expect(bottom, findsOneWidget);
    scene.model.fixture.images
        .removeRange(2, scene.model.fixture.images.length);
    scene.model.setShowBorder(false);
    await tester.pumpAndSettle();
    expect(top, findsNothing);
    expect(bottom, findsNothing);
    scene.model.fixture.images.clear();
    scene.model.setShowBorder(true);
    await tester.pumpAndSettle();
    expect(top, findsNothing);
    expect(bottom, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('进度轨道与边框选项的左右边缘对齐，两端仍可拖到零和完整时长', (tester) async {
    final scene = await _pumpSidebar(tester);
    final slider = find.byType(Slider);
    final sliderBox = tester.renderObject<RenderBox>(slider);
    final theme = SliderTheme.of(tester.element(slider));
    final track = theme.trackShape!.getPreferredRect(
      parentBox: sliderBox,
      sliderTheme: theme,
      isEnabled: true,
    );
    final sliderRect = tester.getRect(slider);
    final optionRect = tester.getRect(find.byType(ToggleBorderBar));
    expect(sliderRect.left + track.left, closeTo(optionRect.left, 0.001));
    expect(sliderRect.left + track.right, closeTo(optionRect.right, 0.001));
    expect(track.width, sliderBox.size.width);
    scene.controller.value = 0.5;
    await tester.pump();
    await tester.drag(slider, const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(scene.controller.value, 0);
    await tester.drag(slider, const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(scene.controller.value, 1);
    expect(find.text('当前时间: 4.00s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('背景颜色折叠为单个选择器，菜单保留五项并更新当前值', (tester) async {
    final semanticsHandle = tester.ensureSemantics();
    final scene = await _pumpSidebar(tester);
    const palette = [
      Colors.transparent,
      Colors.black,
      Colors.white,
      Colors.grey,
      AppColors.previewCyan
    ];
    const labels = ['透明', '黑色', '白色', '灰色', '青色'];
    final selector = find.byKey(const ValueKey('background-color-selector'));
    expect(
        find.descendant(
            of: find.byType(BackgroundColorBar),
            matching: find.byType(TextButton)),
        findsOneWidget);
    expect(find.byType(MenuItemButton), findsNothing);
    expect(tester.getSize(find.byType(BackgroundColorBar)).height,
        AppMetrics.controlHeight);
    for (var index = 0; index < labels.length; index++) {
      await tester.tap(selector);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(5));
      final current = palette.indexOf(scene.model.previewBackgroundColor);
      expect(
          find.descendant(
              of: find.byKey(ValueKey('background-option-$current')),
              matching: find.byIcon(CupertinoIcons.checkmark)),
          findsOneWidget);
      await tester.tap(find.byKey(ValueKey('background-option-$index')));
      await tester.pumpAndSettle();
      expect(scene.model.previewBackgroundColor, palette[index]);
      expect(find.byType(MenuItemButton), findsNothing);
      expect(find.descendant(of: selector, matching: find.text(labels[index])),
          findsOneWidget);
      final semantics = tester.widget<Semantics>(
          find.byKey(const ValueKey('background-color-value')));
      expect(semantics.properties.value, labels[index]);
      final node = tester.getSemantics(selector);
      expect(node.label, '背景颜色');
      expect(node.value, labels[index]);
      expect(node.hasFlag(ui.SemanticsFlag.isButton), isTrue);
      expect(node.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
    }
    semanticsHandle.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('菜单支持空格打开、方向键选择和回车确认，Escape 不改背景', (tester) async {
    final scene = await _pumpSidebar(tester);
    final selector = find.byKey(const ValueKey('background-color-selector'));
    final focus = tester.widget<TextButton>(selector).focusNode!;
    void expectNeutralBorder() {
      final button = tester.widget<TextButton>(selector);
      for (final states in <Set<WidgetState>>[
        {},
        {WidgetState.focused},
        {WidgetState.hovered},
        {WidgetState.focused, WidgetState.hovered},
        {WidgetState.pressed},
      ]) {
        expect(button.style!.side!.resolve(states),
            const BorderSide(color: AppColors.border));
      }
      final material = tester.widget<Material>(
          find.descendant(of: selector, matching: find.byType(Material)).first);
      expect((material.shape! as RoundedRectangleBorder).side,
          const BorderSide(color: AppColors.border));
    }

    focus.requestFocus();
    await tester.pumpAndSettle();
    expectNeutralBorder();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(5));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(scene.model.previewBackgroundColor, Colors.black);
    expect(find.byType(MenuItemButton), findsNothing);
    expect(focus.hasPrimaryFocus, isTrue);
    expectNeutralBorder();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(scene.model.previewBackgroundColor, Colors.black);
    expect(find.byType(MenuItemButton), findsNothing);
    expect(focus.hasPrimaryFocus, isTrue);
    expectNeutralBorder();
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('点击菜单外关闭浮层，不误切换其他设置或背景', (tester) async {
    final scene = await _pumpSidebar(tester);
    await tester.tap(find.byKey(const ValueKey('background-color-selector')));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(5));
    final border = scene.model.showBorder;
    await tester.tap(find.text('显示边框'));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNothing);
    expect(scene.model.previewBackgroundColor, Colors.transparent);
    expect(scene.model.showBorder, border);
    expect(tester.takeException(), isNull);
  });

  testWidgets('素材卡片文字和底部信息保留统一内边距，选中仅改变边框', (tester) async {
    final scene = await _pumpSidebar(tester);
    final metadata = find.byKey(const ValueKey('frame-metadata-0'));
    final card =
        find.ancestor(of: metadata, matching: find.byType(TextButton)).first;
    final cardRect = tester.getRect(card);
    final label = find.descendant(of: metadata, matching: find.text('图 1'));
    final fileSize =
        find.descendant(of: metadata, matching: find.text('1.0KB'));
    expect(tester.getRect(label).left - cardRect.left,
        closeTo(AppSpace.sm, 0.001));
    expect(cardRect.right - tester.getRect(fileSize).right,
        closeTo(AppSpace.sm, 0.001));
    expect(cardRect.bottom - tester.getRect(fileSize).bottom,
        closeTo(AppSpace.sm, 0.001));
    expect(find.descendant(of: metadata, matching: find.byType(Icon)),
        findsNothing);
    expect(tester.widget<TextButton>(card).style!.backgroundColor!.resolve({}),
        AppColors.canvas);
    expect(tester.widget<TextButton>(card).style!.side!.resolve({})!.color,
        AppColors.accent);
    final originalMetadataRect = tester.getRect(metadata);
    await tester.tap(find.text('图 2'));
    await tester.pumpAndSettle();
    expect(scene.model.currentFrameIndex, 1);
    expect(tester.getRect(metadata), originalMetadataRect);
    final secondMetadata = find.byKey(const ValueKey('frame-metadata-1'));
    final secondCard = find
        .ancestor(of: secondMetadata, matching: find.byType(TextButton))
        .first;
    final secondSize =
        find.descendant(of: secondMetadata, matching: find.text('1.0KB'));
    expect(tester.getRect(secondCard).right - tester.getRect(secondSize).right,
        closeTo(AppSpace.sm, 0.001));
    expect(tester.widget<TextButton>(card).style!.side!.resolve({})!.color,
        Colors.transparent);
    expect(
        tester.widget<TextButton>(secondCard).style!.side!.resolve({})!.color,
        AppColors.accent);
    expect(
        tester
            .widget<TextButton>(secondCard)
            .style!
            .backgroundColor!
            .resolve({}),
        AppColors.canvas);
    expect(tester.takeException(), isNull);
  });

  testWidgets('素材详情尚未就绪时仍通过边框更新选中状态，不显示选中勾', (tester) async {
    final scene = await _pumpSidebar(tester, withoutFrameInfo: true);
    final first = find.byKey(const ValueKey('frame-metadata-0'));
    final second = find.byKey(const ValueKey('frame-metadata-1'));
    Color borderOf(Finder metadata) {
      final card =
          find.ancestor(of: metadata, matching: find.byType(TextButton)).first;
      return tester.widget<TextButton>(card).style!.side!.resolve({})!.color;
    }

    expect(borderOf(first), AppColors.accent);
    expect(borderOf(second), Colors.transparent);
    await tester.tap(find.text('图 2'));
    await tester.pumpAndSettle();
    expect(scene.model.currentFrameIndex, 1);
    expect(borderOf(first), Colors.transparent);
    expect(borderOf(second), AppColors.accent);
    expect(
        find.descendant(of: first, matching: find.byType(Icon)), findsNothing);
    expect(
        find.descendant(of: second, matching: find.byType(Icon)), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('每个可见设置组之间都有同款分隔线，图片模式不残留播放分隔线', (tester) async {
    final scene = await _pumpSidebar(tester);
    expect(find.byType(ControlDivider), findsNWidgets(4));
    for (final divider in tester.widgetList<Divider>(find.byType(Divider))) {
      expect(divider.color, AppColors.controlSeparator);
      expect(divider.thickness, AppMetrics.controlDividerThickness);
      expect(divider.height, 1);
    }
    await scene.model.setMode(DisplayMode.showBottom);
    await tester.pump();
    expect(find.byType(ControlDivider), findsNWidgets(2));
    expect(find.text('允许绘制溢出'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('排版仅显示图标，保留语义名称、鼠标提示和原切换回调', (tester) async {
    final scene = await _pumpSidebar(tester);
    final modes = find.byType(DisplayModeBar);
    expect(find.descendant(of: modes, matching: find.byType(Text)),
        findsOneWidget);
    expect(find.text('排版模式'), findsOneWidget);
    for (final label in ['全部', '动画', '图片']) {
      expect(find.text(label), findsNothing);
      final title = label == '全部' ? '显示全部' : '只显示$label';
      expect(find.byTooltip(title), findsOneWidget);
    }
    final icon = tester.widget<Icon>(find.byIcon(previewIcons.image));
    expect(icon.semanticLabel, '只显示图片');
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byTooltip('只显示图片')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('只显示图片'), findsOneWidget);
    await mouse.removePointer();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    scene.controller.repeat();
    await tester.tap(find.byTooltip('只显示图片'));
    await tester.pumpAndSettle();
    expect(scene.model.mode, DisplayMode.showBottom);
    expect(scene.controller.isAnimating, isFalse);
    await tester.tap(find.byTooltip('显示全部'));
    await tester.pumpAndSettle();
    expect(scene.model.mode, DisplayMode.showAll);
    expect(tester.takeException(), isNull);
  });
}

ScrollPosition _resourcePosition(WidgetTester tester) {
  final scrollable = find.descendant(
      of: find.byType(FramesList), matching: find.byType(Scrollable));
  return tester.state<ScrollableState>(scrollable).position;
}

Future<
        ({
          PreviewTestModel model,
          SVGAAnimationController controller,
          ValueNotifier<double> height
        })>
    _pumpSidebar(WidgetTester tester,
        {double height = 720,
        int resourceCount = 8,
        bool withoutFrameInfo = false}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(760, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final fixture = (await tester.runAsync(PreviewFixture.create))!;
  fixture.images.removeRange(resourceCount, fixture.images.length);
  final model = withoutFrameInfo
      ? _MissingFrameInfoModel(fixture)
      : PreviewTestModel(fixture, withMovie: true);
  final controller = SVGAAnimationController(vsync: tester)
    ..videoItem = MovieEntity(params: MovieParams(frames: 80, fps: 20));
  final heightNotifier = ValueNotifier(height);
  addTearDown(() async {
    controller.dispose();
    model.dispose();
    heightNotifier.dispose();
    await fixture.dispose();
  });
  await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
    value: model,
    child: MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
          body: Align(
        alignment: Alignment.topLeft,
        child: ValueListenableBuilder<double>(
          valueListenable: heightNotifier,
          builder: (_, value, child) => SizedBox(
              width: AppMetrics.sidebarWidth, height: value, child: child),
          child: LeftSideScreen(controller: controller),
        ),
      )),
    ),
  ));
  await tester.pumpAndSettle();
  return (model: model, controller: controller, height: heightNotifier);
}

class _MissingFrameInfoModel extends PreviewTestModel {
  _MissingFrameInfoModel(super.fixture) : super(withMovie: true);

  @override
  List<FrameInfo> get frameInfos => [];
  @override
  FrameInfo? get currentFrameInfo => null;
}
