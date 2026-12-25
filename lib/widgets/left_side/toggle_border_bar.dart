import 'package:flutter/material.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';

class ToggleBorderBar extends StatelessWidget {
  const ToggleBorderBar({super.key, required this.viewModel});
  final SVGAViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return DesktopToggle(
      label: '显示边框',
      value: viewModel.showBorder,
      onChanged: viewModel.setShowBorder,
    );
  }
}
