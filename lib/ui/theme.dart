import 'package:material_ui/material_ui.dart';

/// Cinematic optometry palette (deep navy, luminous cyan and violet accents).
/// Light is the default look; dark resolves from the OS setting via
/// `ThemeMode.system`, which keeps [of] and `Theme.of(context).brightness`
/// consistent. Widgets must not hardcode these hex values — resolve through
/// [of].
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
    required this.accentAlt,
    required this.glass,
    required this.glassBorder,
    required this.sceneTop,
    required this.sceneMid,
    required this.sceneBottom,
    required this.sceneRidge,
    required this.sceneLake,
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

  /// Secondary luminous accent (violet) used alongside [accent] in gradients.
  final Color accentAlt;

  /// Tinted glass base for translucent panels.
  final Color glass;

  /// Border colour for glass panels; widgets apply their own alpha.
  final Color glassBorder;

  /// Background scenery layers, top to horizon and water.
  final Color sceneTop;
  final Color sceneMid;
  final Color sceneBottom;
  final Color sceneRidge;
  final Color sceneLake;

  static const light = CvPalette(
    background: Color(0xFF060917),
    surface: Color(0xFF0E1633),
    surfaceAlt: Color(0xFF17234C),
    ink: Color(0xFFF2F6FF),
    muted: Color(0xFFB4C2E6),
    faint: Color(0xFF8090BC),
    border: Color(0xFF2A3A6E),
    accent: Color(0xFF6FE7F2),
    onAccent: Color(0xFF062026),
    accentSoft: Color(0xFF143B54),
    success: Color(0xFF5EEAD4),
    successSoft: Color(0xFF123D3F),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFB7185),
    focusRing: Color(0xFF9BF1F8),
    accentAlt: Color(0xFF8B7CFF),
    glass: Color(0xFF101A3C),
    glassBorder: Color(0xFFB8CCFF),
    sceneTop: Color(0xFF050817),
    sceneMid: Color(0xFF0E1842),
    sceneBottom: Color(0xFF231A56),
    sceneRidge: Color(0xFF101A48),
    sceneLake: Color(0xFF0A1745),
  );

  static const dark = CvPalette(
    background: Color(0xFF030511),
    surface: Color(0xFF080D22),
    surfaceAlt: Color(0xFF111A3A),
    ink: Color(0xFFEEF3FF),
    muted: Color(0xFFA9B8DF),
    faint: Color(0xFF7282AF),
    border: Color(0xFF1F2C58),
    accent: Color(0xFF5FE0EE),
    onAccent: Color(0xFF041B21),
    accentSoft: Color(0xFF103048),
    success: Color(0xFF4FE3CE),
    successSoft: Color(0xFF0D3336),
    warning: Color(0xFFF7B955),
    danger: Color(0xFFF8718A),
    focusRing: Color(0xFF8AEDF7),
    accentAlt: Color(0xFF7A6BFF),
    glass: Color(0xFF090F28),
    glassBorder: Color(0xFFA9BEFF),
    sceneTop: Color(0xFF02040E),
    sceneMid: Color(0xFF080E2A),
    sceneBottom: Color(0xFF171142),
    sceneRidge: Color(0xFF0A1234),
    sceneLake: Color(0xFF050D2B),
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
  static ThemeData light() => _build(CvPalette.light, Brightness.dark);

  static ThemeData dark() => _build(CvPalette.dark, Brightness.dark);

  static ThemeData _build(CvPalette p, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: brightness,
    ).copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accentAlt,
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
        color: p.glass,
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
        overlayColor: p.accent.withValues(alpha: 0.16),
        valueIndicatorColor: p.surfaceAlt,
        valueIndicatorTextStyle: TextStyle(color: p.ink),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? p.accent.withValues(alpha: 0.22)
                : p.glass.withValues(alpha: 0.5),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) ? p.accent : p.muted,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: p.border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CvTokens.radiusControl),
            ),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CvTokens.radiusControl),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          side: BorderSide(color: p.glassBorder.withValues(alpha: 0.28)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CvTokens.radiusControl),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: p.accent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.surfaceAlt,
        contentTextStyle: TextStyle(color: p.ink),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.glassBorder.withValues(alpha: 0.18)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        modalBackgroundColor: p.surface,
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
