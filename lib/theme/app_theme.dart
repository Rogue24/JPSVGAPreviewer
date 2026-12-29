import 'package:flutter/material.dart';

/// 深色桌面界面的语义样式；预览背景色由业务模型独立管理。
abstract final class AppColors {
  // 中性石墨灰承载内容；蓝色只强调操作、选中和键盘焦点。
  static const window = Color(0xFF15171B);
  // 常驻石墨色染色抑制浅色背景的泛白；面板保持轻染色，保留磨砂透色。
  static const frostedWindow = Color(0xA615171B);
  static const frostedWindowTop = Color(0xB31D2026);
  static const frostedSidebar = Color(0x331D2026);
  static const frostedCanvas = Color(0x29171A1F);
  static const panel = Color(0xFF1D2026);
  static const canvas = Color(0xFF171A1F);
  static const elevated = Color(0xFF2B3038);
  static const control = Color(0xFF414854);
  static const glass = Color(0xC7292E36);
  static const glassSolid = Color(0xFF2C313A);
  static const glassHighlight = Color(0x12FFFFFF);
  static const glassClear = Color(0x00FFFFFF);
  static const scrim = Color(0x99000000);
  static const border = Color(0xFF505A69);
  static const separator = Color(0xFF333B46);
  static const controlSeparator = Color(0x18FFFFFF);
  static const highlight = Color(0x24FFFFFF);
  static const text = Color(0xFFF5F7FA);
  static const secondary = Color(0xFFD2D8E1);
  static const muted = Color(0xFFAEB7C4);
  static const accent = Color(0xFF60ADFF);
  static const accentFill = Color(0xFF0A74DA);
  static const accentHover = Color(0xFF2184E7);
  static const accentPressed = Color(0xFF095FB5);
  static const accentText = Color(0xFF91C5FF);
  static const onAccent = Color(0xFFFFFFFF);
  static const selection = Color(0xFF203D5F);
  static const selectionHover = Color(0xFF24466C);
  static const selectionPressed = Color(0xFF274B72);
  static const sliderTrack = Color(0xFF8795A8);
  static const controlOutline = Color(0xFF8795A8);
  static const hover = Color(0x14FFFFFF);
  static const pressed = Color(0x24FFFFFF);
  static const frameValue = Color(0xFFA3D6FF);
  static const timeValue = Color(0xFF87DFC1);
  static const previewCyan = Color(0xFF64C7C3);
  static const shadow = Color(0x40000000);
}

abstract final class AppSpace {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class AppMetrics {
  static const controlRadius = 8.0;
  static const panelRadius = 14.0;
  static const previewRadius = 6.0;
  static const controlHeight = 32.0;
  static const iconSize = 16.0;
  static const fileIconExtent = 40.0;
  static const sidebarWidth = 224.0;
  static const wideSidebarWidth = 240.0;
  static const compactBreakpoint = 620.0;
  static const wideBreakpoint = 1100.0;
  static const shortSidebarHeight = 460.0;
  static const shortGridHeight = 176.0;
  static const resourceFadeHeight = AppSpace.lg;
  static const toolbarHeight = 40.0;
  static const blurSigma = 12.0;
  static const previewInset = 20.0;
  static const thumbnailHeight = 112.0;
  static const thumbnailRadius = 12.0;
  static const thumbnailImageTopInset = AppSpace.sm;
  static const thumbnailMinWidth = 76.0;
  static const thumbnailSelectionBorderWidth = 2.0;
  static const thumbnailFocusBorderWidth = 3.0;
  static const progressTrackOffset = AppSpace.xs;
  static const toggleWidth = 32.0;
  static const toggleHeight = 18.0;
  static const toggleThumb = 12.0;
  // 当前 AppKit NSSwitch 的固有尺寸为 54 × 24，不能沿用自绘开关的宽度。
  static const nativeToggleWidth = 54.0;
  static const nativeToggleHeight = 24.0;
  static const controlDividerThickness = 0.5;
  static const motion = Duration(milliseconds: 140);
  static const shadow = [
    BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 4)),
  ];
}

/// 排版动效的集中参数；临界阻尼保留弹簧的起停感，不做装饰性回弹。
/// 这些是本项目调校值，不是 Apple 原生动画的私有参数。
abstract final class AppMotion {
  static final layoutSpring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 500);
  static final fadeSpring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 850);
  static const settleTolerance = Tolerance(distance: 0.0001, velocity: 0.001);
  static const panelTravel = AppSpace.md;
}

abstract final class AppType {
  static const fileEmoji = TextStyle(
    fontFamily: 'Apple Color Emoji',
    fontSize: 28,
    height: 1,
  );
  static const title = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.text,
  );
  static const body =
      TextStyle(fontSize: 12, color: AppColors.text, height: 1.4);
  static const label = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.secondary,
  );
  static const caption =
      TextStyle(fontSize: 11, color: AppColors.muted, height: 1.4);
  static const number = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: '.AppleSystemUIFont',
    scaffoldBackgroundColor: AppColors.window,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.window,
      primaryContainer: AppColors.selection,
      onPrimaryContainer: AppColors.accentText,
      secondary: AppColors.accentText,
      onSecondary: AppColors.window,
      secondaryContainer: AppColors.selection,
      onSecondaryContainer: AppColors.accentText,
      surface: AppColors.panel,
      surfaceContainerLowest: AppColors.window,
      surfaceContainerLow: AppColors.canvas,
      surfaceContainer: AppColors.panel,
      surfaceContainerHigh: AppColors.elevated,
      surfaceContainerHighest: AppColors.control,
      surfaceTint: Colors.transparent,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.secondary,
      outline: AppColors.border,
      outlineVariant: AppColors.separator,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme
        .apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    dividerColor: AppColors.separator,
    dividerTheme: const DividerThemeData(
        color: AppColors.separator, thickness: 1, space: 1),
    splashFactory: NoSplash.splashFactory,
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      textStyle: AppType.body,
      decoration: BoxDecoration(
        color: AppColors.elevated,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppMetrics.controlRadius),
        boxShadow: AppMetrics.shadow,
      ),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 3,
      activeTrackColor: AppColors.accent,
      inactiveTrackColor: AppColors.sliderTrack,
      thumbColor: AppColors.onAccent,
      overlayColor: AppColors.hover,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 5),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
      showValueIndicator: ShowValueIndicator.never,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.all(AppColors.border),
      radius: const Radius.circular(AppSpace.xs),
      thickness: WidgetStateProperty.all(AppSpace.xs),
    ),
  );
}
