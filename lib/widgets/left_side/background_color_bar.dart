import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';

class BackgroundColorBar extends StatefulWidget {
  const BackgroundColorBar(
      {super.key, required this.viewModel, this.onBackgroundSelected});
  final SVGAViewModel viewModel;
  final VoidCallback? onBackgroundSelected;

  @override
  State<BackgroundColorBar> createState() => _BackgroundColorBarState();
}

class _BackgroundColorBarState extends State<BackgroundColorBar> {
  static const _colors = [
    Colors.transparent,
    Colors.black,
    Colors.white,
    Colors.grey,
    AppColors.previewCyan,
  ];
  static const _labels = ['透明', '黑色', '白色', '灰色', '青色'];
  static const _menuMinWidth = 160.0;
  final _menu = MenuController();
  final _buttonFocus = FocusNode(debugLabel: '预览背景颜色');
  bool _open = false;

  @override
  void dispose() {
    _buttonFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.viewModel.previewBackgroundColor;
    final selectedIndex =
        _colors.indexWhere((color) => color.value == current.value);
    final name = selectedIndex < 0 ? '自定义' : _labels[selectedIndex];
    return Row(children: [
      const Text('背景颜色', style: AppType.label),
      const SizedBox(width: AppSpace.md),
      Expanded(
        child: MenuAnchor(
          controller: _menu,
          childFocusNode: _buttonFocus,
          consumeOutsideTap: true,
          onOpen: () => setState(() => _open = true),
          onClose: () {
            if (!mounted) return;
            setState(() => _open = false);
            _buttonFocus.requestFocus();
          },
          style: MenuStyle(
            backgroundColor: const WidgetStatePropertyAll(AppColors.elevated),
            surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
            padding: const WidgetStatePropertyAll(EdgeInsets.all(AppSpace.xs)),
            minimumSize: const WidgetStatePropertyAll(Size(_menuMinWidth, 0)),
            shape: WidgetStatePropertyAll(RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
              side: const BorderSide(color: AppColors.border),
            )),
          ),
          menuChildren: List.generate(_colors.length, (index) {
            final selected = index == selectedIndex;
            return Semantics(
              selected: selected,
              child: MenuItemButton(
                key: ValueKey('background-option-$index'),
                autofocus: selected,
                semanticsLabel: '${_labels[index]}背景',
                onPressed: () {
                  widget.viewModel.setPreviewBackgroundColor(_colors[index]);
                  // MenuItemButton 在菜单关闭、内部焦点恢复后才执行此回调。
                  widget.onBackgroundSelected?.call();
                },
                style: desktopButtonStyle().copyWith(
                  minimumSize: const WidgetStatePropertyAll(
                      Size(0, AppMetrics.controlHeight)),
                  visualDensity: VisualDensity.standard,
                ),
                leadingIcon: ExcludeSemantics(
                    child: _BackgroundSample(color: _colors[index])),
                trailingIcon: ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: AppMetrics.iconSize,
                    child: selected
                        ? const Icon(CupertinoIcons.checkmark,
                            size: AppMetrics.iconSize,
                            color: AppColors.accentText)
                        : null,
                  ),
                ),
                child: Text(_labels[index], style: AppType.body),
              ),
            );
          }),
          builder: (context, controller, _) => MergeSemantics(
            child: Semantics(
              key: const ValueKey('background-color-value'),
              label: '背景颜色',
              value: name,
              button: true,
              child: Tooltip(
                message: '背景颜色：$name',
                excludeFromSemantics: true,
                child: TextButton(
                  key: const ValueKey('background-color-selector'),
                  focusNode: _buttonFocus,
                  onPressed: () => controller.isOpen
                      ? controller.close()
                      : controller.open(),
                  style: desktopButtonStyle().copyWith(
                    minimumSize: const WidgetStatePropertyAll(
                        Size(0, AppMetrics.controlHeight)),
                    visualDensity: VisualDensity.standard,
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.pressed)) {
                        return AppColors.control;
                      }
                      return _open || states.contains(WidgetState.hovered)
                          ? AppColors.elevated
                          : AppColors.canvas;
                    }),
                    side: const WidgetStatePropertyAll(
                        BorderSide(color: AppColors.border)),
                  ),
                  child: ExcludeSemantics(
                    child: Row(children: [
                      _BackgroundSample(color: current),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(
                        child: Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.body),
                      ),
                      const SizedBox(width: AppSpace.xs),
                      Icon(
                          _open
                              ? CupertinoIcons.chevron_up
                              : CupertinoIcons.chevron_down,
                          size: AppMetrics.iconSize - AppSpace.xs,
                          color: AppColors.secondary),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _BackgroundSample extends StatelessWidget {
  const _BackgroundSample({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: AppMetrics.iconSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color == Colors.transparent ? AppColors.canvas : color,
          borderRadius: BorderRadius.circular(AppSpace.xs),
          border: Border.all(color: AppColors.border),
        ),
        child: color == Colors.transparent
            ? const Icon(CupertinoIcons.slash_circle,
                size: AppMetrics.iconSize - AppSpace.xs,
                color: AppColors.secondary)
            : null,
      ),
    );
  }
}
