import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/left_side/frames_list.dart';
import '../support/preview_fixture.dart';

void main() {
  testWidgets('图片选中仅使用边框，底色和文字不染蓝，也不显示勾选图标', (tester) async {
    final fixture = (await tester.runAsync(PreviewFixture.create))!;
    addTearDown(fixture.dispose);
    final model = PreviewTestModel(fixture);
    addTearDown(model.dispose);
    await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
            body: SizedBox(width: 224, child: FramesList(viewModel: model)))));
    await tester.pumpAndSettle();
    final selectedFinder = find
        .ancestor(
            of: find.byKey(const ValueKey('frame-metadata-0')),
            matching: find.byType(TextButton))
        .first;
    final selected = tester.widget<TextButton>(selectedFinder);
    final normal = tester.widget<TextButton>(find
        .ancestor(
            of: find.byKey(const ValueKey('frame-metadata-1')),
            matching: find.byType(TextButton))
        .first);
    expect(selected.style!.backgroundColor!.resolve({}), AppColors.canvas);
    expect(selected.style!.backgroundColor!.resolve({}),
        normal.style!.backgroundColor!.resolve({}));
    expect(selected.style!.side!.resolve({})!.color, AppColors.accent);
    expect(selected.style!.side!.resolve({})!.width,
        AppMetrics.thumbnailSelectionBorderWidth);
    expect(selected.style!.side!.resolve({WidgetState.focused})!.width,
        AppMetrics.thumbnailFocusBorderWidth);
    final shape = selected.style!.shape!.resolve({});
    expect(shape, isA<RoundedSuperellipseBorder>());
    expect((shape! as RoundedSuperellipseBorder).borderRadius,
        BorderRadius.circular(AppMetrics.thumbnailRadius));
    final image = find.byKey(ValueKey('frame_${model.currentFileName}_0'));
    final imagePadding = tester.widget<Padding>(
        find.ancestor(of: image, matching: find.byType(Padding)).first);
    expect(
        imagePadding.padding,
        const EdgeInsets.fromLTRB(AppSpace.sm,
            AppMetrics.thumbnailImageTopInset, AppSpace.sm, AppSpace.xs));
    expect(tester.getRect(image).top - tester.getRect(selectedFinder).top,
        AppMetrics.thumbnailImageTopInset);
    expect(tester.getSize(selectedFinder).height, AppMetrics.thumbnailHeight);
    expect(find.byIcon(CupertinoIcons.checkmark_circle_fill), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('操作框分隔线为半点淡线，保持原来的布局占高', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(), home: const Scaffold(body: ControlDivider())));
    final divider = tester.widget<Divider>(find.byType(Divider));
    expect(divider.thickness, 0.5);
    expect(divider.color, AppColors.controlSeparator);
    expect(divider.height, 1);
  });

  testWidgets('高对比度模式保留清晰分隔线', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: const MediaQuery(
            data: MediaQueryData(highContrast: true),
            child: Scaffold(body: ControlDivider()))));
    final divider = tester.widget<Divider>(find.byType(Divider));
    expect(divider.thickness, 1);
    expect(divider.color, AppColors.secondary);
  });
}
