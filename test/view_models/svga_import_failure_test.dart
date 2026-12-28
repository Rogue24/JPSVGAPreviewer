import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
// 测试只访问自己创建的临时目录。
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

import '../support/preview_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PreviewFixture fixture;
  late SVGAViewModel model;
  late PathProviderPlatform originalProvider;
  late String cachePath;

  setUp(() async {
    fixture = await PreviewFixture.create();
    cachePath = path.join(fixture.directory.path, 'cache');
    originalProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TemporaryPathProvider(cachePath);
    model = SVGAViewModel();
  });

  tearDown(() async {
    model.dispose();
    PathProviderPlatform.instance = originalProvider;
    await fixture.dispose();
  });

  Future<File> movie(String name, {int frames = 20, int fps = 10}) async {
    final png = await fixture.images.first.readAsBytes();
    final item = MovieEntity(
      params: MovieParams(
          viewBoxWidth: 12, viewBoxHeight: 8, frames: frames, fps: fps),
      images: {'image-1.png': png, 'image-2.png': png},
    );
    return File(path.join(fixture.directory.path, name))
        .writeAsBytes(zlib.encode(item.writeToBuffer()));
  }

  List<Object?> snapshot() => [
        model.svgaFile,
        model.currentFileName,
        [...model.frames],
        [...model.frameInfos],
        model.currentFrameIndex,
        model.totalFrames,
        model.fps,
        model.duration,
        model.frameWidth,
        model.frameHeight,
        model.svgaFileSizeBytes,
        model.memoryUsage,
        model.totalFileSizeMB,
      ];

  Future<void> expectPicturesExist(List<File> pictures) async {
    for (final file in pictures) {
      expect(await file.exists(), isTrue);
      expect(await file.length(), greaterThan(0));
    }
  }

  test('损坏文件不会清空原预览、图片、选中项和元数据', () async {
    await model.processSVGAFile((await movie('good.svga')).path);
    model.setCurrentFrameIndex(1);
    final previous = snapshot();
    final pictures = [...model.frames];
    final bad = await File(path.join(fixture.directory.path, 'bad.svga'))
        .writeAsString('not a valid SVGA');

    await model.processSVGAFile(bad.path);

    expect(snapshot(), previous);
    await expectPicturesExist(pictures);
    expect(model.importErrorMessage, contains('无法解析'));
    expect(model.takeImportError(), contains('损坏'));
    expect(model.takeImportError(), isNull);
  });

  test('文件不存在时保留原预览并给出明确原因', () async {
    await model.processSVGAFile((await movie('good.svga')).path);
    final previous = snapshot();

    await model
        .processSVGAFile(path.join(fixture.directory.path, 'missing.svga'));

    expect(snapshot(), previous);
    await expectPicturesExist(model.frames);
    expect(model.importErrorMessage, contains('不存在'));
  });

  test('首次导入损坏文件时保留空态并保存提示供首屏读取', () async {
    final bad = await File(path.join(fixture.directory.path, 'bad.svga'))
        .writeAsString('not a valid SVGA');
    await model.processSVGAFile(bad.path);

    expect(model.svgaFile, isNull);
    expect(model.frames, isEmpty);
    expect(model.importErrorMessage, contains('无法解析'));
  });

  test('无法准备临时目录时不损坏旧图片文件', () async {
    final good = await movie('good.svga');
    await model.processSVGAFile(good.path);
    final previous = snapshot();
    PathProviderPlatform.instance = _DeniedPathProvider();

    await model.processSVGAFile((await movie('new.svga')).path);

    expect(snapshot(), previous);
    await expectPicturesExist(model.frames);
    expect(model.importErrorMessage, contains('访问权限'));
  });

  test('无效动画参数不会替换已打开的有效文件', () async {
    await model.processSVGAFile((await movie('good.svga')).path);
    final previous = snapshot();

    await model.processSVGAFile((await movie('invalid.svga', fps: 0)).path);

    expect(snapshot(), previous);
    expect(model.importErrorMessage, contains('无法解析'));
  });

  test('写入部分新图片后失败，会回收本次目录并保留旧预览', () async {
    await model.processSVGAFile((await movie('good.svga')).path);
    final previous = snapshot();
    final png = await fixture.images.first.readAsBytes();
    final invalidName = '${List.filled(300, 'x').join()}.png';
    final item = MovieEntity(
      params:
          MovieParams(viewBoxWidth: 12, viewBoxHeight: 8, frames: 20, fps: 10),
      images: {'normal.png': png, invalidName: png},
    );
    final input =
        await File(path.join(fixture.directory.path, 'write-failure.svga'))
            .writeAsBytes(zlib.encode(item.writeToBuffer()));

    await model.processSVGAFile(input.path);

    expect(snapshot(), previous);
    await expectPicturesExist(model.frames);
    expect(model.importErrorMessage, contains('无法准备'));
    expect(
        await Directory(path.join(cachePath, 'svga_frames')).list().length, 1);
  });

  test('失败后再次成功导入会清除错误并清理上一份图片目录', () async {
    final good = await movie('good.svga');
    await model.processSVGAFile(good.path);
    final previousFile = model.svgaFile;
    final previousDirectory = Directory(path.dirname(model.frames.first.path));
    await model
        .processSVGAFile(path.join(fixture.directory.path, 'missing.svga'));
    expect(model.importErrorMessage, isNotNull);

    await model.processSVGAFile(good.path);

    expect(model.importErrorMessage, isNull);
    expect(model.svgaFile, isNot(same(previousFile)));
    expect(model.svgaFile!.path, good.path);
    expect(model.frames, hasLength(2));
    await expectPicturesExist(model.frames);
    expect(await previousDirectory.exists(), isFalse);
    expect(
        await Directory(path.join(cachePath, 'svga_frames')).list().length, 1);
  });

  for (final fail in [false, true]) {
    test('较早的延迟${fail ? '失败' : '成功'}不会覆盖最新导入', () async {
      final first = await movie('first.svga');
      final latest = await movie('latest.svga', frames: 40);
      final delayed = _DelayedPathProvider(cachePath);
      PathProviderPlatform.instance = delayed;
      final pending = model.processSVGAFile(first.path);
      await delayed.requested.future;
      await model.processSVGAFile(latest.path);
      final previous = snapshot();

      if (fail) {
        delayed.pathResult.completeError(const PathAccessException(
            'test path', OSError('denied by test', 13)));
      } else {
        delayed.pathResult.complete(cachePath);
      }
      await pending;

      expect(snapshot(), previous);
      expect(model.currentFileName, 'latest.svga');
      expect(model.totalFrames, 40);
      expect(model.importErrorMessage, isNull);
      await expectPicturesExist(model.frames);
      expect(await Directory(path.join(cachePath, 'svga_frames')).list().length,
          1);
    });
  }

  test('清空状态会取消尚未完成的导入', () async {
    final good = await movie('good.svga');
    final delayed = _DelayedPathProvider(cachePath);
    PathProviderPlatform.instance = delayed;
    final pending = model.processSVGAFile(good.path);
    await delayed.requested.future;

    await model.clearState();
    delayed.pathResult.complete(cachePath);
    await pending;

    expect(model.svgaFile, isNull);
    expect(model.frames, isEmpty);
    expect(model.importErrorMessage, isNull);
  });

  test('模型已销毁时忽略未完成导入的失败', () async {
    final good = await movie('good.svga');
    final delayed = _DelayedPathProvider(cachePath);
    PathProviderPlatform.instance = delayed;
    final pending = model.processSVGAFile(good.path);
    await delayed.requested.future;
    final disposedModel = model;
    disposedModel.dispose();
    model = SVGAViewModel(); // teardown 仅销毁仍有效的模型。
    delayed.pathResult.completeError(
        const PathAccessException('test path', OSError('denied by test', 13)));

    await expectLater(pending, completes);
  });
}

class _TemporaryPathProvider extends PathProviderPlatform {
  _TemporaryPathProvider(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

class _DeniedPathProvider extends PathProviderPlatform {
  @override
  Future<String?> getTemporaryPath() async => throw const PathAccessException(
      'test path', OSError('denied by test', 13));
}

class _DelayedPathProvider extends PathProviderPlatform {
  _DelayedPathProvider(this.path);
  final String path;
  final requested = Completer<void>();
  final pathResult = Completer<String?>();
  bool _first = true;
  @override
  Future<String?> getTemporaryPath() {
    if (_first) {
      _first = false;
      requested.complete();
      return pathResult.future;
    }
    return Future.value(path);
  }
}
