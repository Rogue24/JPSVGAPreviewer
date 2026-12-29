import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/services/native_glass_service.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/app_surface.dart';
import 'package:svga_previewer/widgets/common/native_glass_surface.dart';
import 'package:svga_previewer/widgets/home_screen.dart';

void main() {
  late NativeGlassController capabilities;
  late SVGAViewModel model;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    capabilities = NativeGlassController(platform: TargetPlatform.macOS);
    model = SVGAViewModel();
  });
  tearDown(() {
    capabilities.dispose();
    model.dispose();
  });

  Future<void> mount(WidgetTester tester, NativeGlassCapabilities value,
      {bool highContrast = false}) async {
    capabilities.value = value;
    await tester.pumpWidget(NativeGlassScope(
      controller: capabilities,
      child: ChangeNotifierProvider.value(
        value: model,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
              builder: (context) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(highContrast: highContrast),
                    child: const MyHomePage(),
                  )),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  LinearGradient gradient(WidgetTester tester) => (tester
          .widget<DecoratedBox>(find.descendant(
              of: find.byType(WindowBackground),
              matching: find.byType(DecoratedBox)))
          .decoration as BoxDecoration)
      .gradient! as LinearGradient;

  Color panelColor(WidgetTester tester, PanelSurface panel) {
    final decoration = tester
        .widget<DecoratedBox>(find
            .descendant(
                of: find.byWidget(panel), matching: find.byType(DecoratedBox))
            .first)
        .decoration as BoxDecoration;
    return decoration.color!;
  }

  void expectSolidPanels(WidgetTester tester) {
    final panels = tester.widgetList<PanelSurface>(find.byType(PanelSurface));
    expect(panels, hasLength(3));
    for (final panel in panels) {
      expect(panelColor(tester, panel), panel.color);
      expect(panelColor(tester, panel).a, 1);
    }
  }

  testWidgets('整窗毛玻璃独立于 macOS 26 控件能力，根染色加深但保留透明度', (tester) async {
    await mount(
        tester, const NativeGlassCapabilities(windowFrostedSupported: true));
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        Colors.transparent);
    for (final color in gradient(tester).colors) {
      expect(color.a, inInclusiveRange(0.65, 0.72));
      expect(color.r, lessThan(0.15));
      expect(color.g, lessThan(0.15));
      expect(color.b, lessThan(0.15));
    }
    // 原生深色材质不在 Widget 测试中绘制，实际透色与文字可读性需实机验收。
    expect(tester.takeException(), isNull);
  });

  test('白色背板样本经过染色后明显压暗，同时仍保留背景透色', () {
    // 只验证额外染色层的数学合成，不替代 AppKit 动态材质的实机验收。
    for (final tint in [AppColors.frostedWindow, AppColors.frostedWindowTop]) {
      final onWhite = Color.alphaBlend(tint, Colors.white);
      final onBlack = Color.alphaBlend(tint, Colors.black);
      expect(onWhite.computeLuminance(), lessThan(0.16));
      final primaryTextContrast = (AppColors.text.computeLuminance() + 0.05) /
          (onWhite.computeLuminance() + 0.05);
      expect(primaryTextContrast, greaterThanOrEqualTo(4.5));
      expect(tint.a, lessThan(0.75));
      expect(onWhite.r - onBlack.r, greaterThan(0.25));
    }
  });

  testWidgets('三个面板共享窗口磨砂，叠加染色不会重新遮住材质', (tester) async {
    await mount(
        tester, const NativeGlassCapabilities(windowFrostedSupported: true));
    final panels = tester.widgetList<PanelSurface>(find.byType(PanelSurface));
    expect(panels, hasLength(3));
    final sidebar =
        panels.singleWhere((panel) => panel.color == AppColors.panel);
    expect(panelColor(tester, sidebar), AppColors.frostedSidebar);
    for (final key in ['animation-preview-panel', 'image-preview-panel']) {
      final preview = tester.widget<PanelSurface>(find.byKey(ValueKey(key)));
      expect(preview.color, AppColors.canvas);
      expect(panelColor(tester, preview), AppColors.frostedCanvas);
    }
    for (final panel in panels) {
      expect(panel.blendsWithWindow, isTrue);
      final color = panelColor(tester, panel);
      expect(color.a, inInclusiveRange(0.1, 0.25));
      for (final base in gradient(tester).colors) {
        final combinedTint = Color.alphaBlend(color, base);
        expect(combinedTint.a, inInclusiveRange(0.70, 0.78));
      }
    }
    expect(model.previewBackgroundColor, Colors.transparent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('未知宿主保持原有不透明背景', (tester) async {
    await mount(tester, const NativeGlassCapabilities());
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppColors.window);
    expect(gradient(tester).colors,
        [AppColors.panel, AppColors.window, AppColors.window]);
    expectSolidPanels(tester);
  });

  for (final mode in [
    'reduceTransparency',
    'increaseContrast',
    'flutterHighContrast'
  ]) {
    testWidgets('$mode 恢复实体深色背景', (tester) async {
      await mount(
          tester,
          NativeGlassCapabilities(
            windowFrostedSupported: true,
            reduceTransparency: mode == 'reduceTransparency',
            increaseContrast: mode == 'increaseContrast',
          ),
          highContrast: mode == 'flutterHighContrast');
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          AppColors.window);
      expect(gradient(tester).colors.every((color) => color.a == 1), isTrue);
      expectSolidPanels(tester);
    });
  }

  testWidgets('材质降级切换不重建页面或播放器所属的 HomeScreen 状态', (tester) async {
    await mount(
        tester, const NativeGlassCapabilities(windowFrostedSupported: true));
    final page = tester.state(find.byType(MyHomePage));
    final home = tester.state(find.byType(HomeScreen));
    model.setPreviewBackgroundColor(Colors.white);
    await tester.pumpAndSettle();
    capabilities.value = const NativeGlassCapabilities(
        windowFrostedSupported: true, reduceTransparency: true);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(MyHomePage)), same(page));
    expect(tester.state(find.byType(HomeScreen)), same(home));
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppColors.window);
    expectSolidPanels(tester);
    expect(model.previewBackgroundColor, Colors.white);
    capabilities.value =
        const NativeGlassCapabilities(windowFrostedSupported: true);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(HomeScreen)), same(home));
    expect(model.previewBackgroundColor, Colors.white);
    final panels = tester.widgetList<PanelSurface>(find.byType(PanelSurface));
    for (final panel in panels) {
      expect(panelColor(tester, panel), panel.frostedColor);
    }
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        Colors.transparent);
  });
}
