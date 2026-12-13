import 'package:material_ui/material_ui.dart';

/// Design tokens for the ClearView dark glass theme.
class CvColors {
  static const bg = Color(0xFF070B14);
  static const bgElevated = Color(0xFF0D1424);
  static const ink = Color(0xFFE8EEF9);
  static const muted = Color(0xFF8A94A8);
  static const cyan = Color(0xFF22D3EE);
  static const blue = Color(0xFF3B82F6);
  static const violet = Color(0xFF8B5CF6);
  static const glassLine = Color(0x24FFFFFF);
  static const glassFill = Color(0x0FFFFFFF);
  static const List<Color> heroGradient = [cyan, blue, violet];
}

class ClearViewTheme {
  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: CvColors.cyan,
      brightness: Brightness.dark,
      surface: CvColors.bgElevated,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: CvColors.bg,
      canvasColor: CvColors.bg,
      cardTheme: const CardThemeData(
        color: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: CvColors.cyan,
        inactiveTrackColor: Color(0x1F22D3EE),
        thumbColor: CvColors.cyan,
        overlayColor: Color(0x2222D3EE),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF16203A),
        contentTextStyle: const TextStyle(color: CvColors.ink),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF101828),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: CvColors.bgElevated.withValues(alpha: 0.85),
        indicatorColor: CvColors.cyan.withValues(alpha: 0.18),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? CvColors.cyan
                : CvColors.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? CvColors.ink
                : CvColors.muted,
            fontSize: 12,
          ),
        ),
      ),
      dividerColor: const Color(0x14FFFFFF),
      focusColor: CvColors.cyan.withValues(alpha: 0.12),
      hoverColor: Colors.white.withValues(alpha: 0.04),
      splashColor: CvColors.cyan.withValues(alpha: 0.10),
      highlightColor: CvColors.cyan.withValues(alpha: 0.06),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: CvColors.ink),
        bodyMedium: TextStyle(color: CvColors.ink),
        bodySmall: TextStyle(color: CvColors.muted),
        titleLarge: TextStyle(color: CvColors.ink),
        titleMedium: TextStyle(color: CvColors.ink),
        titleSmall: TextStyle(color: CvColors.muted),
        labelLarge: TextStyle(color: CvColors.ink),
        labelMedium: TextStyle(color: CvColors.muted),
        labelSmall: TextStyle(color: CvColors.muted),
      ),
    );
  }
}
