import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/left_side/svga_control_bar.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

void main() {
  testWidgets('首帧从零秒开始，并保留两位小数', (tester) async {
    await _pumpControlBar(tester);

    expect(find.text('当前帧: 1 / 60'), findsOneWidget);
    expect(find.text('当前时间: 0.00s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('进度轨道下移但不新增布局高度，旧系统播放按钮也为圆形浅色图标', (tester) async {
    await _pumpControlBar(tester);
    final slider = find.byType(Slider);
    final box = tester.renderObject<RenderBox>(slider);
    final theme = SliderTheme.of(tester.element(slider));
    final track = theme.trackShape!.getPreferredRect(
      parentBox: box,
      sliderTheme: theme,
      isEnabled: true,
    );
    expect(
        track.center.dy, box.size.height / 2 + AppMetrics.progressTrackOffset);
    final play = find.byType(IconButton);
    final row = find.ancestor(of: play, matching: find.byType(Row)).first;
    final divider = find.byType(ControlDivider);
    final toggle = find.byType(DesktopToggle);
    expect(
        tester.getRect(slider).top, closeTo(tester.getRect(row).bottom, 0.001));
    expect(tester.getRect(divider).top,
        closeTo(tester.getRect(slider).bottom, 0.001));
    expect(
        tester.getSize(find.byType(SVGAControlBar)).height,
        closeTo(
            tester.getSize(row).height +
                box.size.height +
                tester.getSize(divider).height +
                tester.getSize(toggle).height,
            0.001));
    final button = tester.widget<IconButton>(play);
    expect(button.style!.shape!.resolve({}), isA<CircleBorder>());
    expect(button.style!.foregroundColor!.resolve({}), AppColors.onAccent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('帧数与时间字体一致，仅数字颜色不同', (tester) async {
    await _pumpControlBar(tester);

    final frameText = tester.widget<Text>(find.text('当前帧: 1 / 60'));
    final timeText = tester.widget<Text>(find.text('当前时间: 0.00s'));
    final frameSpan = frameText.textSpan! as TextSpan;
    final timeSpan = timeText.textSpan! as TextSpan;
    final frameValue = frameSpan.children!.single as TextSpan;
    final timeValue = timeSpan.children!.single as TextSpan;

    expect(frameSpan.style, timeSpan.style);
    expect(frameSpan.style!.fontSize, 11);
    expect(frameValue.style!.fontSize, 11);
    expect(timeValue.style!.fontSize, 11);
    expect(frameValue.style!.fontWeight, FontWeight.w600);
    expect(frameValue.style!.fontFeatures, timeValue.style!.fontFeatures);
    expect(frameValue.style!.color, AppColors.frameValue);
    expect(timeValue.style!.color, AppColors.timeValue);
    expect(timeValue.style!.color, isNot(frameValue.style!.color));
    expect(AppColors.timeValue.g, greaterThan(AppColors.timeValue.b));
    expect(
        (AppColors.timeValue.computeLuminance() + 0.05) /
            (AppColors.control.computeLuminance() + 0.05),
        greaterThanOrEqualTo(4.5));
    expect(
      frameValue.style!.copyWith(color: timeValue.style!.color),
      timeValue.style,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('根据动画自身的帧率计算时间并四舍五入', (tester) async {
    final controller = await _pumpControlBar(tester, frames: 90, fps: 30);

    controller.value = 40 / 90;
    await tester.pump();

    expect(find.text('当前帧: 41 / 90'), findsOneWidget);
    expect(find.text('当前时间: 1.33s'), findsOneWidget);

    controller.value = 41 / 90;
    await tester.pump();

    expect(find.text('当前帧: 42 / 90'), findsOneWidget);
    expect(find.text('当前时间: 1.37s'), findsOneWidget);
  });

  testWidgets('时间和滑块跟随播放进度，不被画面帧取整', (tester) async {
    final controller = await _pumpControlBar(tester);

    controller.value = 0.5;
    await tester.pump();
    expect(find.text('当前时间: 1.50s'), findsOneWidget);

    controller.value = 0.51;
    await tester.pump();
    expect(find.text('当前帧: 31 / 60'), findsOneWidget);
    expect(find.text('当前时间: 1.53s'), findsOneWidget);
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.max, 1);
    expect(slider.value, 0.51);
  });

  testWidgets('播放时更新时间，暂停后保持不变', (tester) async {
    final controller = await _pumpControlBar(tester);

    await tester.tap(find.byType(IconButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(controller.isAnimating, isTrue);
    expect(find.text('当前帧: 21 / 60'), findsOneWidget);
    expect(find.text('当前时间: 1.00s'), findsOneWidget);

    await tester.tap(find.byType(IconButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(controller.isAnimating, isFalse);
    expect(find.text('当前时间: 1.00s'), findsOneWidget);
  });

  testWidgets('循环播放后时间随进度归零', (tester) async {
    final controller = await _pumpControlBar(tester);

    await tester.tap(find.byType(IconButton));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    expect(find.text('当前帧: 1 / 60'), findsOneWidget);
    expect(find.text('当前时间: 0.00s'), findsOneWidget);
    controller.stop();
  });

  testWidgets('点击滑块可暂停播放，并同步显示定位时间', (tester) async {
    final controller = await _pumpControlBar(tester);

    await tester.tap(find.byType(IconButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(tester.getCenter(find.byType(Slider)));
    await tester.pump();

    expect(controller.isAnimating, isFalse);
    expect(find.text('当前帧: 31 / 60'), findsOneWidget);
    expect(find.text('当前时间: 1.50s'), findsOneWidget);
  });

  testWidgets('拖到末尾时滑块到达100%并显示完整时长', (tester) async {
    final controller = await _pumpControlBar(tester);

    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pump();

    expect(controller.currentFrame, 59);
    expect(controller.value, 1);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
    expect(find.text('当前帧: 60 / 60'), findsOneWidget);
    expect(find.text('当前时间: 3.00s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('270帧90 FPS动画拖到底显示3.00s', (tester) async {
    final controller = await _pumpControlBar(tester, frames: 270, fps: 90);

    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pump();

    expect(controller.value, 1);
    expect(controller.currentFrame, 269);
    expect(find.text('当前帧: 270 / 270'), findsOneWidget);
    expect(find.text('当前时间: 3.00s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('拖到末尾后可从头重新播放', (tester) async {
    final controller = await _pumpControlBar(tester);

    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pump();
    await tester.tap(find.byType(IconButton));
    await tester.pump();

    expect(controller.isAnimating, isTrue);
    expect(find.text('当前帧: 1 / 60'), findsOneWidget);
    expect(find.text('当前时间: 0.00s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('当前时间: 1.00s'), findsOneWidget);
    controller.stop();
  });

  testWidgets('从终点往回拖动时恢复对应的进度和时间', (tester) async {
    final controller = await _pumpControlBar(tester);

    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(Slider)));
    await tester.pump();

    expect(controller.value, 0.5);
    expect(find.text('当前帧: 31 / 60'), findsOneWidget);
    expect(find.text('当前时间: 1.50s'), findsOneWidget);
  });

  testWidgets('未指定帧率时与播放器一样使用20 FPS', (tester) async {
    final controller = await _pumpControlBar(tester, fps: 0);

    controller.value = 0.5;
    await tester.pump();

    expect(find.text('当前时间: 1.50s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('切换动画后重置时间并使用新帧率', (tester) async {
    final controller = await _pumpControlBar(tester);
    controller.value = 0.5;
    await tester.pump();
    expect(find.text('当前时间: 1.50s'), findsOneWidget);

    controller.videoItem = _movie(frames: 24, fps: 12);
    await tester.pump();
    expect(find.text('当前帧: 1 / 24'), findsOneWidget);
    expect(find.text('当前时间: 0.00s'), findsOneWidget);

    controller.value = 0.5;
    await tester.pump();
    expect(find.text('当前时间: 1.00s'), findsOneWidget);
  });

  testWidgets('尚未加载动画时显示零帧和零秒', (tester) async {
    await _pumpControlBar(tester, loadMovie: false);

    expect(find.text('当前帧: 0 / 0'), findsOneWidget);
    expect(find.text('当前时间: 0.00s'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('单帧动画也能显示从零到完整时长的进度', (tester) async {
    final controller = await _pumpControlBar(tester, frames: 1, fps: 30);
    expect(find.text('当前时间: 0.00s'), findsOneWidget);

    controller.value = 1;
    await tester.pump();

    expect(find.text('当前帧: 1 / 1'), findsOneWidget);
    expect(find.text('当前时间: 0.03s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('200宽侧栏在长时间和放大字体下不溢出', (tester) async {
    final controller = await _pumpControlBar(
      tester,
      frames: 200000,
      fps: 20,
      textScale: 1.5,
    );

    controller.value = 0.5;
    await tester.pump();

    expect(find.text('当前帧: 100001 / 200000'), findsOneWidget);
    expect(find.text('当前时间: 5000.00s'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

MovieEntity _movie({required int frames, required int fps}) {
  return MovieEntity(params: MovieParams(frames: frames, fps: fps));
}

Future<SVGAAnimationController> _pumpControlBar(
  WidgetTester tester, {
  int frames = 60,
  int fps = 20,
  bool loadMovie = true,
  double textScale = 1,
}) async {
  final viewModel = SVGAViewModel();
  final controller = SVGAAnimationController(vsync: tester);
  addTearDown(() {
    controller.dispose();
    viewModel.dispose();
  });
  if (loadMovie) {
    controller.videoItem = _movie(frames: frames, fps: fps);
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SVGAControlBar(viewModel: viewModel, controller: controller),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return controller;
}
