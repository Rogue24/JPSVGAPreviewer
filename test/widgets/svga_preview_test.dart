import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/right_side/svga_preview.dart';
import 'package:svgaplayer_flutter/proto/svga.pb.dart' show SpriteEntity;
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

void main() {
  testWidgets('到达100%时保留最后一帧画面，不自动清屏', (tester) async {
    final controller = SVGAAnimationController(vsync: tester);
    final viewModel = SVGAViewModel();
    final captureKey = GlobalKey();
    Directory? fixtureDirectory;
    addTearDown(() async {
      controller.dispose();
      viewModel.dispose();
      await fixtureDirectory?.delete(recursive: true);
    });
    await tester.runAsync(() async {
      final loaded = Completer<void>();
      void onLoaded() {
        if (controller.videoItem != null && !loaded.isCompleted) {
          loaded.complete();
        }
      }

      controller.addListener(onLoaded);
      fixtureDirectory = await Directory.systemTemp.createTemp('svga-preview-');
      final movie = MovieEntity(
        params: MovieParams(
          viewBoxWidth: 20,
          viewBoxHeight: 20,
          frames: 270,
          fps: 90,
        ),
        sprites: [
          SpriteEntity(
            imageKey: 'test-frame',
            frames: List.generate(270, (_) => FrameEntity()),
          ),
        ],
      );
      final file = File('${fixtureDirectory!.path}/test.svga');
      await file.writeAsBytes(zlib.encode(movie.writeToBuffer()));
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: viewModel,
          child: MaterialApp(
            home: Center(
              child: RepaintBoundary(
                key: captureKey,
                child: SVGAPreview(
                  controller: controller,
                  file: file,
                  preferredSize: const Size(20, 20),
                ),
              ),
            ),
          ),
        ),
      );
      try {
        await loaded.future.timeout(const Duration(seconds: 10));
      } finally {
        controller.removeListener(onLoaded);
      }
    });
    controller.stop();
    controller.videoItem!.dynamicItem.setDynamicDrawer((canvas, frame) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 20, 20),
        Paint()..color = const Color(0xFFFF0000),
      );
    }, 'test-frame');

    controller.value = 0.5;
    await tester.pump();
    expect(await _centerPixel(tester, captureKey), [255, 0, 0, 255]);

    controller.value = 1;
    await tester.pump();
    expect(controller.currentFrame, 269);
    expect(await _centerPixel(tester, captureKey), [255, 0, 0, 255]);
    expect(tester.widget<SVGAImage>(find.byType(SVGAImage)).clearsAfterStop,
        isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<List<int>> _centerPixel(WidgetTester tester, GlobalKey key) async {
  return (await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    final offset = ((image.height ~/ 2) * image.width + image.width ~/ 2) * 4;
    final pixel = bytes.sublist(offset, offset + 4);
    image.dispose();
    return pixel;
  }))!;
}
