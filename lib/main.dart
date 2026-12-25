import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:svga_previewer/widgets/home_screen.dart';
import 'package:window_manager/window_manager.dart';
import 'single_instance.dart';
import 'platform/native_ui_bridge.dart';
import 'ui/document_actions.dart';
import 'ui/preview_theme.dart';
import 'package:flutter/services.dart';
import 'view_models/svga_view_model.dart'; // 添加这行导入

void main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  // 检查是否已有实例运行
  bool canRun = await SingleInstance.check();
  if (!canRun) {
    exit(0);
  }

  // 初始化窗口管理器
  await windowManager.ensureInitialized();

  // 设置窗口属性
  WindowOptions windowOptions = const WindowOptions(
    size: Size(1200, 800),
    minimumSize: Size(900, 620),
    center: true,
    backgroundColor: Color(0xFF141218),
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
    ChangeNotifierProvider(
      create: (context) => viewModel,
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WindowListener {
  final _homeKey = GlobalKey<_MyHomePageState>();
  final _appearance = NativeUiBridge();
  bool _listensForWindow = false;

  @override
  void initState() {
    super.initState();
    unawaited(_appearance.initialize());
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
      windowManager.addListener(this);
      _listensForWindow = true;
    }
  }

  @override
  void onWindowFocus() => _appearance.setWindowActive(true);

  @override
  void onWindowBlur() => _appearance.setWindowActive(false);

  @override
  void dispose() {
    if (_listensForWindow) windowManager.removeListener(this);
    _appearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: _appearance,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'SVGA预览器',
          theme: PreviewTheme.dark,
          // App-level scope also covers Navigator/TextField focus scopes.
          shortcuts: {
            ...WidgetsApp.defaultShortcuts,
            const SingleActivator(LogicalKeyboardKey.keyO, meta: true):
                const OpenSvgaIntent(),
          },
          actions: {
            ...WidgetsApp.defaultActions,
            OpenSvgaIntent: CallbackAction<OpenSvgaIntent>(onInvoke: (intent) {
              final home = _homeKey.currentState;
              if (home != null) unawaited(home._openDocument(intent.path));
              return null;
            }),
          },
          home: MyHomePage(key: _homeKey),
        ),
      );
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final FocusNode _workspaceFocus = FocusNode(debugLabel: 'SVGA workspace');
  bool _opening = false;

  @override
  void dispose() {
    _workspaceFocus.dispose();
    super.dispose();
  }

  Future<void> _openDocument([String? filePath]) async {
    final viewModel = context.read<SVGAViewModel>();
    viewModel.setDragging(false);
    if (_opening || viewModel.isLoading) return;
    _opening = true;
    try {
      if (filePath == null) {
        if (defaultTargetPlatform == TargetPlatform.macOS) {
          filePath = await context.read<NativeUiBridge>().chooseSvgaFile();
        } else {
          final selection = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['svga'],
          );
          filePath = selection?.files.single.path;
        }
      }
      if (!mounted ||
          filePath == null ||
          path.extension(filePath).toLowerCase() != '.svga') return;
      await viewModel.processSVGAFile(filePath);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('无法打开文件：$error')));
      }
    } finally {
      _opening = false;
      // Native sheets/platform-view teardown must not leave keyboard focus in
      // a removed native control or above this page's Shortcuts scope.
      if (mounted) _workspaceFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: _workspaceFocus,
        autofocus: true,
        child: Scaffold(
          body: DropTarget(
            onDragDone: (details) {
              context.read<SVGAViewModel>().setDragging(false);
              final candidates = details.files.where(
                (file) => path.extension(file.path).toLowerCase() == '.svga',
              );
              if (candidates.isNotEmpty) {
                unawaited(_openDocument(candidates.first.path));
              }
            },
            onDragEntered: (_) =>
                context.read<SVGAViewModel>().setDragging(true),
            onDragExited: (_) =>
                context.read<SVGAViewModel>().setDragging(false),
            child: const HomeScreen(),
          ),
        ),
      );
}
