import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Shared design values; the native toolbar receives the same semantic roles.
abstract final class PreviewTheme {
  static const window = Color(0xFF141218);
  static const systemFont = '.AppleSystemUIFont';
  static const background = Color(0xFF17171C);
  static const sidebar = Color(0xFF1C1C25);
  static const sidebarHighlight = Color(0xFF272631);
  static const controlFill = Color(0xFF33333D);
  static const controlHighlight = Color(0xFF41414E);
  static const controlHover = Color(0xFF4A4958);
  static const controlBorder = Color(0xFF575562);
  static const edgeHighlight = Color(0xFF494753);
  static const chromeEdge = Color(0xFF101014);
  static const disabled = Color(0xFF777782);
  static const surface = Color(0xFF202027);
  static const elevated = Color(0xFF24242D);
  static const accent = Color(0xFF9661FF);
  static const accentFill = Color(0xFF7849D4);
  // Both ends of button gradients retain readable small white text.
  static const accentButtonHighlight = Color(0xFF8151DC);
  static const accentLight = Color(0xFFB18AFF);
  static const text = Color(0xFFF5F5F7);
  static const secondary = Color(0xFFB3B3BF);
  static const separator = Color(0xFF393942);
  static const focus = Color(0xFFB8A1FF);
  static const glassHighlight = Color(0xFF302E3D);
  static const canvas = Color(0xFF111116);
  static const frameValue = text;
  static const timeValue = text;
  static const selectionFill = Color(0xFF39314D);
  static const hoverFill = Color(0xFF2A2933);
  static const logicalFrameRadius = 6.0;
  static const controlTextStyle = TextStyle(
    fontSize: 12,
    fontFeatures: numberFeatures,
  );
  static const sidebarWidth = 260.0;
  static const controlRadius = 8.0;
  static const tileRadius = 10.0;
  static const panelRadius = 14.0;
  static const controlHeight = 32.0;
  static const transition = Duration(milliseconds: 120);
  static const numberFeatures = [FontFeature.tabularFigures()];

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.dark,
      surface: surface,
    ).copyWith(
        primary: accentLight, onSurface: text, onSurfaceVariant: secondary);
    return ThemeData(
      fontFamily: systemFont,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: window,
      dividerColor: separator,
      textTheme: const TextTheme(
        titleLarge:
            TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: text),
        titleMedium:
            TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: text),
        bodyMedium: TextStyle(fontSize: 13, color: text),
        bodySmall: TextStyle(fontSize: 12, color: secondary),
        labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
            color: elevated,
            borderRadius: BorderRadius.circular(controlRadius),
            border: Border.all(color: separator)),
        textStyle: const TextStyle(fontSize: 12, color: text),
        waitDuration: const Duration(milliseconds: 500),
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: accentLight,
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: elevated,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(fontSize: 13, color: text),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: elevated,
        contentTextStyle: const TextStyle(fontSize: 13, color: text),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          side: const BorderSide(color: controlBorder),
        ),
      ),
      sliderTheme: const SliderThemeData(
        trackHeight: 3,
        showValueIndicator: ShowValueIndicator.never,
        activeTrackColor: accentLight,
        thumbColor: text,
        inactiveTrackColor: separator,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: RoundSliderOverlayShape(overlayRadius: 0),
      ),
    );
  }
}

/// Shared spacing scale for chrome, controls, and content groups.
abstract final class PreviewSpacing {
  static const micro = 4.0;
  static const compact = 8.0;
  static const section = 12.0;
  static const panel = 16.0;
  static const spacious = 24.0;
}
