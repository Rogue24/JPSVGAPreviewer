import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/right_side/svga_preview.dart';

import '../support/preview_fixture.dart';

void main() {
  testWidgets('五种背景色和两个开关保留原值，不重置素材选择和播放进度', (tester) async {
    final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
    final document = ReadyPreviewDocument(fixture);
    addTearDown(document.dispose);
    addTearDown(fixture.dispose);
    final controller = await mountPreview(tester, document);
    final video = controller.videoItem;
    controller.value = 0.5;
    document.setCurrentFrameIndex(1);
    await tester.pump();
    for (final entry in <String, Color>{
      '透明': Colors.transparent,
      '黑色': Colors.black,
      '白色': Colors.white,
      '灰色': Colors.grey,
      '紫色': Colors.deepPurpleAccent.shade100,
    }.entries) {
      final swatch = find.byTooltip(entry.key);
      await tester.ensureVisible(swatch);
      await tester.tap(swatch);
      await tester.pump();
      expect(document.previewBackgroundColor, entry.value);
      expect(controller.value, 0.5);
      expect(controller.videoItem, same(video));
      expect(document.currentFrameIndex, 1);
    }
    final switches = find.byType(DesktopSwitch);
    await tester.ensureVisible(switches.first);
    await tester.tap(switches.first);
    await tester.pump();
    expect(document.allowDrawingOverflow, isFalse);
    await tester.ensureVisible(switches.last);
    await tester.tap(switches.last);
    await tester.pump();
    expect(document.showBorder, isFalse);
    expect(controller.videoItem, same(video));
    expect(controller.value, 0.5);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('文字分段控件进入图片模式时停止播放，并沿用已有缓存键', (tester) async {
    final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
    final document = ReadyPreviewDocument(fixture);
    addTearDown(document.dispose);
    addTearDown(fixture.dispose);
    final controller = await mountPreview(tester, document);
    controller.repeat();
    await tester.pump();
    expect(controller.isAnimating, isTrue);
    await tester.ensureVisible(find.text('图片'));
    await tester.tap(find.text('图片'));
    await tester.pumpAndSettle();
    expect(document.mode, DisplayMode.showBottom);
    expect(controller.isAnimating, isFalse);
    expect(find.byType(SVGAPreview), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('user_mode'),
        'showBottom');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
