import 'dart:convert';
import 'dart:io';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

/// 自包含的测试素材，不依赖开发者电脑上的 myring.svga 或临时提取目录。
class PreviewFixture {
  PreviewFixture._(this.directory, this.movie, this.images);
  final Directory directory;
  final File movie;
  final List<File> images;

  static Future<PreviewFixture> create() async {
    final directory = await Directory.systemTemp.createTemp('svga-ui-test-');
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
    );
    final images = <File>[];
    for (var index = 0; index < 8; index++) {
      images.add(await File('${directory.path}/resource-$index.png')
          .writeAsBytes(png));
    }
    final movie =
        await File('${directory.path}/fixture.svga').writeAsBytes(zlib.encode(
      MovieEntity(
              params: MovieParams(
                  viewBoxWidth: 240, viewBoxHeight: 240, frames: 80, fps: 20))
          .writeToBuffer(),
    ));
    return PreviewFixture._(directory, movie, images);
  }

  Future<void> dispose() => directory.delete(recursive: true);
}

class PreviewTestModel extends SVGAViewModel {
  PreviewTestModel(this.fixture,
      {this.withMovie = false, this.name = '测试动画.svga'});
  final PreviewFixture fixture;
  final bool withMovie;
  final String name;
  int _selected = 0;

  @override
  String? get currentFileName => name;
  @override
  File? get svgaFile => withMovie ? fixture.movie : null;
  @override
  List<File> get frames => fixture.images;
  @override
  List<FrameInfo> get frameInfos => fixture.images
      .map((file) => FrameInfo(
            file: file,
            fileSizeBytes: 1024,
            memoryUsageMB: 0.01,
            width: 1,
            height: 1,
          ))
      .toList();
  @override
  int get currentFrameIndex => _selected;
  @override
  File? get currentFrame => frames[_selected];
  @override
  FrameInfo? get currentFrameInfo => frameInfos[_selected];
  @override
  void setCurrentFrameIndex(int index) {
    if (index < 0 || index >= frames.length) return;
    _selected = index;
    notifyListeners();
  }

  @override
  int get totalFrames => 80;
  @override
  double get fps => 20;
  @override
  double get duration => 4;
  @override
  int get frameWidth => 240;
  @override
  int get frameHeight => 240;
  @override
  double get memoryUsage => 2.3;
  @override
  double get totalFileSizeMB => 0.6;
  @override
  String get svgaFileSizeText => '260.3KB';
}
