import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final name in ['DebugProfile.entitlements', 'Release.entitlements']) {
    test('$name 保留沙盒，只开放用户选择文件的只读权限', () {
      final content = File('macos/Runner/$name').readAsStringSync();
      bool enabled(String key) => RegExp(
            '<key>${RegExp.escape(key)}</key>\\s*<true\\s*/>',
          ).hasMatch(content);
      expect(enabled('com.apple.security.app-sandbox'), isTrue);
      expect(
          enabled('com.apple.security.files.user-selected.read-only'), isTrue);
      expect(enabled('com.apple.security.files.user-selected.read-write'),
          isFalse);
      expect(
          enabled(
              'com.apple.security.temporary-exception.files.absolute-path.read-write'),
          isFalse);
    });
  }
}
