import 'package:material_ui/material_ui.dart';

/// Calm clinical-soft palette from docs/ux-guide.md §2.2. Light is the
/// default theme; dark resolves from the OS setting via `ThemeMode.system`,
/// which keeps [of] and `Theme.of(context).brightness` consistent.
/// Widgets must not hardcode these hex values — resolve through [of].
class CvPalette {
  const CvPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.border,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.danger,
    required this.focusRing,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color ink;
  final Color muted;
  final Color faint;
  final Color border;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color success;
  final Color successSoft;

  /// Caution text only (e.g. "signal unavailable"), never decoration.
  final Color warning;
  final Color danger;

  /// 2 px keyboard focus outline color.
  final Color focusRing;

  static const light = CvPalette(
    background: Color(0xFFF6F9FB),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEEF3F6),
    ink: Color(0xFF16323F),
    muted: Color(0xFF475569),
    faint: Color(0xFF64748B),
    border: Color(0xFFDDE5EB),
    accent: Color(0xFF0E7490),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE0F2F7),
    success: Color(0xFF047857),
    successSoft: Color(0xFFE7F6EF),
    warning: Color(0xFFB45309),
    danger: Color(0xFFB91C1C),
    focusRing: Color(0xFF0E7490),
  );

  static const dark = CvPalette(
    background: Color(0xFF0C141A),
    surface: Color(0xFF132029),
    surfaceAlt: Color(0xFF1A2B36),
    ink: Color(0xFFE8EEF2),
    muted: Color(0xFFA8B8C4),
    faint: Color(0xFF8296A3),
    border: Color(0xFF24363F),
    accent: Color(0xFF3ECFDF),
    onAccent: Color(0xFF06222A),
    accentSoft: Color(0xFF123B44),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF12331F),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    focusRing: Color(0xFF3ECFDF),
  );

  static CvPalette of(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark
          ? dark
          : light;
}

/// Shape and spacing constants from docs/ux-guide.md §2.4/§5.
class CvTokens {
  const CvTokens._();

  static const double radiusPanel = 16;
  static const double radiusControl = 10;
  static const double radiusBar = 2;
  static const double paddingPanel = 24;
  static const double controlMinHeight = 40;
  static const double heroButtonHeight = 48;
}

/// Material theme built from [CvPalette] so framework components (sliders,
/// dialogs, navigation bars, snackbars) follow the same palette the custom
/// widgets resolve through [CvPalette.of].
class ClearViewTheme {
  static ThemeData light() => _build(CvPalette.light, Brightness.light);

  static ThemeData dark() => _build(CvPalette.dark, Brightness.dark);

  static ThemeData _build(CvPalette p, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: brightness,
    ).copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accent,
      surface: p.surface,
      onSurface: p.ink,
      surfaceContainerHighest: p.surfaceAlt,
      outline: p.border,
      error: p.danger,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
          side: BorderSide(color: p.border),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.accent,
        inactiveTrackColor: p.surfaceAlt,
        thumbColor: p.accent,
        overlayColor: p.accent.withValues(alpha: 0.14),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.surface,
        contentTextStyle: TextStyle(color: p.ink),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.accentSoft,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? p.accent
                : p.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? p.ink
                : p.muted,
            fontSize: 12,
          ),
        ),
      ),
      dividerColor: p.border,
      focusColor: p.focusRing.withValues(alpha: 0.12),
      hoverColor: p.ink.withValues(alpha: 0.04),
      splashColor: p.accent.withValues(alpha: 0.10),
      highlightColor: p.accent.withValues(alpha: 0.06),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: p.ink),
        bodyMedium: TextStyle(color: p.ink),
        bodySmall: TextStyle(color: p.muted),
        titleLarge: TextStyle(color: p.ink),
        titleMedium: TextStyle(color: p.ink),
        titleSmall: TextStyle(color: p.muted),
        labelLarge: TextStyle(color: p.ink),
        labelMedium: TextStyle(color: p.muted),
        labelSmall: TextStyle(color: p.muted),
      ),
    );
  }
}
