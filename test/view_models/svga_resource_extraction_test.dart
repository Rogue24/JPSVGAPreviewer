import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
// 测试替换已锁定的 path_provider 平台接口，避免使用 App 的真实缓存目录。
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

import '../support/preview_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PreviewFixture fixture;
  late Directory cacheDirectory;
  late SVGAViewModel model;
  late PathProviderPlatform originalPathProvider;
  late List<File> protectedFiles;
  final protectedBytes = utf8.encode('仅用于测试，不能被覆盖');

  setUp(() async {
    fixture = await PreviewFixture.create();
    cacheDirectory =
        await Directory(path.join(fixture.directory.path, 'cache')).create();
    final framesRoot =
        await Directory(path.join(cacheDirectory.path, 'svga_frames')).create();
    final siblingDirectory =
        await Directory(path.join(framesRoot.path, 'svga_frames_backup'))
            .create();
    protectedFiles = [];
    for (final directory in [
      fixture.directory,
      cacheDirectory,
      framesRoot,
      siblingDirectory,
    ]) {
      protectedFiles.add(await File(path.join(directory.path, 'outside.png'))
          .writeAsBytes(protectedBytes));
    }
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TemporaryPathProvider(cacheDirectory.path);
    model = SVGAViewModel();
  });

  tearDown(() async {
    model.dispose();
    PathProviderPlatform.instance = originalPathProvider;
    await fixture.dispose();
  });

  Future<void> importImages(Iterable<String> resourceNames) async {
    final png = await fixture.images.first.readAsBytes();
    final movie = MovieEntity(
      params: MovieParams(viewBoxWidth: 1, viewBoxHeight: 1, frames: 1, fps: 1),
      images: {for (final name in resourceNames) name: png},
    );
    await fixture.movie.writeAsBytes(zlib.encode(movie.writeToBuffer()));
    await model.processSVGAFile(fixture.movie.path);
  }

  Future<void> expectProtectedFilesUnchanged() async {
    for (final file in protectedFiles) {
      expect(await file.readAsBytes(), protectedBytes,
          reason: '资源提取不应覆盖 ${file.path}');
    }
  }

  test('正常资源保持原文件名、顺序和图片信息', () async {
    const names = ['002-01-1', '有空格 图片.png', 'hero..png'];
    await importImages(names);

    final framesPath = path.join(cacheDirectory.path, 'svga_frames');
    expect(model.currentFileName, path.basename(fixture.movie.path));
    expect(model.frames.map((file) => path.basename(file.path)), names);
    expect(model.frameInfos, hasLength(names.length));
    expect(model.totalFrames, 1);
    for (final info in model.frameInfos) {
      expect(path.isWithin(framesPath, info.file.path), isTrue);
      expect(info.width, 1);
      expect(info.height, 1);
      expect(info.fileSizeBytes, greaterThan(0));
      expect(await info.file.exists(), isTrue);
    }
    await expectProtectedFilesUnchanged();
  });

  const unsafeNames = {
    '上级目录': '../outside.png',
    '跨两级目录': '../../outside.png',
    '名称前缀相似的相邻目录': '../svga_frames_backup/outside.png',
    'POSIX 绝对路径': '/outside.png',
    'Windows 绝对路径': r'C:\outside.png',
    'Windows 正斜杠绝对路径': 'C:/outside.png',
    'Windows 盘符相对路径': 'C:outside.png',
    'UNC 路径': r'\\server\share\outside.png',
    '反斜杠上级目录': r'..\outside.png',
    '正斜杠子目录': 'nested/outside.png',
    '反斜杠子目录': r'nested\outside.png',
    '子目录中的上级路径': 'nested/../outside.png',
    '当前目录前缀': './outside.png',
    '当前目录': '.',
    '上级目录本身': '..',
    '空资源名': '',
    '空字符': 'outside\u0000.png',
    '尾部正斜杠': 'outside.png/',
    '尾部反斜杠': 'outside.png\\',
  };

  for (final entry in unsafeNames.entries) {
    test('${entry.key}资源被跳过，不覆盖目录外文件或影响正常资源', () async {
      await importImages(['outside.png', entry.value]);

      final framesPath = path.join(cacheDirectory.path, 'svga_frames');
      expect(model.currentFileName, path.basename(fixture.movie.path));
      await expectProtectedFilesUnchanged();
      expect(model.frames, hasLength(1));
      expect(model.frameInfos, hasLength(1));
      expect(path.isWithin(framesPath, model.frames.single.path), isTrue);
      expect(path.basename(model.frames.single.path), 'outside.png');
      final extracted = await model.frames.single.parent.list().toList();
      expect(
          extracted.map((file) => path.basename(file.path)), ['outside.png']);
    });
  }

  test('只有不安全资源时不提取图片，也不清空已加载的动画信息', () async {
    await importImages(unsafeNames.values);

    expect(model.currentFileName, path.basename(fixture.movie.path));
    expect(model.totalFrames, 1);
    expect(model.frames, isEmpty);
    expect(model.frameInfos, isEmpty);
    final directories =
        await Directory(path.join(cacheDirectory.path, 'svga_frames'))
            .list()
            .where((entry) =>
                entry is Directory &&
                path.basename(entry.path).startsWith('import_'))
            .toList();
    expect(directories, hasLength(1));
    expect(await Directory(directories.single.path).list().toList(), isEmpty);
    await expectProtectedFilesUnchanged();
  });
}

class _TemporaryPathProvider extends PathProviderPlatform {
  _TemporaryPathProvider(this.path);

  final String path;

  @override
  Future<String?> getTemporaryPath() async => path;
}
