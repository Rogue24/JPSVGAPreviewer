import 'package:flutter/widgets.dart';

/// All visible file-open controls (including AppKit) use the same Dart action.
class OpenSvgaIntent extends Intent {
  const OpenSvgaIntent([this.path]);

  final String? path;
}
