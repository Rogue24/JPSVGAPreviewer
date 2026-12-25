import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'package:svga_previewer/ui/desktop_controls.dart';
import 'package:svga_previewer/ui/preview_theme.dart';

Widget host(Widget child) => MaterialApp(
    theme: PreviewTheme.dark, home: Scaffold(body: Center(child: child)));

BoxDecoration decoration(WidgetTester tester, Finder root) => tester
    .widget<AnimatedContainer>(find
        .descendant(of: root, matching: find.byType(AnimatedContainer))
        .first)
    .decoration! as BoxDecoration;

void main() {
  testWidgets('桌面按钮悬停、按下有独立反馈且尺寸不跳动，不创建 Material 墨水效果', (tester) async {
    var calls = 0;
    final button = find.byType(DesktopButton);
    await tester
        .pumpWidget(host(DesktopButton(label: '打开', onPressed: () => calls++)));
    final size = tester.getSize(button);
    final normal = decoration(tester, button);
    expect(size.height, greaterThanOrEqualTo(32));
    expect(find.byType(InkWell), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(button));
    await tester.pumpAndSettle();
    final hover = decoration(tester, button);
    expect(hover.gradient, isNot(normal.gradient));
    await mouse.down(tester.getCenter(button));
    await tester.pumpAndSettle();
    expect(decoration(tester, button).gradient, isNot(hover.gradient));
    expect(tester.getSize(button), size);
    await mouse.up();
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(decoration(tester, button).gradient, normal.gradient);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tab 聚焦、空格和回车各触发一次，修饰键和长按重复不误触', (tester) async {
    var calls = 0;
    final button = find.byType(DesktopButton);
    await tester
        .pumpWidget(host(DesktopButton(label: '操作', onPressed: () => calls++)));
    final size = tester.getSize(button);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect((decoration(tester, button).border! as Border).top.color,
        PreviewTheme.focus);
    expect(tester.getSize(button), size);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(calls, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('禁用操作不响应鼠标，Tab 跳过；鼠标点击正常按钮后可用空格操作', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(Row(mainAxisSize: MainAxisSize.min, children: [
      const DesktopButton(label: '禁用', onPressed: null),
      DesktopButton(label: '操作', onPressed: () => calls++),
    ])));
    await tester.tap(find.text('禁用'));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, 1);
    await tester.tap(find.text('操作'));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(calls, 3);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('紧凑开关具有开关语义，键盘切换且保留 36×32 命中区域', (tester) async {
    var value = false;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(StatefulBuilder(
        builder: (context, setState) => DesktopSwitch(
              label: '显示边框',
              value: value,
              onChanged: (v) => setState(() => value = v),
            ))));
    expect(tester.getSize(find.byType(DesktopSwitch)), const Size(36, 32));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(
        tester.getSemantics(find.bySemanticsLabel('显示边框')),
        matchesSemantics(
          label: '显示边框',
          hasToggledState: true,
          isToggled: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          isFocused: true,
          hasTapAction: true,
        ));
    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('实体表面降级同时移除工具栏和按钮渐变，不创建采样画布的滤镜', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final appearance = NativeUiBridge();
    await appearance.setReduceTransparency(true);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: appearance,
      child: host(
          DesktopChrome(child: DesktopButton(label: '操作', onPressed: () {}))),
    ));
    expect(decoration(tester, find.byType(DesktopButton)).gradient, isNull);
    final chrome = tester.widget<DecoratedBox>(find
        .descendant(
            of: find.byType(DesktopChrome), matching: find.byType(DecoratedBox))
        .first);
    expect((chrome.decoration as BoxDecoration).gradient, isNull);
    expect((chrome.decoration as BoxDecoration).color!.alpha, 255);
    expect(find.byType(BackdropFilter), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    appearance.dispose();
    expect(tester.takeException(), isNull);
  });
}
