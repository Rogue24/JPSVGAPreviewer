import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/platform/native_ui_bridge.dart';
import 'preview_theme.dart';

/// Accessibility preferences affect decoration only, never the SVGA timeline.
Duration previewTransition(BuildContext context) {
  final reduceMotion = context.select<NativeUiBridge?, bool>(
      (appearance) => appearance?.reduceMotion ?? false);
  return reduceMotion || MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : PreviewTheme.transition;
}
