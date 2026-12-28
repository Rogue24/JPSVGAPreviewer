import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:svgaplayer_flutter/svgaplayer_flutter.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'dart:ui';

enum DisplayMode {
  showAll,
  showTop,
  showBottom,
}

// 帧信息类
class FrameInfo {
  final File file;
  final int fileSizeBytes;
  final double memoryUsageMB;
  final int width;
  final int height;
  
  FrameInfo({
    required this.file,
    required this.fileSizeBytes,
    required this.memoryUsageMB,
    required this.width,
    required this.height,
  });
  
  String get fileSizeText {
    if (fileSizeBytes < 1024) {
      return '${fileSizeBytes}B';
    } else if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)}KB';
    } else {
      return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)}MB';
    }
  }
}

// SVGA视图模型，用于管理状态
class SVGAViewModel extends ChangeNotifier {
  static const _mode_key = 'user_mode';

  Directory? _framesDirectory;
  String? _importErrorMessage;
  int _importRequest = 0;
  bool _disposed = false;

  List<File> _frames = [];
  List<FrameInfo> _frameInfos = []; // 帧信息列表
  int _currentFrameIndex = 0;
  bool _isDragging = false;
  File? _svgaFile;
  String? _currentFileName;
  int _svgaFileSizeBytes = 0; // SVGA文件大小
  double _fps = 0;  
  double _duration = 0;  
  double _memoryUsage = 0;  
  double _totalFileSizeMB = 0; // 临时文件总大小
  int _totalFrames = 0;
  int _frameWidth = 0;
  int _frameHeight = 0;
  Color _previewBackgroundColor = Colors.transparent;
  bool _showBorder = true;  // 是否显示边框
  DisplayMode _mode = DisplayMode.showAll;
  bool _allowDrawingOverflow = true; // 是否允许绘制溢出

  String? get importErrorMessage => _importErrorMessage;

  String? takeImportError() {
    final message = _importErrorMessage;
    _importErrorMessage = null;
    return message;
  }

  void reportImportError(String message) {
    if (_disposed) return;
    _importErrorMessage = message;
    notifyListeners();
  }

  List<File> get frames => _frames;
  List<FrameInfo> get frameInfos => _frameInfos;
  int get currentFrameIndex => _currentFrameIndex;
  bool get isDragging => _isDragging;
  File? get currentFrame => _frames.isNotEmpty ? _frames[_currentFrameIndex] : null;
  FrameInfo? get currentFrameInfo => _frameInfos.isNotEmpty ? _frameInfos[_currentFrameIndex] : null;
  File? get svgaFile => _svgaFile;
  String? get currentFileName => _currentFileName;
  int get svgaFileSizeBytes => _svgaFileSizeBytes;
  String get svgaFileSizeText {
    if (_svgaFileSizeBytes < 1024) {
      return '${_svgaFileSizeBytes}B';
    } else if (_svgaFileSizeBytes < 1024 * 1024) {
      return '${(_svgaFileSizeBytes / 1024).toStringAsFixed(1)}KB';
    } else {
      return '${(_svgaFileSizeBytes / (1024 * 1024)).toStringAsFixed(1)}MB';
    }
  }
  double get fps => _fps;
  double get duration => _duration;
  double get memoryUsage => _memoryUsage;
  double get totalFileSizeMB => _totalFileSizeMB;
  int get totalFrames => _totalFrames;
  int get frameWidth => _frameWidth;
  int get frameHeight => _frameHeight;
  Color get previewBackgroundColor => _previewBackgroundColor;
  bool get showBorder => _showBorder;
  DisplayMode get mode => _mode;
  bool get allowDrawingOverflow => _allowDrawingOverflow;

  // 从缓存加载排版模式
  Future<void> loadModeFromCache() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_mode_key);
    if (name == null) return;
    _mode = DisplayMode.values.firstWhere(
      (e) => e.name == name,
      orElse: () => DisplayMode.showAll,
    );
  }

  // 只清理当前模型拥有的图片目录，不影响正在准备的其他导入。
  Future<void> clearState() async {
    ++_importRequest;
    final previousDirectory = _framesDirectory;
    _framesDirectory = null;
    _importErrorMessage = null;
    _frames = [];
    _frameInfos = [];
    _currentFrameIndex = 0;
    _svgaFile = null;
    _currentFileName = null;
    _svgaFileSizeBytes = 0;
    _fps = 0;
    _duration = 0;
    _memoryUsage = 0;
    _totalFileSizeMB = 0;
    _totalFrames = 0;
    _frameWidth = 0;
    _frameHeight = 0;
    if (!_disposed) notifyListeners();
    await _deleteFramesDirectory(previousDirectory);
  }

  Future<void> _deleteFramesDirectory(Directory? directory) async {
    if (directory == null) return;
    try {
      if (await directory.exists()) await directory.delete(recursive: true);
    } catch (error) {
      debugPrint('清理预览临时目录失败：$error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++_importRequest;
    super.dispose();
  }

  void setDragging(bool value) {
    _isDragging = value;
    notifyListeners();
  }

  void setCurrentFrameIndex(int index) {
    if (index >= 0 && index < _frames.length) {
      _currentFrameIndex = index;
      notifyListeners();
    }
  }

  File? _frameFileForResource(Directory framesDir, String resourceName) {
    // 资源名来自外部文件，只接受单个文件名；不能截取 basename，避免重名覆盖。
    if (resourceName.isEmpty ||
        resourceName == '.' ||
        resourceName == '..' ||
        resourceName.contains('\u0000') ||
        resourceName.contains('/') ||
        resourceName.contains('\\') ||
        RegExp(r'^[A-Za-z]:').hasMatch(resourceName)) {
      return null;
    }

    final directoryPath = path.normalize(path.absolute(framesDir.path));
    final filePath = path.normalize(path.join(directoryPath, resourceName));
    if (!path.isWithin(directoryPath, filePath)) return null;
    return File(filePath);
  }

  Future<void> processSVGAFile(String filePath) async {
    if (_disposed) return;
    final request = ++_importRequest;
    _importErrorMessage = null;
    Directory? pendingDirectory;
    MovieEntity? videoItem;
    var failureMessage = '无法读取 SVGA 文件，请检查文件是否可访问。';

    bool isCurrent() => !_disposed && request == _importRequest;

    try {
      final file = File(filePath);
      final bytes = await file.readAsBytes();
      failureMessage = '无法解析 SVGA 文件，文件可能已损坏或格式不受支持。';
      videoItem = await SVGAParser().decodeFromBuffer(bytes);
      final params = videoItem.params;
      if (params.frames <= 0 ||
          params.fps <= 0 ||
          !params.viewBoxWidth.isFinite ||
          !params.viewBoxHeight.isFinite ||
          params.viewBoxWidth <= 0 ||
          params.viewBoxHeight <= 0) {
        throw const FormatException('SVGA 动画参数无效');
      }
      if (!isCurrent()) return;

      failureMessage = '无法准备预览图片，请检查可用空间和目录权限后重试。';
      final tempDir = await getTemporaryDirectory();
      if (!isCurrent()) return;
      final framesRoot = Directory(path.join(tempDir.path, 'svga_frames'));
      await framesRoot.create(recursive: true);
      pendingDirectory = await framesRoot.createTemp('import_');
      final frames = <File>[];
      final frameInfos = <FrameInfo>[];
      var memoryUsage = 0.0;
      var totalFileSizeBytes = 0;

      for (final entry in videoItem.images.entries) {
        if (!isCurrent()) return;
        if (entry.value.isEmpty) continue;
        final frameFile = _frameFileForResource(pendingDirectory, entry.key);
        if (frameFile == null) {
          debugPrint('已忽略不安全的 SVGA 图片资源名');
          continue;
        }
        try {
          final codec =
              await instantiateImageCodec(Uint8List.fromList(entry.value));
          try {
            final frame = await codec.getNextFrame();
            try {
              final byteData =
                  await frame.image.toByteData(format: ImageByteFormat.png);
              if (byteData == null) continue;
              await frameFile.writeAsBytes(byteData.buffer.asUint8List(
                  byteData.offsetInBytes, byteData.lengthInBytes));
              final fileSize = await frameFile.length();
              final imageMemory =
                  frame.image.width * frame.image.height * 4 / (1024 * 1024);
              frames.add(frameFile);
              frameInfos.add(FrameInfo(
                file: frameFile,
                fileSizeBytes: fileSize,
                memoryUsageMB: imageMemory,
                width: frame.image.width,
                height: frame.image.height,
              ));
              memoryUsage += imageMemory;
              totalFileSizeBytes += fileSize;
            } finally {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        } on FileSystemException {
          rethrow; // 写入失败不能用不完整的新预览替换旧内容。
        } catch (error) {
          debugPrint('提取 SVGA 图片失败：$error');
        }
      }
      if (!isCurrent()) return;

      // 到这里才提交新状态；此前的预览、选中项和图片文件始终可用。
      final previousDirectory = _framesDirectory;
      _framesDirectory = pendingDirectory;
      pendingDirectory = null;
      _svgaFile = file;
      _currentFileName = path.basename(filePath);
      _svgaFileSizeBytes = bytes.length;
      _totalFrames = params.frames;
      _fps = params.fps.toDouble();
      _duration = _totalFrames / _fps;
      _frameWidth = params.viewBoxWidth.toInt();
      _frameHeight = params.viewBoxHeight.toInt();
      _frames = frames;
      _frameInfos = frameInfos;
      _currentFrameIndex = 0;
      _memoryUsage = memoryUsage;
      _totalFileSizeMB = totalFileSizeBytes / (1024 * 1024);
      _importErrorMessage = null;
      notifyListeners();
      await _deleteFramesDirectory(previousDirectory);
    } catch (error) {
      debugPrint('导入 SVGA 失败：$error');
      if (isCurrent()) {
        if (error is PathNotFoundException) {
          failureMessage = 'SVGA 文件已不存在，请重新选择文件。';
        } else if (error is PathAccessException) {
          failureMessage = '没有文件访问权限，请重新选择文件或检查目录权限。';
        }
        reportImportError(failureMessage);
      }
    } finally {
      videoItem?.dispose();
      await _deleteFramesDirectory(pendingDirectory);
    }
  }

  void setPreviewBackgroundColor(Color color) {  // 更新方法名
    _previewBackgroundColor = color;
    notifyListeners();
  }

  void setShowBorder(bool value) {
    _showBorder = value;
    notifyListeners();
  }

  Future<void> setMode(DisplayMode mode) async {
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_mode_key, mode.name);
  }

  void setAllowDrawingOverflow(bool value) {
    _allowDrawingOverflow = value;
    notifyListeners();
  }
} 