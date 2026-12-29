import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/widgets/common/scroll_edge_fade.dart';

void main() {
  for (final edges in [
    (top: false, bottom: false),
    (top: true, bottom: false),
    (top: false, bottom: true),
    (top: true, bottom: true),
  ]) {
    testWidgets('透明蒙版 $edges：只淡出内容，不添加固定深色底', (tester) async {
      final boundaryKey = GlobalKey();
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: SizedBox(
              width: 80,
              height: 160,
              child: ScrollEdgeFade(
                fadeTop: edges.top,
                fadeBottom: edges.bottom,
                child: const ColoredBox(color: Color(0xFFFF0000)),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final pixels = (await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        try {
          return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        } finally {
          image.dispose();
        }
      }))!;
      int alpha(int y) => pixels.getUint8((y * 80 + 40) * 4 + 3);
      expect(alpha(80), 255);
      expect(alpha(0), edges.top ? lessThan(10) : 255);
      expect(alpha(159), edges.bottom ? lessThan(10) : 255);
      // 真实 alpha 为零时才能露出任意颜色的磨砂底，而不是画一条深色渐变。
      final fade = tester.widget<ScrollEdgeFade>(find.byType(ScrollEdgeFade));
      final samples = [
        for (final fraction in [0.125, 0.375, 0.625, 0.875])
          (fade.extent * fraction).floor(),
      ];
      for (var index = 1; index < samples.length; index++) {
        if (edges.top) {
          expect(alpha(samples[index - 1]), lessThan(alpha(samples[index])));
        }
        if (edges.bottom) {
          expect(alpha(159 - samples[index - 1]),
              lessThan(alpha(159 - samples[index])));
        }
      }
      final mask = tester.widget<ShaderMask>(find.byType(ShaderMask));
      expect(mask.blendMode, BlendMode.dstIn);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('可视区很矮时限制渐隐长度，不产生交叉或布局异常', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 80,
          height: 24,
          child: ScrollEdgeFade(
            fadeTop: true,
            fadeBottom: true,
            child: ColoredBox(color: Color(0xFFFF0000)),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
