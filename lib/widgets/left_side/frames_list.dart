import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';

class FramesList extends StatelessWidget {
  const FramesList({super.key, required this.viewModel});
  final SVGAViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final textScale =
        MediaQuery.textScalerOf(context).scale(AppType.body.fontSize!) /
            AppType.body.fontSize!;
    return GridView.builder(
      key: PageStorageKey('resources_${viewModel.currentFileName}'),
      // 顶部间距由标题的下内边距统一提供，避免再叠一层列表留白。
      padding:
          const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.lg),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpace.sm,
        mainAxisSpacing: AppSpace.sm,
        mainAxisExtent:
            AppMetrics.thumbnailHeight + (textScale - 1) * AppSpace.xxl,
      ),
      itemCount: viewModel.frames.length,
      itemBuilder: (context, index) {
        final info = index < viewModel.frameInfos.length
            ? viewModel.frameInfos[index]
            : null;
        final selected = index == viewModel.currentFrameIndex;
        final name = viewModel.frames[index].uri.pathSegments.last;
        return Semantics(
          selected: selected,
          label:
              '图片 ${index + 1}，$name${info == null ? '' : '，${info.fileSizeText}'}',
          child: Tooltip(
            message: name,
            child: TextButton(
              onPressed: () => viewModel.setCurrentFrameIndex(index),
              style: desktopButtonStyle(selected: selected).copyWith(
                shape: const WidgetStatePropertyAll(RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.all(
                      Radius.circular(AppMetrics.thumbnailRadius)),
                )),
                side: WidgetStateProperty.resolveWith((states) => BorderSide(
                      color: selected || states.contains(WidgetState.focused)
                          ? AppColors.accent
                          : Colors.transparent,
                      width: states.contains(WidgetState.focused)
                          ? AppMetrics.thumbnailFocusBorderWidth
                          : AppMetrics.thumbnailSelectionBorderWidth,
                    )),
                padding: WidgetStateProperty.all(EdgeInsets.zero),
                visualDensity: VisualDensity.standard,
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.pressed)) {
                    return AppColors.control;
                  }
                  if (states.contains(WidgetState.hovered)) {
                    return AppColors.elevated;
                  }
                  return AppColors.canvas;
                }),
              ),
              child: Column(children: [
                Expanded(
                    child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.sm,
                    AppMetrics.thumbnailImageTopInset,
                    AppSpace.sm,
                    AppSpace.xs,
                  ),
                  child: Image.file(
                    viewModel.frames[index],
                    key: ValueKey('frame_${viewModel.currentFileName}_$index'),
                    fit: BoxFit.contain,
                    gaplessPlayback: false,
                    excludeFromSemantics: true,
                    errorBuilder: (_, __, ___) => const Icon(
                        CupertinoIcons.photo,
                        color: AppColors.muted),
                  ),
                )),
                Padding(
                  key: ValueKey('frame-metadata-$index'),
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text('图 ${index + 1}',
                              style: AppType.caption.copyWith(
                                color: AppColors.secondary,
                              )),
                        ),
                      ]),
                      if (info != null) ...[
                        const SizedBox(height: AppSpace.xxs),
                        Row(children: [
                          Expanded(
                            child:
                                Text(info.fileSizeText, style: AppType.caption),
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}
