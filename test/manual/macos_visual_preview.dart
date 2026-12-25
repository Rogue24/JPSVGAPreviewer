// 手动视觉验收入口，不参与 flutter test，也不改变正式 App 的启动流程。
// 将用户指定的真实 SVGA 作为编译期测试资料带入沙盒；不关闭沙盒、修改权限或伪造元数据。
import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:svga_previewer/main.dart' as app;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const encoded = String.fromEnvironment('SVGA_VISUAL_FIXTURE');
  const name =
      String.fromEnvironment('SVGA_VISUAL_NAME', defaultValue: 'fixture.svga');
  if (encoded.isEmpty) {
    throw StateError(
        '请用 --dart-define-from-file 提供 SVGA_VISUAL_FIXTURE 和 SVGA_VISUAL_NAME。');
  }
  final temp = await getTemporaryDirectory();
  final directory = await Directory(path.join(temp.path, 'svga_visual_fixture'))
      .create(recursive: true);
  final file = await File(path.join(directory.path, path.basename(name)))
      .writeAsBytes(base64Decode(encoded));
  // 后续仍完整经过正式 main、SVGAViewModel、SVGAPreview，不注入业务状态。
  app.main([file.path]);
}
