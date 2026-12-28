import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/services/preview_export_service.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/right_side/animation_preview.dart';
import 'package:svga_previewer/widgets/left_side/svga_control_bar.dart';
import 'package:svga_previewer/widgets/right_side/frame_preview.dart';
import 'package:svgaplayer_flutter/proto/svga.pb.dart' show SpriteEntity;
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

import '../support/preview_fixture.dart';

void main() {
  late PreviewFixture fixture;
  late PreviewTestModel model;
  late SVGAAnimationController controller;
  final saves = <MethodCall>[];

  setUp(() async {
    fixture = await PreviewFixture.create();
    // 非正方形画布，使用真正的 SVGA 播放器绘制器验证导出。
    final movie = MovieEntity(
      params:
          MovieParams(viewBoxWidth: 24, viewBoxHeight: 10, frames: 80, fps: 20),
      sprites: [
        SpriteEntity(
          imageKey: 'paint',
          frames: List.generate(80, (_) => FrameEntity()),
        ),
      ],
    );
    await fixture.movie.writeAsBytes(zlib.encode(movie.writeToBuffer()));
    model = PreviewTestModel(fixture, withMovie: true);
    saves.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PreviewExportService.channel, (call) async {
      saves.add(call);
      return null; // 模拟系统窗口取消。
    });
  });

  tearDown(() async {
    controller.dispose();
    model.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PreviewExportService.channel, null);
    await fixture.dispose();
  });

  Future<void> mount(WidgetTester tester,
      {bool image = false, bool controls = false}) async {
    controller = SVGAAnimationController(vsync: tester);
    await tester.runAsync(() async {
      final loaded = Completer<void>();
      void listener() {
        if (controller.videoItem != null && !loaded.isCompleted) {
          loaded.complete();
        }
      }

      controller.addListener(listener);
      await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
        value: model,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: image
                ? const FramePreview()
                : Column(children: [
                    Expanded(child: AnimationPreview(controller: controller)),
                    if (controls)
                      SVGAControlBar(viewModel: model, controller: controller),
                  ]),
          ),
        ),
      ));
      try {
        if (!image) await loaded.future.timeout(const Duration(seconds: 10));
      } finally {
        controller.removeListener(listener);
      }
    });
    if (!image) {
      controller.videoItem!.dynamicItem.setDynamicDrawer((canvas, frame) {
        canvas.drawRect(
          const Rect.fromLTWH(-10, -10, 22, 40),
          Paint()
            ..color =
                frame == 20 ? const Color(0xFFFF0000) : const Color(0xFF00FF00),
        );
      }, 'paint');
    }
    await tester.pump();
  }

  Future<void> openAnimation(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('animation-context-target')),
        buttons: kSecondaryMouseButton);
    await tester.pump();
    expect(find.text('是否保存该帧到本地'), findsOneWidget);
  }

  testWidgets('右键暂停在当前帧，关闭菜单不续播', (tester) async {
    await mount(tester);
    expect(controller.isAnimating, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    await openAnimation(tester);
    final frame = controller.currentFrame;
    expect(controller.isAnimating, isFalse);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('是否保存该帧到本地'), findsNothing);
    expect(controller.currentFrame, frame);
    expect(controller.isAnimating, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('右键暂停同时刷新侧栏播放图标，进度不变', (tester) async {
    await mount(tester, controls: true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byTooltip('暂停'), findsOneWidget);
    final progress = controller.value;
    await openAnimation(tester);
    expect(controller.value, progress);
    expect(find.byTooltip('播放'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('程序继续播放或修改进度时自动关闭菜单', (tester) async {
    await mount(tester);
    await openAnimation(tester);
    controller.repeat();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('是否保存该帧到本地'), findsNothing);
    await openAnimation(tester);
    controller.value = 0.75;
    await tester.pump();
    expect(find.text('是否保存该帧到本地'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('原尺寸透明 PNG：不带底色和边框，裁掉溢出，保存锁定帧', (tester) async {
    await mount(tester);
    model.setPreviewBackgroundColor(Colors.white);
    model.setAllowDrawingOverflow(true);
    controller.stop();
    controller.value = 0.25; // 第 21 帧，动态绘制红色。
    await tester.pump();
    final imageWidget = tester.widget<SVGAImage>(find.byType(SVGAImage));
    final key = imageWidget.key! as GlobalKey;
    expect(PreviewExportService.canCapture(key, controller), isTrue);
    await tester.runAsync(() async {
      final pending =
          PreviewExportService.captureAnimationFrame(key, controller);
      controller.value = 0.5; // 异步 PNG 编码前已记录画面，不应变成绿色。
      final bytes = await pending;
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 24);
      expect(frame.image.height, 10);
      final data =
          (await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final pixels = data.buffer.asUint8List();
      expect(pixels.sublist(0, 4), [255, 0, 0, 255]); // 没有圆角或边框。
      expect(pixels.sublist((5 * 24 + 20) * 4, (5 * 24 + 20) * 4 + 4),
          [0, 0, 0, 0]);
      frame.image.dispose();
      codec.dispose();
    });
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('动画保存菜单传递 PNG 与帧号，取消系统保存仍暂停', (tester) async {
    await mount(tester);
    controller.stop();
    controller.value = 1;
    await tester.pump();
    await openAnimation(tester);
    await tester.tap(find.text('是否保存该帧到本地'));
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && saves.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();
    expect(saves, hasLength(1));
    expect(saves.single.method, 'savePNG');
    final arguments = saves.single.arguments as Map;
    expect(arguments['suggestedName'], '测试动画_frame_0080.png');
    expect((arguments['bytes'] as Uint8List).take(8),
        [137, 80, 78, 71, 13, 10, 26, 10]);
    expect(controller.isAnimating, isFalse);
    expect(controller.currentFrame, 79);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (animationName, imageName, expectedName) in [
    ('测试动画.svga', 'resource-0.png', '测试动画_image_resource-0.png'),
    ('myring.svga', '002-01-1.png', 'myring_image_002-01-1.png'),
  ]) {
    testWidgets('图片保存原字节且默认命名为 $expectedName，取消后关闭菜单', (tester) async {
      model.dispose();
      model = PreviewTestModel(fixture, withMovie: true, name: animationName);
      await tester.runAsync(() async {
        final targetPath = '${fixture.directory.path}/$imageName';
        if (fixture.images.first.path != targetPath) {
          fixture.images[0] = await fixture.images.first.copy(targetPath);
        }
      });
      await mount(tester, image: true);
      await tester.tap(find.byKey(const ValueKey('image-context-target')),
          buttons: kSecondaryMouseButton);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.text('是否保存到本地'));
        for (var i = 0; i < 100 && saves.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(saves, hasLength(1));
        final arguments = saves.single.arguments as Map;
        expect(arguments['suggestedName'], expectedName);
        expect(arguments['bytes'], await fixture.images.first.readAsBytes());
      });
      await tester.pump();
      expect(find.text('是否保存到本地'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('动画自然播放不会自动关闭图片菜单', (tester) async {
    await mount(tester, image: true);
    controller.videoItem = MovieEntity(
      params:
          MovieParams(viewBoxWidth: 24, viewBoxHeight: 10, frames: 80, fps: 20),
    );
    controller.repeat();
    await tester.tap(find.byKey(const ValueKey('image-context-target')),
        buttons: kSecondaryMouseButton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('是否保存到本地'), findsOneWidget);
    expect(controller.isAnimating, isTrue);
    controller.stop();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('切换图片立即关闭旧图片菜单', (tester) async {
    await mount(tester, image: true);
    await tester.tap(find.byKey(const ValueKey('image-context-target')),
        buttons: kSecondaryMouseButton);
    await tester.pump();
    expect(find.text('是否保存到本地'), findsOneWidget);
    model.setCurrentFrameIndex(1);
    await tester.pump();
    expect(find.text('是否保存到本地'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
