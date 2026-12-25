import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/preview_theme.dart';

class _TestSignal extends ValueNotifier<int> {
  _TestSignal() : super(0);
  bool get subscribed => hasListeners;
}

class _SignalOnMount extends StatefulWidget {
  const _SignalOnMount(this.signal);
  final ValueNotifier<int> signal;
  @override
  State<_SignalOnMount> createState() => _SignalOnMountState();
}

class _SignalOnMountState extends State<_SignalOnMount> {
  @override
  void initState() {
    super.initState();
    widget.signal.value = 1;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  test('主要按钮渐变的两个端点均满足普通文字 4.5:1 对比目标', () {
    final foreground = PreviewTheme.text.computeLuminance();
    for (final color in [
      PreviewTheme.accentFill,
      PreviewTheme.accentButtonHighlight
    ]) {
      final background = color.computeLuminance();
      expect(
          (foreground + 0.05) / (background + 0.05), greaterThanOrEqualTo(4.5));
    }
  });

  test('画布同时约束宽高，保持比例，非法和零尺寸不产生 NaN', () {
    expect(fitPreviewSize(const Size(100, 50), const Size(200, 40)),
        const Size(80, 40));
    expect(fitPreviewSize(const Size(50, 100), const Size(40, 200)),
        const Size(40, 80));
    expect(fitPreviewSize(Size.zero, const Size(200, 200)), Size.zero);
    expect(fitPreviewSize(const Size(100, 50), const Size(double.infinity, 40)),
        Size.zero);
  });

  testWidgets('播放器在挂载期间重置时，UI 监听延后到安全阶段刷新', (tester) async {
    final signal = _TestSignal();
    addTearDown(signal.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Column(children: [
      PlaybackBuilder(
          animation: signal, builder: (_) => Text('value=${signal.value}')),
      _SignalOnMount(signal),
    ])));
    await tester.pump();
    expect(find.text('value=1'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(signal.subscribed, isFalse);
  });

  testWidgets('减少透明效果移除渐变，不创建任何背景滤镜', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final appearance = NativeUiBridge();
    addTearDown(appearance.dispose);
    await appearance.setReduceTransparency(true);
    await tester.pumpWidget(ChangeNotifierProvider<NativeUiBridge>.value(
      value: appearance,
      child: MaterialApp(
          theme: PreviewTheme.dark,
          home: const PreviewSurface(glass: true, child: Text('控制面板'))),
    ));
    final surface = tester.widget<DecoratedBox>(find
        .descendant(
            of: find.byType(PreviewSurface),
            matching: find.byType(DecoratedBox))
        .first);
    expect((surface.decoration as BoxDecoration).gradient, isNull);
    expect((surface.decoration as BoxDecoration).color!.alpha, 255);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
