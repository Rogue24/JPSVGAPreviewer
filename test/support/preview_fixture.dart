import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/right_side/svga_preview.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

/// Generated test-only PNG/SVGA files, never production placeholders.
class PreviewFixture {
  PreviewFixture(this.directory, this.movie, this.images, this.movieBytes);
  final Directory directory;
  final File movie;
  final List<FrameInfo> images;
  final int movieBytes;

  static Future<PreviewFixture> create({int imageCount = 4}) async {
    final directory =
        await Directory.systemTemp.createTemp('svga-workspace-test-');
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 32, 24),
        ui.Paint()..color = const ui.Color(0xFF9661FF));
    final picture = recorder.endRecording();
    final image = await picture.toImage(32, 24);
    final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
    final png = encoded!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
    final resources = <FrameInfo>[];
    final movieImages = <String, List<int>>{};
    for (var index = 0; index < imageCount; index++) {
      final file = File('${directory.path}/image_$index.png');
      await file.writeAsBytes(png);
      resources.add(FrameInfo(
          file: file,
          fileSizeBytes: png.length,
          memoryUsageMB: 32 * 24 * 4 / (1024 * 1024),
          width: 32,
          height: 24));
      movieImages['image_$index'] = png;
    }
    final entity = MovieEntity(
      params: MovieParams(
          viewBoxWidth: 214, viewBoxHeight: 214, frames: 270, fps: 90),
      images: movieImages,
    );
    final bytes = zlib.encode(entity.writeToBuffer());
    final movie = File('${directory.path}/fixture.svga');
    await movie.writeAsBytes(bytes);
    return PreviewFixture(directory, movie, resources, bytes.length);
  }

  Future<void> dispose() => directory.delete(recursive: true);
}

/// Model boundary fake for deterministic UI assertions. Decoder correctness is
/// exercised separately with SVGAViewModel and the same valid fixture files.
class ReadyPreviewDocument extends SVGAViewModel {
  ReadyPreviewDocument(this.fixture, {this.displayName = '示例动画.svga'});
  final PreviewFixture fixture;
  final String displayName;
  int _selection = 0;
  bool _busy = false;

  void markLoading(bool value) {
    _busy = value;
    notifyListeners();
  }

  @override
  bool get isLoading => _busy;
  @override
  File get svgaFile => fixture.movie;
  @override
  String get currentFileName => displayName;
  @override
  List<File> get frames => fixture.images.map((info) => info.file).toList();
  @override
  List<FrameInfo> get frameInfos => fixture.images;
  @override
  int get currentFrameIndex => _selection;
  @override
  File? get currentFrame =>
      fixture.images.isEmpty ? null : fixture.images[_selection].file;
  @override
  FrameInfo? get currentFrameInfo =>
      fixture.images.isEmpty ? null : fixture.images[_selection];
  @override
  int get frameWidth => 214;
  @override
  int get frameHeight => 214;
  @override
  int get totalFrames => 270;
  @override
  double get fps => 90;
  @override
  double get duration => 3;
  @override
  int get svgaFileSizeBytes => fixture.movieBytes;
  @override
  String get svgaFileSizeText =>
      '${(fixture.movieBytes / 1024).toStringAsFixed(1)}KB';
  @override
  double get totalFileSizeMB =>
      fixture.images.fold<int>(0, (sum, info) => sum + info.fileSizeBytes) /
      (1024 * 1024);
  @override
  double get memoryUsage =>
      fixture.images.fold<double>(0, (sum, info) => sum + info.memoryUsageMB);

  @override
  void setCurrentFrameIndex(int index) {
    if (index < 0 || index >= fixture.images.length) return;
    _selection = index;
    notifyListeners();
  }
}

Future<SVGAAnimationController> mountPreview(
  WidgetTester tester,
  ReadyPreviewDocument document, {
  ui.Size size = const ui.Size(1200, 800),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  late SVGAAnimationController controller;
  await tester.runAsync(() async {
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
      value: document,
      child: const MyApp(),
    ));
    controller =
        tester.widget<SVGAPreview>(find.byType(SVGAPreview)).controller;
    if (controller.videoItem == null) {
      // The decoder has real file IO. Yield without advancing the fake ticker.
      for (var attempt = 0;
          attempt < 100 && controller.videoItem == null;
          attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
    }
    expect(controller.videoItem, isNotNull);
    controller.stop();
  });
  await tester.pump();
  return controller;
}
