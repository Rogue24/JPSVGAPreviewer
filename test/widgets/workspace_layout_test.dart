import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/left_side/frames_list.dart';
import 'package:svga_previewer/widgets/right_side/frame_preview.dart';
import 'package:svga_previewer/widgets/right_side/svga_preview.dart';

import '../support/preview_fixture.dart';

void main() {
  for (final size in [
    const Size(900, 620),
    const Size(1200, 800),
    const Size(1440, 900)
  ]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets(
          '${size.width.toInt()}×${size.height.toInt()}，文字 $scale 倍：信息和所有排版可达且不溢出',
          (tester) async {
        final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
        final document = ReadyPreviewDocument(fixture,
            displayName: '${'很长的中文动画文件名称' * 8}.svga');
        addTearDown(document.dispose);
        addTearDown(fixture.dispose);
        final controller =
            await mountPreview(tester, document, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        expect(find.text('打开 SVGA'), findsOneWidget);
        expect(find.textContaining('总帧数'), findsOneWidget);
        expect(find.textContaining('图片内存（估算）'), findsNWidgets(2));
        expect(tester.getSize(find.byType(FramesList)).width,
            lessThanOrEqualTo(PreviewTheme.sidebarWidth));

        await document.setMode(DisplayMode.showTop);
        await tester.pump();
        expect(find.byType(FramePreview), findsNothing);
        expect(tester.widget<SVGAPreview>(find.byType(SVGAPreview)).controller,
            same(controller));
        expect(tester.takeException(), isNull);

        await document.setMode(DisplayMode.showBottom);
        await tester.pump();
        expect(find.byType(SVGAPreview), findsNothing);
        expect(find.byType(FramePreview), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets('窗口缩放与预览选项变化不替换播放器或重置播放进度', (tester) async {
    final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
    final document = ReadyPreviewDocument(fixture);
    addTearDown(document.dispose);
    addTearDown(fixture.dispose);
    final controller = await mountPreview(tester, document);
    final video = controller.videoItem;
    controller.value = 0.5;
    document.setCurrentFrameIndex(1);
    document.setShowBorder(false);
    document.setAllowDrawingOverflow(false);
    document.setPreviewBackgroundColor(Colors.white);
    tester.view.physicalSize = const Size(900, 620);
    await tester.pump();

    expect(controller.value, 0.5);
    expect(controller.videoItem, same(video));
    expect(document.currentFrameIndex, 1);
    expect(tester.widget<SVGAPreview>(find.byType(SVGAPreview)).controller,
        same(controller));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('素材方向键选择并滚入可见区域，元数据编号同步', (tester) async {
    final fixture =
        (await tester.runAsync(() => PreviewFixture.create(imageCount: 30)))!;
    final document = ReadyPreviewDocument(fixture);
    addTearDown(document.dispose);
    addTearDown(fixture.dispose);
    await mountPreview(tester, document, size: const Size(900, 620));
    await tester.tap(find.text('图 1'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(document.currentFrameIndex, 1);
    expect(find.text('图片  2 / 30'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(document.currentFrameIndex, 29);
    expect(find.text('图 30'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('仅画布获得焦点时空格切换播放，不劫持其他控件', (tester) async {
    final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
    final document = ReadyPreviewDocument(fixture);
    addTearDown(document.dispose);
    addTearDown(fixture.dispose);
    final controller = await mountPreview(tester, document);
    final canvas = find.bySemanticsLabel('动画画布');
    await tester.tap(canvas);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(controller.isAnimating, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.isAnimating, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.isAnimating, isFalse);
    document.markLoading(true);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.isAnimating, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
