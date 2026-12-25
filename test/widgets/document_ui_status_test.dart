import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

class _StatusDocument extends SVGAViewModel {
  _StatusDocument({this.loading = false, this.error});
  final bool loading;
  final String? error;
  @override
  bool get isLoading => loading;
  @override
  String? get errorMessage => error;
}

void main() {
  testWidgets('加载状态明确显示且打开/播放按钮不重复触发操作', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final document = _StatusDocument(loading: true);
    addTearDown(document.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
        value: document, child: const MyApp()));
    await tester.pump();
    expect(find.text('正在加载 SVGA'), findsOneWidget);
    expect(
        tester
            .widget<DesktopButton>(
                find.widgetWithText(DesktopButton, '打开 SVGA'))
            .onPressed,
        isNull);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('解析失败显示恢复入口，而不是只留下空白画布', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final document = _StatusDocument(error: '测试文件无法解析');
    addTearDown(document.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
        value: document, child: const MyApp()));
    await tester.pump();
    expect(find.text('无法加载动画'), findsOneWidget);
    expect(find.text('测试文件无法解析'), findsOneWidget);
    expect(find.text('重新选择文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('仅图片模式发生加载错误时也提供明确恢复入口', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final document = _StatusDocument(error: '测试文件无法解析');
    addTearDown(document.dispose);
    await document.setMode(DisplayMode.showBottom);
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
        value: document, child: const MyApp()));
    await tester.pump();
    expect(find.text('无法加载图片资源'), findsOneWidget);
    expect(find.text('测试文件无法解析'), findsOneWidget);
    expect(find.text('重新选择文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
