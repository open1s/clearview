import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Full-window cinematic backdrop: deep night sky, aurora ribbons, layered
/// mountain ridges and a still lake. Painted once per palette change; it is a
/// static [CustomPaint] so it never adds motion to tests or the UI.
class CvBackdrop extends StatelessWidget {
  const CvBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.sceneTop,
                palette.sceneMid,
                palette.sceneBottom,
              ],
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(painter: _BackdropPainter(palette)),
        ),
        child,
      ],
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.palette);

  final CvPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          palette.accent.withValues(alpha: 0.20),
          palette.accent.withValues(alpha: 0),
        ],
      ).createShader(
        Rect.fromCircle(center: Offset(w * 0.82, h * 0.10), radius: w * 0.5),
      );
    canvas.drawRect(Offset.zero & size, glowPaint);

    final violetPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          palette.accentAlt.withValues(alpha: 0.26),
          palette.accentAlt.withValues(alpha: 0),
        ],
      ).createShader(
        Rect.fromCircle(center: Offset(w * 0.08, h * 0.62), radius: w * 0.62),
      );
    canvas.drawRect(Offset.zero & size, violetPaint);

    final random = math.Random(11);
    for (var i = 0; i < 90; i++) {
      final x = random.nextDouble() * w;
      final y = random.nextDouble() * h * 0.62;
      final r = 0.4 + random.nextDouble() * 1.2;
      final alpha = 0.18 + random.nextDouble() * 0.5;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = Colors.white.withValues(alpha: alpha * 0.7),
      );
    }

    for (var band = 0; band < 3; band++) {
      final baseY = h * (0.14 + band * 0.09);
      final path = Path()..moveTo(-w * 0.1, baseY + 60);
      for (var x = -w * 0.1; x <= w * 1.1; x += w / 18) {
        final y = baseY +
            math.sin(x / w * math.pi * (2.2 + band * 0.6) + band * 1.7) *
                (26 + band * 8);
        path.lineTo(x, y);
      }
      path
        ..lineTo(w * 1.1, baseY + 180)
        ..lineTo(-w * 0.1, baseY + 180)
        ..close();
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.accent.withValues(alpha: 0.16 - band * 0.035),
            palette.accentAlt.withValues(alpha: 0.12 - band * 0.025),
            palette.accent.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, baseY - 40, w, 220))
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 22);
      canvas.drawPath(path, paint);
    }

    final horizon = h * 0.70;
    _drawRidge(
      canvas,
      size,
      baseline: horizon,
      amplitude: 58,
      frequency: 1.9,
      phase: 0.4,
      color: palette.sceneRidge.withValues(alpha: 0.55),
    );
    _drawRidge(
      canvas,
      size,
      baseline: horizon + 26,
      amplitude: 40,
      frequency: 2.7,
      phase: 2.1,
      color: palette.sceneRidge.withValues(alpha: 0.85),
    );

    final lakeRect = Rect.fromLTWH(0, horizon + 34, w, h - horizon - 34);
    canvas.drawRect(
      lakeRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.sceneLake.withValues(alpha: 0.85),
            palette.background.withValues(alpha: 0.96),
          ],
        ).createShader(lakeRect),
    );
    for (var i = 0; i < 14; i++) {
      final y = lakeRect.top + 14 + i * (lakeRect.height / 15);
      final inset = w * (0.05 + (i % 4) * 0.06);
      canvas.drawLine(
        Offset(inset, y),
        Offset(w - inset * (0.6 + (i % 3) * 0.3), y),
        Paint()
          ..color = palette.accent.withValues(alpha: 0.05 + (i % 3) * 0.02)
          ..strokeWidth = 1,
      );
    }
  }

  void _drawRidge(
    Canvas canvas,
    Size size, {
    required double baseline,
    required double amplitude,
    required double frequency,
    required double phase,
    required Color color,
  }) {
    final w = size.width;
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= w; x += w / 48) {
      final t = x / w;
      final y = baseline -
          (math.sin(t * math.pi * frequency + phase).abs() * amplitude) -
          math.sin(t * math.pi * frequency * 2.3 + phase * 1.7).abs() *
              amplitude *
              0.35;
      path.lineTo(x, y);
    }
    path
      ..lineTo(w, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

/// Translucent glass panel with blur, gradient tint and a soft luminous rim.
class CvGlass extends StatelessWidget {
  const CvGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.radius = 20,
    this.tint,
    this.borderColor,
    this.glow = false,
    this.width,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final Color? borderColor;
  final bool glow;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final base = tint ?? palette.glass;
    final rim = borderColor ?? palette.glassBorder;
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34),
            blurRadius: 32,
            offset: const Offset(0, 16),
          ),
          if (glow)
            BoxShadow(
              color: palette.accent.withValues(alpha: 0.16),
              blurRadius: 46,
              spreadRadius: -4,
              offset: const Offset(0, 10),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            width: width,
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: shape,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    palette.accent.withValues(alpha: 0.07),
                    base,
                  ).withValues(alpha: 0.78),
                  base.withValues(alpha: 0.56),
                ],
              ),
              border: Border.all(
                color: rim.withValues(alpha: 0.18),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Primary action with the signature cyan-to-violet gradient.
class CvPrimaryButton extends StatelessWidget {
  const CvPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.minWidth = 0,
    this.height = CvTokens.heroButtonHeight,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double minWidth;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(12);
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: enabled
          ? [palette.accent, palette.accentAlt]
          : [
              palette.surfaceAlt,
              palette.surfaceAlt,
            ],
    );
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 20,
            color: enabled ? palette.onAccent : palette.faint,
          ),
          const SizedBox(width: 8),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: enabled ? palette.onAccent : palette.faint,
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: palette.accent.withValues(alpha: 0.34),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: palette.accentAlt.withValues(alpha: 0.24),
                    blurRadius: 30,
                    spreadRadius: -6,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: gradient,
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: onPressed,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: minWidth,
                  minHeight: height,
                  maxHeight: height,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand mark: a luminous rounded tile carrying the eye glyph.
class CvEyeMark extends StatelessWidget {
  const CvEyeMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final radius = size * 0.3;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.accent, palette.accentAlt],
        ),
        boxShadow: [
          BoxShadow(
            color: palette.accent.withValues(alpha: 0.38),
            blurRadius: size * 0.55,
            offset: Offset(0, size * 0.16),
          ),
        ],
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(
          Icons.visibility_rounded,
          size: size * 0.58,
          color: palette.onAccent,
        ),
      ),
    );
  }
}

/// Small translucent label used for tiers, durations and status chips.
class CvTag extends StatelessWidget {
  const CvTag({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.background,
    this.border,
    this.fontSize = 11,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final Color? background;
  final Color? border;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final fg = color ?? palette.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background ?? fg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: border ?? fg.withValues(alpha: 0.30),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 3, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              height: 1.25,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded icon tile with a soft tint, used in lists and stat cards.
class CvIconBadge extends StatelessWidget {
  const CvIconBadge({
    super.key,
    required this.icon,
    this.color,
    this.size = 36,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final fg = color ?? palette.accent;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            fg.withValues(alpha: 0.24),
            fg.withValues(alpha: 0.08),
          ],
        ),
        border: Border.all(color: fg.withValues(alpha: 0.24)),
      ),
      child: Icon(icon, size: size * 0.52, color: fg),
    );
  }
}

/// Scenic illustration used on cards, the home hero and the player canvas.
class CvScenic extends StatelessWidget {
  const CvScenic({
    super.key,
    this.variant = 0,
    this.height = 160,
    this.showOrb = false,
    this.pulse = 0.5,
    this.child,
    this.borderRadius = 14,
    this.topLeft,
    this.bottomLeft,
    this.center,
  });

  final int variant;
  final double height;
  final bool showOrb;
  final double pulse;
  final Widget? child;
  final double borderRadius;
  final Widget? topLeft;
  final Widget? bottomLeft;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _LandscapePainter(palette, variant),
              ),
            ),
            if (showOrb)
              Center(
                child: _TargetOrb(palette: palette, pulse: pulse),
              ),
            if (center != null) Center(child: center),
            if (topLeft != null)
              Positioned(left: 12, top: 12, child: topLeft!),
            if (bottomLeft != null)
              Positioned(left: 12, bottom: 12, child: bottomLeft!),
            if (child != null) child!,
          ],
        ),
      ),
    );
  }
}

class _LandscapePainter extends CustomPainter {
  _LandscapePainter(this.palette, this.variant);

  final CvPalette palette;
  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;
    final seed = variant + 1;

    final skyRect = Offset.zero & size;
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.sceneTop,
            Color.lerp(palette.sceneMid, palette.sceneBottom, 0.35)!,
            variant.isEven
                ? palette.sceneBottom
                : Color.lerp(palette.sceneBottom, palette.sceneMid, 0.4)!,
          ],
          stops: const [0, 0.58, 1],
        ).createShader(skyRect),
    );

    final random = math.Random(seed * 17);
    for (var i = 0; i < 34; i++) {
      final x = random.nextDouble() * w;
      final y = random.nextDouble() * h * 0.58;
      canvas.drawCircle(
        Offset(x, y),
        0.4 + random.nextDouble() * 1.1,
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.25 + random.nextDouble() * 0.5,
          ),
      );
    }

    final accent = variant.isEven ? palette.accent : palette.accentAlt;
    final secondary = variant.isEven ? palette.accentAlt : palette.accent;

    for (var band = 0; band < 2; band++) {
      final baseY = h * (0.18 + band * 0.12);
      final path = Path()..moveTo(0, baseY + 30);
      for (var x = 0.0; x <= w; x += w / 16) {
        final y = baseY +
            math.sin(x / w * math.pi * (2.4 + band) + seed * 1.3) *
                (h * 0.07);
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, baseY + h * 0.3)
        ..lineTo(0, baseY + h * 0.3)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            colors: [
              accent.withValues(alpha: 0.28 - band * 0.08),
              secondary.withValues(alpha: 0.14 - band * 0.04),
              accent.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTWH(0, baseY - 20, w, h * 0.4))
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 12),
      );
    }

    // Celestial body sits high on the right for every variant.
    final moon = Offset(w * (0.70 + (variant % 3) * 0.05), h * 0.30);
    final moonR = h * 0.11;
    canvas.drawCircle(
      moon,
      moonR * 3.4,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: 0.34),
            accent.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: moon, radius: moonR * 3.4)),
    );
    canvas.drawCircle(
      moon,
      moonR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [
            Colors.white.withValues(alpha: 0.95),
            Color.lerp(accent, Colors.white, 0.25)!,
          ],
        ).createShader(Rect.fromCircle(center: moon, radius: moonR)),
    );

    final horizon = h * (0.64 + (variant % 2) * 0.04);
    for (var layer = 0; layer < 2; layer++) {
      final baseline = horizon + layer * h * 0.07;
      final path = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w; x += w / 40) {
        final t = x / w;
        final y = baseline -
            math.sin(t * math.pi * (1.6 + seed * 0.35) + seed + layer * 1.9)
                    .abs() *
                (h * (0.18 - layer * 0.05)) -
            math.sin(t * math.pi * 4.1 + seed * 2 + layer).abs() *
                (h * 0.04);
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = layer == 0
              ? palette.sceneRidge.withValues(alpha: 0.9)
              : Color.lerp(palette.sceneRidge, palette.sceneTop, 0.5)!
                  .withValues(alpha: 0.95),
      );
    }

    // Lake band with a shimmering reflection under the celestial body.
    final lakeTop = h * 0.82;
    final lakeRect = Rect.fromLTWH(0, lakeTop, w, h - lakeTop);
    canvas.drawRect(
      lakeRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.sceneLake.withValues(alpha: 0.92),
            palette.sceneTop.withValues(alpha: 0.98),
          ],
        ).createShader(lakeRect),
    );
    canvas.drawRect(
      Rect.fromLTWH(moon.dx - w * 0.05, lakeTop, w * 0.10, h - lakeTop),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.24),
            accent.withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromLTWH(moon.dx - w * 0.05, lakeTop, w * 0.10, h - lakeTop),
        ),
    );
    for (var i = 0; i < 5; i++) {
      final y = lakeTop + 4 + i * ((h - lakeTop) / 5.5);
      canvas.drawLine(
        Offset(w * (0.08 + i * 0.05), y),
        Offset(w * (0.92 - i * 0.07), y),
        Paint()
          ..color = accent.withValues(alpha: 0.10)
          ..strokeWidth = 1,
      );
    }

    // Pine silhouettes frame the shore for the forest variants.
    if (variant.isOdd) {
      for (final x in [w * 0.06, w * 0.11, w * 0.15, w * 0.88]) {
        final treeH = h * (0.22 + (x / w) * 0.1);
        final base = lakeTop + 2;
        final tree = Path()
          ..moveTo(x, base - treeH)
          ..lineTo(x + treeH * 0.22, base)
          ..lineTo(x - treeH * 0.22, base)
          ..close();
        canvas.drawPath(
          tree,
          Paint()..color = palette.sceneTop.withValues(alpha: 0.92),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LandscapePainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.variant != variant;
}

/// Luminous focal target drawn on the player canvas.
class _TargetOrb extends StatelessWidget {
  const _TargetOrb({required this.palette, required this.pulse});

  final CvPalette palette;
  final double pulse;

  @override
  Widget build(BuildContext context) {
    final scale = 0.94 + pulse * 0.10;
    return Transform.scale(
      scale: scale,
      child: SizedBox(
        width: 120,
        height: 120,
        child: Stack(
          alignment: Alignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.accent.withValues(alpha: 0.42),
                    palette.accentAlt.withValues(alpha: 0.16),
                    palette.accent.withValues(alpha: 0),
                  ],
                  stops: const [0.1, 0.55, 1],
                ),
              ),
              child: const SizedBox.expand(),
            ),
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.accentAlt.withValues(alpha: 0.45),
                  width: 1.5,
                ),
              ),
            ),
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.accent.withValues(alpha: 0.55),
                  width: 1.5,
                ),
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.96),
                    palette.accent,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: palette.accent.withValues(alpha: 0.65),
                    blurRadius: 26,
                    spreadRadius: 2,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thin luminous progress bar shared by onboarding and the player.
class CvProgressBar extends StatelessWidget {
  const CvProgressBar({super.key, required this.value, this.height = 4});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: palette.surfaceAlt.withValues(alpha: 0.8),
        valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
      ),
    );
  }
}
