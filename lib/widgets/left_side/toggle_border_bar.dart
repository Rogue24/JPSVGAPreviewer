import 'package:flutter/cupertino.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';

class ToggleBorderBar extends StatelessWidget {
  const ToggleBorderBar({super.key, required this.viewModel});
  final SVGAViewModel viewModel;

  @override
  Widget build(BuildContext context) => PreviewToggleRow(
        label: '显示边框',
        icon: CupertinoIcons.square,
        tooltip: '显示动画和图片的内容边界',
        value: viewModel.showBorder,
        onChanged: viewModel.setShowBorder,
      );
}
