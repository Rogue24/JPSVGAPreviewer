import 'package:flutter/widgets.dart';
import 'package:svga_previewer/theme/app_theme.dart';

/// 只淡出滚动内容的透明度，不用固定底色遮住窗口磨砂。
class ScrollEdgeFade extends StatelessWidget {
  const ScrollEdgeFade({
    super.key,
    required this.child,
    required this.fadeTop,
    required this.fadeBottom,
    this.extent = AppMetrics.resourceFadeHeight,
  }) : assert(extent >= 0);

  final Widget child;
  final bool fadeTop;
  final bool fadeBottom;
  final double extent;

  @override
  Widget build(BuildContext context) {
    // 始终保留同一个包装层，边界显隐时不重建列表或重置滚动位置。
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final edge =
            bounds.height > 0 ? (extent / bounds.height).clamp(0.0, 0.5) : 0.0;
        // 白色只用作 alpha 蒙版，不会改变素材色彩或铺设实体底色。
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            fadeTop ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            fadeBottom ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
          ],
          stops: [0, edge, 1 - edge, 1],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
