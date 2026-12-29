import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/right_side/svga_info_bar.dart';

double contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  return a > b ? (a + 0.05) / (b + 0.05) : (b + 0.05) / (a + 0.05);
}

void main() {
  test('石墨灰表面与蓝色强调统一来自语义主题，窗口保持不透明', () {
    final theme = buildAppTheme();
    final colors = theme.colorScheme;
    expect(theme.scaffoldBackgroundColor, AppColors.window);
    expect(AppColors.window.a, 1);
    expect(colors.primary, AppColors.accent);
    expect(colors.secondary, AppColors.accentText);
    expect(colors.primaryContainer, AppColors.selection);
    expect(colors.surfaceContainer, AppColors.panel);
    expect(colors.surfaceContainerHighest, AppColors.control);
    expect(colors.surfaceTint, Colors.transparent);
  });

  test('静态深色表面上三级文字均至少达到 4.5 比 1', () {
    // 验证项目自定义色值；不代表动态原生玻璃在所有背景下的实机对比度。
    for (final background in [
      AppColors.window,
      AppColors.panel,
      AppColors.elevated,
      AppColors.control,
      AppColors.glassSolid,
    ]) {
      for (final foreground in [
        AppColors.text,
        AppColors.secondary,
        AppColors.muted,
      ]) {
        expect(
            contrastRatio(foreground, background), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('滑轨、焦点和开关轮廓与控制表面至少达到 3 比 1', () {
    final theme = buildAppTheme();
    expect(theme.sliderTheme.inactiveTrackColor, AppColors.sliderTrack);
    expect(theme.sliderTheme.thumbColor, AppColors.onAccent);
    for (final color in [
      AppColors.sliderTrack,
      AppColors.accent,
      AppColors.controlOutline,
    ]) {
      expect(contrastRatio(color, AppColors.control), greaterThanOrEqualTo(3));
      expect(
          contrastRatio(color, AppColors.glassSolid), greaterThanOrEqualTo(3));
    }
  });

  test('选中按钮在悬停和按下时保持蓝色层级及可读文字', () {
    final style = desktopButtonStyle(selected: true);
    for (final entry in {
      <WidgetState>{}: AppColors.selection,
      {WidgetState.hovered}: AppColors.selectionHover,
      {WidgetState.pressed}: AppColors.selectionPressed,
    }.entries) {
      final background = style.backgroundColor!.resolve(entry.key)!;
      expect(background, entry.value);
      expect(contrastRatio(AppColors.accentText, background),
          greaterThanOrEqualTo(4.5));
    }
    expect(style.side!.resolve({WidgetState.focused})!.width, 2);
  });

  test('播放主按钮为蓝底白图标，保留禁用状态', () {
    final style = desktopButtonStyle(prominent: true);
    expect(style.backgroundColor!.resolve({}), AppColors.accentFill);
    expect(style.foregroundColor!.resolve({}), AppColors.onAccent);
    expect(contrastRatio(AppColors.onAccent, AppColors.accentFill),
        greaterThanOrEqualTo(4.5));
    expect(style.backgroundColor!.resolve({WidgetState.disabled}),
        AppColors.panel);
    expect(style.foregroundColor!.resolve({WidgetState.disabled}),
        AppColors.muted);
  });

  for (final width in [380.0, 760.0]) {
    testWidgets('顶部使用装饰性 emoji，$width 宽度下打开入口仍可用', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final model = SVGAViewModel();
      addTearDown(model.dispose);
      var opened = 0;
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: model,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: SVGAInfoBar(onOpenFile: () => opened++)),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('🎬'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.film), findsNothing);
      expect(tester.getSize(find.byKey(const ValueKey('svga-file-icon'))),
          const Size(AppMetrics.fileIconExtent, AppMetrics.fileIconExtent));
      await tester.tap(find.byTooltip('打开 SVGA 文件  ⌘O'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
