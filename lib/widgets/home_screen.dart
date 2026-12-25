import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:svga_previewer/ui/playback_actions.dart';
import 'package:svga_previewer/ui/preview_components.dart';
import 'package:svga_previewer/ui/preview_theme.dart';
import 'package:svga_previewer/view_models/svga_view_model.dart';
import 'package:svga_previewer/widgets/left_side/left_side_screen.dart';
import 'package:svga_previewer/widgets/right_side/right_side_screen.dart';
import 'package:svgaplayer_flutter/player.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final SVGAAnimationController _controller;
  SVGAViewModel? _document;

  @override
  void initState() {
    super.initState();
    _controller = SVGAAnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final document = context.read<SVGAViewModel>();
    if (_document != document) {
      _document?.removeListener(_documentChanged);
      _document = document;
      document.addListener(_documentChanged);
    }
  }

  void _documentChanged() {
    if (_document!.isLoading || _document!.svgaFile == null) _controller.stop();
  }

  void _togglePlayback() {
    setState(() => togglePreviewPlayback(_controller));
  }

  @override
  void dispose() {
    _document?.removeListener(_documentChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: PreviewTheme.sidebarWidth,
            child: FocusTraversalGroup(
                child: LeftSideScreen(
                    controller: _controller,
                    onTogglePlayback: _togglePlayback)),
          ),
          const SizedBox(
              width: 1, child: ColoredBox(color: PreviewTheme.chromeEdge)),
          Expanded(
              child: FocusTraversalGroup(
                  child: RightSideScreen(
                      controller: _controller,
                      onTogglePlayback: _togglePlayback))),
        ]),
        Selector<SVGAViewModel, bool>(
          selector: (_, document) => document.isDragging,
          builder: (context, dragging, child) => dragging
              ? Positioned.fill(
                  child: ColoredBox(
                  color: PreviewTheme.window.withOpacity(0.92),
                  child: const Center(
                      child: Padding(
                    padding: EdgeInsets.all(32),
                    child: PreviewSurface(
                        glass: true,
                        child: PreviewEmptyState(
                          icon: CupertinoIcons.folder,
                          title: '释放以打开 SVGA 文件',
                          message: '仅处理 SVGA 文件，不会修改原始素材',
                        )),
                  )),
                ))
              : const SizedBox.shrink(),
        ),
      ]);
}
