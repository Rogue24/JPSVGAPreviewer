import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svga_previewer/main.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

void main() {
  testWidgets('无原生插件时仍显示应用空状态和打开入口', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final document = SVGAViewModel();
    addTearDown(document.dispose);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: document,
      child: const MyApp(),
    ));
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey('flutter-document-toolbar')), findsOneWidget);
    expect(find.text('打开 SVGA'), findsOneWidget);
    expect(find.text('拖入 SVGA 文件，或打开文件开始预览'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
