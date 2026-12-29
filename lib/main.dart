import 'package:flutter/material.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:svga_previewer/widgets/home_screen.dart';
import 'package:window_manager/window_manager.dart';
import 'single_instance.dart';
import 'package:flutter/services.dart';
import 'view_models/svga_view_model.dart';
import 'theme/app_theme.dart';
import 'services/native_glass_service.dart';
import 'widgets/common/native_glass_surface.dart';

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  // 检查是否已有实例运行
  bool canRun = await SingleInstance.check();
  if (!canRun) {
    exit(0);
  }

  final nativeGlass = NativeGlassController();
  await nativeGlass.initialize();

  // 初始化窗口管理器
  await windowManager.ensureInitialized();

  // 设置窗口属性
  WindowOptions windowOptions = const WindowOptions(
    size: Size(760, 600),
    minimumSize: Size(380, 300),
    center: true,
    backgroundColor: AppColors.window,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.normal,
    title: 'SVGA预览器',
  );

  // 配置窗口
  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  // 创建视图模型
  final viewModel = SVGAViewModel();

  // 从缓存加载排版模式
  await viewModel.loadModeFromCache();

  // 设置方法通道处理文件打开
  const channel = MethodChannel('svga_viewer');
  channel.setMethodCallHandler((call) async {
    if (call.method == 'openFile') {
      final String filePath = call.arguments as String;
      if (filePath.toLowerCase().endsWith('.svga')) {
        await viewModel.processSVGAFile(filePath);
      }
    }
  });

  // 如果有命令行参数（双击文件打开），处理第一个文件
  if (args.isNotEmpty && args.first.toLowerCase().endsWith('.svga')) {
    await viewModel.processSVGAFile(args.first);
  }

  // 设置窗口事件处理
  await windowManager.setPreventClose(false);

  runApp(
    NativeGlassScope(
      controller: nativeGlass,
      child: ChangeNotifierProvider(
        create: (context) => viewModel,
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false, // 是否显示右上角的debug图标
      title: 'SVGA预览器',
      theme: buildAppTheme(),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  SVGAViewModel? _viewModel;
  bool _errorScheduled = false;

  void _bindViewModel(SVGAViewModel model) {
    if (identical(model, _viewModel)) return;
    _viewModel?.removeListener(_onModelChanged);
    _viewModel = model;
    model.addListener(_onModelChanged);
    _onModelChanged(); // 启动参数导入可能在首屏建立前就已经失败。
  }

  void _onModelChanged() {
    if (_errorScheduled || _viewModel?.importErrorMessage == null) return;
    _errorScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _errorScheduled = false;
      if (!mounted) return;
      final message = _viewModel?.takeImportError();
      if (message == null) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          backgroundColor: AppColors.elevated,
          content: Text(message, style: AppType.body),
        ));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _viewModel?.removeListener(_onModelChanged);
    super.dispose();
  }

  Future<void> _openFile(BuildContext context) async {
    final viewModel = context.read<SVGAViewModel>();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['svga'],
      );
      final filePath = result?.files.single.path;
      if (filePath != null) {
        await viewModel.processSVGAFile(filePath);
      }
    } catch (error) {
      debugPrint('打开文件选择器失败：$error');
      viewModel.reportImportError('无法打开文件选择器，请重试。');
    }
  }

  @override
  Widget build(BuildContext context) {
    // 只跟随模型实例更换，不为每次业务通知重建整个页面。
    _bindViewModel(
        context.select<SVGAViewModel, SVGAViewModel>((model) => model));
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyO, meta: true): () =>
            _openFile(context),
      },
      child: Scaffold(
        backgroundColor: NativeGlassScope.windowFrostedOf(context)
            ? Colors.transparent
            : AppColors.window,
        body: DropTarget(
          onDragDone: (details) async {
            final viewModel = context.read<SVGAViewModel>();
            viewModel.setDragging(false);
            if (details.files.isEmpty) return;
            final file = details.files.first;
            if (path.extension(file.path).toLowerCase() == '.svga') {
              await viewModel.processSVGAFile(file.path);
            }
          },
          onDragEntered: (_) => context.read<SVGAViewModel>().setDragging(true),
          onDragExited: (_) => context.read<SVGAViewModel>().setDragging(false),
          child: HomeScreen(onOpenFile: () => _openFile(context)),
        ),
      ),
    );
  }
}
