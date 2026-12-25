import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

import '../support/preview_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(paths, null));

  testWidgets('真实解码产生加载和就绪状态，统计与图片仍来自原有解析流程', (tester) async {
    final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
    addTearDown(fixture.dispose);
    messenger.setMockMethodCallHandler(
        paths, (_) async => fixture.directory.path);
    final document = SVGAViewModel();
    addTearDown(document.dispose);
    final loading = <bool>[];
    document.addListener(() => loading.add(document.isLoading));
    await tester.runAsync(() => document.processSVGAFile(fixture.movie.path));
    expect(loading, contains(true));
    expect(document.isLoading, isFalse);
    expect(document.errorMessage, isNull);
    expect(document.frames.length, fixture.images.length);
    expect(document.totalFrames, 270);
    expect(document.fps, 90);
    expect(document.duration, 3);
    expect(document.frameWidth, 214);
    expect(document.frameInfos.first.width, 32);
    expect(document.frameInfos.first.height, 24);
    expect(document.svgaFileSizeBytes, fixture.movieBytes);
  });

  testWidgets('失败时给出错误状态，重试成功后清除错误且保留预览设置', (tester) async {
    final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
    addTearDown(fixture.dispose);
    messenger.setMockMethodCallHandler(
        paths, (_) async => fixture.directory.path);
    final document = SVGAViewModel()..setShowBorder(false);
    addTearDown(document.dispose);
    await tester.runAsync(() =>
        document.processSVGAFile('${fixture.directory.path}/missing.svga'));
    expect(document.isLoading, isFalse);
    expect(document.errorMessage, isNotNull);
    expect(document.svgaFile, isNull);
    await tester.runAsync(() => document.processSVGAFile(fixture.movie.path));
    expect(document.isLoading, isFalse);
    expect(document.errorMessage, isNull);
    expect(document.frames.length, fixture.images.length);
    expect(document.showBorder, isFalse);
  });

  testWidgets('无内嵌图片的有效文件仍可完成加载，不误报失败', (tester) async {
    final fixture =
        (await tester.runAsync(() => PreviewFixture.create(imageCount: 0)))!;
    addTearDown(fixture.dispose);
    messenger.setMockMethodCallHandler(
        paths, (_) async => fixture.directory.path);
    final document = SVGAViewModel();
    addTearDown(document.dispose);
    await tester.runAsync(() => document.processSVGAFile(fixture.movie.path));
    expect(document.isLoading, isFalse);
    expect(document.errorMessage, isNull);
    expect(document.svgaFile, isNotNull);
    expect(document.totalFrames, 270);
    expect(document.frames, isEmpty);
  });
}
