// desktop_drop 的公开参数类型来自 cross_file，测试复用其已锁定的传递依赖。
// ignore: depend_on_referenced_packages
import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/right_side/right_side_screen.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

// 只验证 Flutter 入口转发；mock 不代表原生文件对话框或沙盒授权已通过。
void main() {
  testWidgets('打开文件按钮与 ⌘O 共用相同的文件选择和业务入口', (tester) async {
    final original = FilePicker.platform;
    final picker = _Picker();
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = original);
    final model = _RecordingModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
        value: model, child: const MyApp()));
    await tester.tap(find.byTooltip('打开 SVGA 文件  ⌘O'));
    await tester.pump();
    expect(model.opened, ['/test/fixture.svga']);
    expect(picker.type, FileType.custom);
    expect(picker.extensions, ['svga']);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(model.opened, ['/test/fixture.svga', '/test/fixture.svga']);
    picker.cancel = true;
    await tester.tap(find.byTooltip('打开 SVGA 文件  ⌘O'));
    await tester.pump();
    expect(model.opened.length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('标题打开按钮可通过 Tab 聚焦，空格和回车不触发预览播放', (tester) async {
    final original = FilePicker.platform;
    final picker = _Picker();
    FilePicker.platform = picker;
    addTearDown(() => FilePicker.platform = original);
    final model = _RecordingModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
        value: model, child: const MyApp()));
    final controller =
        tester.widget<RightSideScreen>(find.byType(RightSideScreen)).controller;
    controller.videoItem =
        MovieEntity(params: MovieParams(frames: 80, fps: 20));
    controller.value = 0.5;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(Focus.of(tester.element(find.text('打开文件'))).hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(model.opened, ['/test/fixture.svga']);
    expect(controller.isAnimating, isFalse);
    expect(controller.value, 0.5);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(model.opened.length, 2);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(model.opened.length, 3);
    expect(controller.isAnimating, isFalse);
    expect(controller.value, 0.5);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('拖放只接收 SVGA，空拖放安全退出并撤销遮罩', (tester) async {
    final model = _RecordingModel();
    addTearDown(model.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<SVGAViewModel>.value(
        value: model, child: const MyApp()));
    final target = tester.widget<DropTarget>(find.byType(DropTarget));
    for (final name in ['fixture.SVGA', 'ignored.png']) {
      model.setDragging(true);
      target.onDragDone!(DropDoneDetails(
        files: [XFile('/test/$name')],
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      ));
      await tester.pump();
      expect(model.isDragging, isFalse);
    }
    expect(model.opened, ['/test/fixture.SVGA']);
    target.onDragDone!(const DropDoneDetails(
        files: [], localPosition: Offset.zero, globalPosition: Offset.zero));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _RecordingModel extends SVGAViewModel {
  final opened = <String>[];
  @override
  Future<void> processSVGAFile(String filePath) async => opened.add(filePath);
}

class _Picker extends FilePicker {
  bool cancel = false;
  FileType? type;
  List<String>? extensions;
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
    this.type = type;
    extensions = allowedExtensions;
    return cancel
        ? null
        : FilePickerResult([
            PlatformFile(
                name: 'fixture.svga', size: 0, path: '/test/fixture.svga')
          ]);
  }
}
