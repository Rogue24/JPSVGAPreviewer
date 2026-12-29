import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/display_mode_transition.dart';
import 'package:svga_previewer/widgets/left_side/frames_list.dart';
import 'package:svga_previewer/widgets/right_side/right_side_screen.dart';
import 'package:svga_previewer/widgets/right_side/svga_preview.dart';
import 'package:svgaplayer_flutter/player.dart';

import '../support/preview_fixture.dart';

const _animationKey = ValueKey('animation-preview-panel');
const _imageKey = ValueKey('image-preview-panel');
const _selectionKey = ValueKey('display-mode-selection');
const _controlsKey = ValueKey('playback-controls-reveal');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final target in [DisplayMode.showTop, DisplayMode.showBottom]) {
    testWidgets('全部切到 $target，保留面板连续扩展、信息栏不跳动', (tester) async {
      final harness = await _pump(tester);
      final kept = target == DisplayMode.showTop ? _animationKey : _imageKey;
      final removed = target == DisplayMode.showTop ? _imageKey : _animationKey;
      final before = tester.getRect(find.byKey(kept));
      final header =
          tester.getRect(find.byKey(const ValueKey('svga-metadata')));
      final selection = tester.getRect(find.byKey(_selectionKey));

      await harness.model.setMode(target);
      await tester.pump();
      expect(tester.getRect(find.byKey(kept)), before);
      await tester.pump(const Duration(milliseconds: 90));
      final middle = tester.getRect(find.byKey(kept));
      expect(middle.height, greaterThan(before.height));
      expect(
          tester.getRect(find.byKey(const ValueKey('svga-metadata'))), header);
      expect(tester.getRect(find.byKey(_selectionKey)).left,
          greaterThan(selection.left));
      expect(_panelOpacity(tester, removed), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      final after = tester.getRect(find.byKey(kept));
      expect(middle.height, lessThan(after.height));
      expect(after.height, closeTo(before.height * 2 + AppSpace.md, 0.001));
      expect(find.byKey(removed), findsNothing);
      expect(find.byKey(removed, skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('单项切回全部，当前面板让出空间，另一个面板轻柔进入', (tester) async {
    final harness = await _pump(tester, mode: DisplayMode.showTop);
    final before = tester.getRect(find.byKey(_animationKey));
    await harness.model.setMode(DisplayMode.showAll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final middle = tester.getRect(find.byKey(_animationKey));
    expect(middle.height, lessThan(before.height));
    expect(_panelOpacity(tester, _imageKey), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(middle.height,
        greaterThan(tester.getRect(find.byKey(_animationKey)).height));
    expect(
        tester.getRect(find.byKey(_imageKey)).top,
        closeTo(tester.getRect(find.byKey(_animationKey)).bottom + AppSpace.md,
            0.001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('两个单项模式交接时面板边界稳定，不先缩成双面板', (tester) async {
    final harness = await _pump(tester, mode: DisplayMode.showTop);
    final before = tester.getRect(find.byKey(_animationKey));
    await harness.model.setMode(DisplayMode.showBottom);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getRect(find.byKey(_animationKey)).height,
        closeTo(before.height, 0.001));
    expect(tester.getRect(find.byKey(_imageKey)).height,
        closeTo(before.height, 0.001));
    expect(_panelOpacity(tester, _animationKey), inExclusiveRange(0, 1));
    expect(_panelOpacity(tester, _imageKey), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_imageKey)), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('播放区收展与预览共用时钟，素材区扩展但底部模式按钮不跳动', (tester) async {
    final harness = await _pump(tester, withMovie: true);
    await _waitForMovie(tester, harness.controller);
    harness.controller.stop();
    await tester.pump();
    final controlsHeight = tester.getSize(find.byKey(_controlsKey)).height;
    final listHeight = tester.getSize(find.byType(FramesList)).height;
    final button = tester.getRect(find.byTooltip('只显示图片'));
    final imageHeight = tester.getSize(find.byKey(_imageKey)).height;
    await tester.tap(find.byTooltip('只显示图片'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getSize(find.byKey(_controlsKey)).height,
        inExclusiveRange(0, controlsHeight));
    expect(tester.getSize(find.byType(FramesList)).height,
        greaterThan(listHeight));
    expect(tester.getRect(find.byTooltip('只显示图片')), button);
    expect(
        tester.getSize(find.byKey(_imageKey)).height, greaterThan(imageHeight));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(_controlsKey)).height, 0);
    expect(tester.takeException(), isNull);
  });

  for (final progress in [0.0, 1.0]) {
    testWidgets('播放区展开时，${(progress * 100).round()}% 端点的圆形滑块完整绘制',
        (tester) async {
      final captureKey = GlobalKey();
      final harness =
          await _pump(tester, withMovie: true, captureKey: captureKey);
      await _waitForMovie(tester, harness.controller);
      harness.controller.stop();
      harness.controller.value = progress;
      await tester.pumpAndSettle();

      final slider = find.byType(Slider);
      final theme = SliderTheme.of(tester.element(slider));
      final track = theme.trackShape!.getPreferredRect(
        parentBox: tester.renderObject<RenderBox>(slider),
        sliderTheme: theme,
        isEnabled: true,
      );
      final thumbRadius =
          theme.thumbShape!.getPreferredSize(true, false).width / 2;
      // 取样轨道外侧的半圆内部，避免仅检查控件尺寸却漏掉祖先的裁剪。
      final point = tester.getTopLeft(slider) +
          Offset(
            progress == 0
                ? track.left - thumbRadius / 2
                : track.right + thumbRadius / 2,
            track.center.dy,
          );
      final thumb = theme.thumbColor!.toARGB32();
      expect(await _pixelAt(tester, captureKey, point), [
        (thumb >> 16) & 0xFF,
        (thumb >> 8) & 0xFF,
        thumb & 0xFF,
        (thumb >> 24) & 0xFF,
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('播放区收展只限制上下，左右保留滑块光晕的绘制空间', (tester) async {
    final harness = await _pump(tester, withMovie: true);
    await _waitForMovie(tester, harness.controller);
    harness.controller.stop();
    await tester.pumpAndSettle();
    final slider = find.byType(Slider);
    final theme = SliderTheme.of(tester.element(slider));
    final overlayRadius =
        theme.overlayShape!.getPreferredSize(true, false).width / 2;
    final clipFinder = find
        .descendant(
            of: find.byKey(_controlsKey), matching: find.byType(ClipRect))
        .first;

    void expectClip() {
      final box = tester.renderObject<RenderClipRect>(clipFinder);
      final clip = box.clipper?.getClip(box.size) ?? Offset.zero & box.size;
      expect(clip.left, lessThanOrEqualTo(-overlayRadius));
      expect(clip.right, greaterThanOrEqualTo(box.size.width + overlayRadius));
      expect(clip.top, 0);
      expect(clip.bottom, box.size.height);
    }

    expectClip();
    final expandedHeight = tester.getSize(clipFinder).height;
    await harness.model.setMode(DisplayMode.showBottom);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(
        tester.getSize(clipFinder).height, inExclusiveRange(0, expandedHeight));
    expectClip();
    await tester.pumpAndSettle();
    expect(tester.getSize(clipFinder).height, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('动画中反向切换继承位置和速度，不跳位或重新从静止起步', (tester) async {
    final mode = ValueNotifier(DisplayMode.showAll);
    DisplayModeMotion? motion;
    await tester.pumpWidget(MaterialApp(
      home: ValueListenableBuilder<DisplayMode>(
        valueListenable: mode,
        builder: (_, value, child) =>
            DisplayModeTransition(mode: value, child: child!),
        child: Builder(builder: (context) {
          motion = DisplayModeTransition.maybeOf(context);
          return const SizedBox.expand();
        }),
      ),
    ));
    mode.value = DisplayMode.showBottom;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final before = motion!.value.selection;
    mode.value = DisplayMode.showAll;
    await tester.pump();
    expect(motion!.value.selection, before);
    await tester.pump(const Duration(milliseconds: 1));
    // 反向受力后的首毫秒仍保有旧方向的惯性，而不是速度直接归零。
    expect(motion!.value.selection, greaterThan(before));
    await tester.pumpAndSettle();
    expect(motion!.value.selection, 0);
    expect(motion!.isAnimating, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    mode.dispose();
  });

  testWidgets('快速来回切换只到达最后目标，尺寸和透明度始终有效', (tester) async {
    final harness = await _pump(tester);
    for (final mode in [
      DisplayMode.showBottom,
      DisplayMode.showTop,
      DisplayMode.showAll,
      DisplayMode.showBottom,
      DisplayMode.showAll,
    ]) {
      await harness.model.setMode(mode);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 45));
      for (final key in [_animationKey, _imageKey]) {
        final panel = find.byKey(key);
        if (panel.evaluate().isNotEmpty) {
          expect(tester.getSize(panel).height, greaterThan(0));
          expect(_panelOpacity(tester, key), inInclusiveRange(0, 1));
        }
      }
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(harness.model.mode, DisplayMode.showAll);
    expect(tester.getSize(find.byKey(_animationKey)).height,
        closeTo(tester.getSize(find.byKey(_imageKey)).height, 0.001));
    expect(_motion(tester).isAnimating, isFalse);
  });

  testWidgets('开启减少动态效果时立即完成几何、选中态与控件变化', (tester) async {
    final harness = await _pump(tester, reduceMotion: true);
    await harness.model.setMode(DisplayMode.showBottom);
    await tester.pump();
    expect(_motion(tester).isAnimating, isFalse);
    expect(_motion(tester).value.selection, 2);
    expect(_motion(tester).value.controls, 0);
    expect(find.byKey(_animationKey), findsNothing);
    expect(_panelOpacity(tester, _imageKey), 1);
    expect(tester.getRect(find.byKey(_selectionKey)).center.dx,
        closeTo(tester.getRect(find.byTooltip('只显示图片')).center.dx, 0.001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('模式按钮的悬停与按压层不会遮住移动的选中底板', (tester) async {
    await _pump(tester);
    final button = tester.widget<TextButton>(find.descendant(
        of: find.byTooltip('显示全部'), matching: find.byType(TextButton)));
    expect(button.style!.backgroundColor!.resolve({WidgetState.hovered}),
        AppColors.hover);
    expect(button.style!.backgroundColor!.resolve({WidgetState.pressed}),
        AppColors.pressed);
    expect(button.style!.backgroundColor!.resolve({}), Colors.transparent);
  });

  testWidgets('过渡途中开启减少动态效果会停止时钟并落到目标', (tester) async {
    final reduced = ValueNotifier(false);
    final mode = ValueNotifier(DisplayMode.showAll);
    DisplayModeMotion? motion;
    await tester.pumpWidget(MaterialApp(
      home: ValueListenableBuilder<bool>(
        valueListenable: reduced,
        builder: (context, value, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: value),
          child: child!,
        ),
        child: ValueListenableBuilder<DisplayMode>(
          valueListenable: mode,
          builder: (_, value, child) =>
              DisplayModeTransition(mode: value, child: child!),
          child: Builder(builder: (context) {
            motion = DisplayModeTransition.maybeOf(context);
            return const SizedBox.expand();
          }),
        ),
      ),
    ));
    mode.value = DisplayMode.showTop;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(motion!.isAnimating, isTrue);
    reduced.value = true;
    await tester.pump();
    expect(motion!.isAnimating, isFalse);
    expect(motion!.value.selection, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    reduced.dispose();
    mode.dispose();
  });

  testWidgets('图片模式再返回保留预览实例、解析结果、进度和素材选择，不自动重播', (tester) async {
    final harness = await _pump(tester, withMovie: true);
    await _waitForMovie(tester, harness.controller);
    harness.controller.stop();
    harness.controller.value = 0.37;
    harness.model.setCurrentFrameIndex(3);
    await tester.pump();
    final preview = tester.state(find.byType(SVGAPreview));
    final movie = harness.controller.videoItem;
    harness.controller.repeat();
    await tester.tap(find.byTooltip('只显示图片'));
    await tester.pumpAndSettle();
    expect(harness.controller.isAnimating, isFalse);
    expect(harness.controller.value, closeTo(0.37, 0.0001));
    await tester.tap(find.byTooltip('只显示动画'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(SVGAPreview)), same(preview));
    expect(harness.controller.videoItem, same(movie));
    expect(harness.controller.value, closeTo(0.37, 0.0001));
    expect(harness.controller.isAnimating, isFalse);
    expect(harness.model.currentFrameIndex, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('动画仍可见的重排不打断正在播放的控制器', (tester) async {
    final harness = await _pump(tester, withMovie: true);
    await _waitForMovie(tester, harness.controller);
    harness.controller.stop();
    harness.controller.value = 0.37;
    final movie = harness.controller.videoItem;
    harness.controller.repeat();
    await tester.tap(find.byTooltip('只显示动画'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(harness.controller.isAnimating, isTrue);
    expect(harness.controller.value, greaterThanOrEqualTo(0.37));
    expect(harness.controller.videoItem, same(movie));
    harness.controller.stop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('缓存为图片模式时不创建隐藏播放器，首次显示才解析', (tester) async {
    final harness =
        await _pump(tester, withMovie: true, mode: DisplayMode.showBottom);
    expect(find.byType(SVGAPreview, skipOffstage: false), findsNothing);
    expect(harness.controller.videoItem, isNull);
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('只显示动画'));
      await tester.pump();
    });
    await _waitForMovie(tester, harness.controller);
    expect(harness.controller.videoItem, isNotNull);
    expect(harness.controller.isAnimating, isTrue);
    harness.controller.stop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('异步解析完成前切到图片模式，不会在隐藏后偷偷播放', (tester) async {
    final decoded = Completer<void>();
    final harness =
        await _pump(tester, withMovie: true, decodeGate: decoded.future);
    expect(harness.controller.videoItem, isNull);
    await tester.tap(find.byTooltip('只显示图片'));
    await tester.pump();
    await tester.runAsync(() async => decoded.complete());
    await _waitForMovie(tester, harness.controller);
    expect(harness.model.mode, DisplayMode.showBottom);
    expect(harness.controller.isAnimating, isFalse);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(380, 300),
    const Size(619, 400),
    const Size(620, 400),
    const Size(760, 600),
    const Size(1280, 800),
    const Size(800, 320),
  ]) {
    testWidgets('$size 及 1.5 倍文字下，六个方向的过渡无布局异常', (tester) async {
      final harness = await _pump(tester, size: size, scale: 1.5);
      for (final mode in [
        DisplayMode.showTop,
        DisplayMode.showBottom,
        DisplayMode.showAll,
        DisplayMode.showBottom,
        DisplayMode.showTop,
        DisplayMode.showAll,
      ]) {
        await harness.model.setMode(mode);
        await tester.pump();
        for (var frame = 0; frame < 8; frame++) {
          await tester.pump(const Duration(milliseconds: 80));
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}

DisplayModeMotion _motion(WidgetTester tester) => DisplayModeTransition.maybeOf(
    tester.element(find.byType(RightSideScreen)))!;

double _panelOpacity(WidgetTester tester, Key key) => tester
    .widget<Opacity>(find
        .ancestor(of: find.byKey(key), matching: find.byType(Opacity))
        .first)
    .opacity;

Future<({PreviewTestModel model, SVGAAnimationController controller})> _pump(
  WidgetTester tester, {
  DisplayMode mode = DisplayMode.showAll,
  bool withMovie = false,
  bool reduceMotion = false,
  Size size = const Size(760, 800),
  double scale = 1,
  Future<void>? decodeGate,
  GlobalKey? captureKey,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final fixture = (await tester.runAsync(PreviewFixture.create))!;
  final model = decodeGate == null
      ? PreviewTestModel(fixture, withMovie: withMovie)
      : _DeferredPreviewModel(fixture, decodeGate);
  await model.setMode(mode);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
    await fixture.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.runAsync(() async {
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
      value: model,
      child: MaterialApp(
        theme: buildAppTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion,
            textScaler: TextScaler.linear(scale),
          ),
          child: captureKey == null
              ? child!
              : RepaintBoundary(key: captureKey, child: child),
        ),
        home: const MyHomePage(),
      ),
    ));
    final context = tester.element(find.byType(RightSideScreen));
    await Future.wait(
        fixture.images.map((file) => precacheImage(FileImage(file), context)));
  });
  return (
    model: model,
    controller:
        tester.widget<RightSideScreen>(find.byType(RightSideScreen)).controller
  );
}

Future<List<int>> _pixelAt(
    WidgetTester tester, GlobalKey key, Offset globalPoint) async {
  return (await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final point = boundary.globalToLocal(globalPoint);
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final index = (point.dy.floor() * image.width + point.dx.floor()) * 4;
      return data!.buffer.asUint8List().sublist(index, index + 4);
    } finally {
      image.dispose();
    }
  }))!;
}

Future<void> _waitForMovie(
    WidgetTester tester, SVGAAnimationController controller) async {
  await tester.runAsync(() async {
    if (controller.videoItem != null) return;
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
  });
  expect(controller.videoItem, isNotNull);
}

/// 显式控制文件读取完成时机，稳定覆盖“解码中切到图片模式”的竞态。
class _DeferredPreviewModel extends PreviewTestModel {
  _DeferredPreviewModel(super.fixture, Future<void> ready)
      : movie = _DeferredMovieFile(fixture.movie, ready),
        super(withMovie: true);
  final File movie;
  @override
  File? get svgaFile => movie;
}

class _DeferredMovieFile implements File {
  _DeferredMovieFile(this.file, this.ready);
  final File file;
  final Future<void> ready;
  @override
  String get path => file.path;
  @override
  Uri get uri => file.uri;
  @override
  Future<Uint8List> readAsBytes() async {
    await ready;
    return file.readAsBytes();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
