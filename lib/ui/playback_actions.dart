import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';

/// UI actions retain the existing controller's looping and completed behavior.
void togglePreviewPlayback(SVGAAnimationController controller) {
  if (controller.frames <= 0) return;
  if (controller.isAnimating) {
    controller.stop();
  } else {
    if (controller.isCompleted) controller.reset();
    controller.repeat();
  }
}
