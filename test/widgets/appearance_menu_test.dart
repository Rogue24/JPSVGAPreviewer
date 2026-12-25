import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';

import '../support/preview_fixture.dart';

void main() {
  testWidgets('外观菜单在按钮下方打开，切换实体表面不重载文件，Esc 关闭后焦点可用', (tester) async {
    final fixture = (await tester.runAsync(() => PreviewFixture.create()))!;
    final document = ReadyPreviewDocument(fixture);
    addTearDown(document.dispose);
    addTearDown(fixture.dispose);
    final controller = await mountPreview(tester, document);
    final video = controller.videoItem;
    controller.value = 0.5;
    final toolbar = find.byTooltip('外观设置');
    await tester.tap(toolbar);
    await tester.pumpAndSettle();
    expect(find.text('减少透明效果'), findsOneWidget);
    final menuRect = tester.getRect(find.text('减少透明效果'));
    expect(menuRect.bottom, lessThanOrEqualTo(tester.view.physicalSize.height));
    expect(menuRect.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    await tester.tap(find.text('减少透明效果'));
    await tester.pumpAndSettle();
    final bridge = tester.element(toolbar).read<NativeUiBridge>();
    expect(bridge.reduceTransparency, isTrue);
    expect(controller.videoItem, same(video));
    expect(controller.value, 0.5);
    await tester.tap(toolbar);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('减少透明效果'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(FocusManager.instance.primaryFocus, isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
