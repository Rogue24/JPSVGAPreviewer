import 'dart:async';
import 'dart:io';

// 已锁定的 desktop_drop 回调参数类型。
// ignore: depend_on_referenced_packages
import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// 测试使用独立临时目录，不触碰运行中的 App 缓存。
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/right_side/right_side_screen.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

import '../support/preview_fixture.dart';

void main() {
  late PreviewFixture fixture;
  late SVGAViewModel model;
  late PathProviderPlatform previousProvider;
  late FilePicker previousPicker;
  late _Picker picker;

  setUp(() async {
    fixture = await PreviewFixture.create();
    model = SVGAViewModel();
    previousProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance =
        _TemporaryPathProvider(fixture.directory.path);
    previousPicker = FilePicker.platform;
    picker = _Picker();
    FilePicker.platform = picker;
  });

  tearDown(() async {
    model.dispose();
    PathProviderPlatform.instance = previousProvider;
    FilePicker.platform = previousPicker;
    await fixture.dispose();
  });

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
      value: model,
      child: const MyApp(),
    ));
    await tester.pump();
  }

  Future<void> dismissSnackBar(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('首屏建立前的导入错误显示一次，普通重建不重复提示', (tester) async {
    model.reportImportError('无法解析 SVGA 文件，文件可能已损坏或格式不受支持。');
    await mount(tester);

    expect(find.textContaining('文件可能已损坏'), findsOneWidget);
    expect(model.importErrorMessage, isNull);
    await dismissSnackBar(tester);
    expect(find.byType(SnackBar), findsNothing);
    model.setShowBorder(false);
    await tester.pump();
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('同一种错误再次发生仍然提示', (tester) async {
    await mount(tester);
    for (var i = 0; i < 2; i++) {
      model.reportImportError('SVGA 文件已不存在，请重新选择文件。');
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('文件已不存在'), findsOneWidget);
      await dismissSnackBar(tester);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('错误展示前状态已清空时，不补发过期提示', (tester) async {
    await mount(tester);
    model.reportImportError('过期的导入错误');
    await model.clearState();
    await tester.pump();
    await tester.pump();

    expect(find.text('过期的导入错误'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('模型替换后只监听新模型，不展示旧模型的错误', (tester) async {
    await mount(tester);
    final previousModel = model;
    addTearDown(previousModel.dispose);
    model = SVGAViewModel();
    await mount(tester);

    previousModel.reportImportError('旧模型的错误');
    await tester.pump();
    await tester.pump();
    expect(find.text('旧模型的错误'), findsNothing);

    model.reportImportError('新模型的错误');
    await tester.pump();
    await tester.pump();
    expect(find.text('新模型的错误'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('选择器抛出异常时有提示，取消选择不提示错误', (tester) async {
    await mount(tester);
    picker.error = PlatformException(code: 'picker_failed');
    await tester.tap(find.byTooltip('打开 SVGA 文件  ⌘O'));
    await tester.pump();
    await tester.pump();
    expect(find.text('无法打开文件选择器，请重试。'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await dismissSnackBar(tester);
    picker.error = null;
    await tester.tap(find.byTooltip('打开 SVGA 文件  ⌘O'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(model.svgaFile, isNull);
  });

  testWidgets('拖入损坏文件通过共用的导入失败提示反馈', (tester) async {
    await mount(tester);
    final drop = tester.widget<DropTarget>(find.byType(DropTarget));
    await tester.runAsync(() async {
      final reported = Completer<void>();
      void listener() {
        if (model.importErrorMessage != null && !reported.isCompleted) {
          reported.complete();
        }
      }

      model.addListener(listener);
      try {
        final bad = await File('${fixture.directory.path}/bad.svga')
            .writeAsString('not a valid SVGA');
        drop.onDragDone!(DropDoneDetails(
          files: [XFile(bad.path)],
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ));
        await reported.future.timeout(const Duration(seconds: 10));
      } finally {
        model.removeListener(listener);
      }
    });
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('文件可能已损坏'), findsOneWidget);
    expect(model.svgaFile, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('导入失败不重置旧动画，成功重开同一路径才重载', (tester) async {
    late SVGAAnimationController controller;

    Future<void> waitForVideo(bool Function() loaded) async {
      if (loaded()) return;
      final ready = Completer<void>();
      void listener() {
        if (loaded() && !ready.isCompleted) ready.complete();
      }

      controller.addListener(listener);
      try {
        await ready.future.timeout(const Duration(seconds: 10));
      } finally {
        controller.removeListener(listener);
      }
    }

    // 文件 I/O、首帧加载和等待回调处在同一个真实异步区间。
    await tester.runAsync(() async {
      await model.processSVGAFile(fixture.movie.path);
      await mount(tester);
      controller = tester
          .widget<RightSideScreen>(find.byType(RightSideScreen))
          .controller;
      await waitForVideo(() => controller.videoItem != null);
    });
    controller.stop();
    controller.value = 0.5;
    final previousVideo = controller.videoItem;
    final previousFile = model.svgaFile;
    await tester.pump();
    await tester.runAsync(() async {
      final bad = await File('${fixture.directory.path}/bad.svga')
          .writeAsString('not a valid SVGA');
      await model.processSVGAFile(bad.path);
    });
    await tester.pump();
    await tester.pump();

    expect(model.svgaFile, same(previousFile));
    expect(controller.videoItem, same(previousVideo));
    expect(controller.value, 0.5);
    expect(controller.isAnimating, isFalse);
    expect(find.textContaining('文件可能已损坏'), findsOneWidget);

    await tester.runAsync(() async {
      final replacement = MovieEntity(
        params: MovieParams(
            viewBoxWidth: 240, viewBoxHeight: 240, frames: 100, fps: 20),
      );
      await fixture.movie
          .writeAsBytes(zlib.encode(replacement.writeToBuffer()));
      await model.processSVGAFile(fixture.movie.path);
      await tester.pump();
      await waitForVideo(() => controller.videoItem?.params.frames == 100);
    });
    await tester.pump();

    expect(model.svgaFile, isNot(same(previousFile)));
    expect(controller.videoItem, isNot(same(previousVideo)));
    expect(controller.videoItem!.params.frames, 100);
    expect(model.importErrorMessage, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _TemporaryPathProvider extends PathProviderPlatform {
  _TemporaryPathProvider(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

class _Picker extends FilePicker {
  Object? error;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    if (error != null) throw error!;
    return null;
  }
}
