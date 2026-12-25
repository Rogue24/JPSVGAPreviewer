import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('真实首页空状态和打开文件入口可用', (tester) async {
    final model = SVGAViewModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(
        ChangeNotifierProvider.value(value: model, child: const MyApp()));
    expect(find.text('SVGA 预览器'), findsOneWidget);
    expect(find.text('动画预览'), findsOneWidget);
    expect(find.text('图片资源预览'), findsOneWidget);
    expect(find.byTooltip('打开 SVGA 文件  ⌘O'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('最小窗口的素材面板可打开，并通过 Escape 返回', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(380, 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final model = SVGAViewModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(
        ChangeNotifierProvider.value(value: model, child: const MyApp()));
    expect(find.text('排版模式'), findsNothing);
    await tester.tap(find.text('素材与控制'));
    await tester.pump();
    expect(find.text('关闭面板'), findsNothing); // 图标按钮通过 tooltip 命名。
    expect(find.byTooltip('关闭面板'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byTooltip('关闭面板'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
