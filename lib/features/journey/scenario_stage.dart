import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/scenario/scenario_engine.dart';
import '../../ui/theme.dart';

/// Colour and light for one [ScenarioPeriod]. The stage is always a night-blue
/// scene so its palette is deliberately independent of the light/dark theme.
class ScenarioPalette {
  const ScenarioPalette({
    required this.deep,
    required this.mid,
    required this.horizon,
    required this.glow,
    required this.bodyX,
    required this.bodyY,
    required this.stars,
    required this.moon,
  });

  final Color deep;
  final Color mid;
  final Color horizon;
  final Color glow;

  /// Where the sun or moon sits in the scene (fractions of width/height).
  final double bodyX;
  final double bodyY;
  final int stars;
  final bool moon;

  static ScenarioPalette of(ScenarioPeriod period) => switch (period) {
        ScenarioPeriod.dawn => const ScenarioPalette(
            deep: Color(0xFF090F2B),
            mid: Color(0xFF272857),
            horizon: Color(0xFFC96B4E),
            glow: Color(0xFFFFC58E),
            bodyX: 0.74,
            bodyY: 0.60,
            stars: 54,
            moon: false,
          ),
        ScenarioPeriod.morning => const ScenarioPalette(
            deep: Color(0xFF05182C),
            mid: Color(0xFF10415E),
            horizon: Color(0xFF7FC3D6),
            glow: Color(0xFFE6F7FF),
            bodyX: 0.76,
            bodyY: 0.42,
            stars: 18,
            moon: false,
          ),
        ScenarioPeriod.afternoon => const ScenarioPalette(
            deep: Color(0xFF06182F),
            mid: Color(0xFF15465E),
            horizon: Color(0xFFE2A768),
            glow: Color(0xFFFFD79A),
            bodyX: 0.78,
            bodyY: 0.54,
            stars: 12,
            moon: false,
          ),
        ScenarioPeriod.dusk => const ScenarioPalette(
            deep: Color(0xFF120D2B),
            mid: Color(0xFF3B2450),
            horizon: Color(0xFFD86C58),
            glow: Color(0xFFFFA07C),
            bodyX: 0.72,
            bodyY: 0.64,
            stars: 64,
            moon: false,
          ),
        ScenarioPeriod.night => const ScenarioPalette(
            deep: Color(0xFF03061A),
            mid: Color(0xFF0B1238),
            horizon: Color(0xFF1C2C63),
            glow: Color(0xFFA6B8FF),
            bodyX: 0.76,
            bodyY: 0.32,
            stars: 120,
            moon: true,
          ),
      };
}

/// Full-bleed scene for the journey home: a living landscape, one line the
/// guide says, and the single action that fits the moment.
class ScenarioStage extends StatelessWidget {
  const ScenarioStage({
    super.key,
    required this.period,
    required this.phase,
    required this.eyebrow,
    required this.title,
    required this.narrative,
    required this.masterLines,
    required this.captionIndex,
    required this.actions,
    this.statusLine,
    this.statusColor,
    this.ringValue,
    this.ringLabel,
    this.titleSize = 46,
    this.topRight,
    this.bottomLeft,
    this.bottomRight,
  });

  final ScenarioPeriod period;

  /// 0..1 ambient cycle shared by the scene, the guide orb and the caption.
  final double phase;
  final String eyebrow;
  final String title;
  final String narrative;
  final List<String> masterLines;
  final int captionIndex;

  /// Primary and secondary actions for the current moment.
  final Widget actions;

  /// Reason or step line shown above the title (e.g. why now, which step).
  final String? statusLine;
  final Color? statusColor;

  /// 0..1 progress of the guide ring; null keeps the ring breathing only.
  final double? ringValue;
  final String? ringLabel;
  final double titleSize;
  final Widget? topRight;
  final Widget? bottomLeft;
  final Widget? bottomRight;

  @override
  Widget build(BuildContext context) {
    final atmo = ScenarioPalette.of(period);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [atmo.deep, atmo.mid, Color.lerp(atmo.deep, atmo.mid, 0.4)!],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _StageBackdropPainter(atmo: atmo, phase: phase),
              ),
            ),
            // Keeps the copy legible over the brightest part of the scene.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    atmo.deep.withValues(alpha: 0.62),
                    atmo.deep.withValues(alpha: 0.18),
                    Colors.transparent,
                  ],
                  stops: const [0, 0.5, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(38, 30, 38, 28),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 820;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _Eyebrow(text: eyebrow, atmo: atmo, phase: phase),
                          ),
                          if (topRight != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 18),
                              child: topRight,
                            ),
                        ],
                      ),
                      Expanded(
                        child: wide
                            ? Row(
                                children: [
                                  Expanded(child: _copy(atmo)),
                                  const SizedBox(width: 28),
                                  _MasterOrb(
                                    atmo: atmo,
                                    phase: phase,
                                    size: 320,
                                    lines: masterLines,
                                    index: captionIndex,
                                    value: ringValue,
                                    label: ringLabel,
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _copy(atmo),
                                  const SizedBox(height: 26),
                                  _MasterOrb(
                                    atmo: atmo,
                                    phase: phase,
                                    size: 220,
                                    lines: masterLines,
                                    index: captionIndex,
                                    value: ringValue,
                                    label: ringLabel,
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (bottomLeft != null) bottomLeft!,
                          const Spacer(),
                          if (bottomRight != null) bottomRight!,
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _copy(ScenarioPalette atmo) {
    final heading = Text(
      title,
      style: TextStyle(
        fontSize: titleSize,
        height: 1.14,
        fontWeight: FontWeight.w600,
        letterSpacing: titleSize * 0.05,
        color: Colors.white.withValues(alpha: 0.97),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (statusLine != null) ...[
          _StatusPill(
            text: statusLine!,
            color: statusColor ?? atmo.glow,
            atmo: atmo,
          ),
          const SizedBox(height: 18),
        ],
        ShaderMask(
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              Color.lerp(Colors.white, atmo.glow, 0.6)!,
            ],
          ).createShader(rect),
          blendMode: BlendMode.srcIn,
          child: heading,
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(
            narrative,
            style: TextStyle(
              fontSize: 16,
              height: 1.75,
              color: Colors.white.withValues(alpha: 0.76),
            ),
          ),
        ),
        const SizedBox(height: 30),
        actions,
      ],
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow({required this.text, required this.atmo, required this.phase});

  final String text;
  final ScenarioPalette atmo;
  final double phase;

  @override
  Widget build(BuildContext context) {
    final pulse = 0.5 + 0.5 * math.sin(phase * 2 * math.pi);
    return Row(
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: atmo.glow.withValues(alpha: 0.10 + 0.12 * pulse),
                ),
              ),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color.lerp(atmo.glow, Colors.white, 0.4)!
                      .withValues(alpha: 0.65 + 0.35 * pulse),
                  boxShadow: [
                    BoxShadow(
                      color: atmo.glow.withValues(alpha: 0.85),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              letterSpacing: 2.0,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.58),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.text,
    required this.color,
    required this.atmo,
  });

  final String text;
  final Color color;
  final ScenarioPalette atmo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: atmo.deep.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.85), blurRadius: 9),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: color.withValues(alpha: 0.96),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The guide's presence: a breathing ring that carries the current line and,
/// when a measurement exists, the progress toward the next break.
class _MasterOrb extends StatelessWidget {
  const _MasterOrb({
    required this.atmo,
    required this.phase,
    required this.size,
    required this.lines,
    required this.index,
    this.value,
    this.label,
  });

  final ScenarioPalette atmo;
  final double phase;
  final double size;
  final List<String> lines;
  final int index;
  final double? value;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final line = lines[index % lines.length];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _MasterOrbPainter(atmo: atmo, phase: phase, value: value),
              ),
              Center(
                child: SizedBox(
                  width: size * 0.54,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 700),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: Text(
                      line,
                      key: ValueKey<int>(index % lines.length),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: size >= 280 ? 16.5 : 14,
                        height: 1.55,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                        color: Colors.white.withValues(alpha: 0.95),
                        shadows: [
                          Shadow(
                            color: atmo.glow.withValues(alpha: 0.45),
                            blurRadius: 22,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.self_improvement_rounded,
              size: 13,
              color: atmo.glow.withValues(alpha: 0.75),
            ),
            const SizedBox(width: 6),
            Text(
              '大师 · 临境带练',
              style: TextStyle(
                fontSize: 11.5,
                letterSpacing: 1.4,
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
        if (label != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MasterOrbPainter extends CustomPainter {
  _MasterOrbPainter({required this.atmo, required this.phase, this.value});

  final ScenarioPalette atmo;
  final double phase;
  final double? value;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    final breathe = 0.5 + 0.5 * math.sin(phase * 2 * math.pi);

    for (var i = 0; i < 3; i++) {
      final t = (phase + i / 3) % 1.0;
      canvas.drawCircle(
        c,
        r * (0.64 + 0.36 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = atmo.glow.withValues(alpha: 0.2 * (1 - t)),
      );
    }

    final core = r * (0.62 + 0.02 * breathe);
    canvas.drawCircle(
      c,
      core,
      Paint()
        ..shader = RadialGradient(
          colors: [
            atmo.glow.withValues(alpha: 0.24),
            atmo.mid.withValues(alpha: 0.16),
            atmo.mid.withValues(alpha: 0),
          ],
          stops: const [0, 0.62, 1],
        ).createShader(Rect.fromCircle(center: c, radius: core)),
    );
    canvas.drawCircle(
      c,
      core,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = atmo.glow.withValues(alpha: 0.22),
    );

    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = atmo.glow.withValues(alpha: 0.12);
    for (var i = 0; i < 48; i++) {
      final a = i / 48 * 2 * math.pi;
      final direction = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + direction * (r * 0.70), c + direction * (r * 0.75), tickPaint);
    }

    final ringRadius = r * 0.87;
    canvas.drawCircle(
      c,
      ringRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = atmo.glow.withValues(alpha: 0.14),
    );

    final progress = value;
    if (progress != null && progress > 0) {
      final swept = progress.clamp(0.0, 1.0);
      final rect = Rect.fromCircle(center: c, radius: ringRadius);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * swept,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeCap = StrokeCap.round
          ..color = atmo.glow.withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * swept,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(atmo.glow, Colors.white, 0.35)!,
      );
      final angle = -math.pi / 2 + 2 * math.pi * swept;
      final head = c + Offset(math.cos(angle), math.sin(angle)) * ringRadius;
      canvas.drawCircle(
        head,
        10,
        Paint()
          ..color = atmo.glow.withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.drawCircle(head, 4.2, Paint()..color = Colors.white.withValues(alpha: 0.96));
    }
  }

  @override
  bool shouldRepaint(_MasterOrbPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.value != value ||
      oldDelegate.atmo != atmo;
}

class _StageBackdropPainter extends CustomPainter {
  _StageBackdropPainter({required this.atmo, required this.phase});

  final ScenarioPalette atmo;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;
    final horizon = h * 0.70;
    final breathe = 0.5 + 0.5 * math.sin(phase * 2 * math.pi);

    final skyRect = Rect.fromLTWH(0, 0, w, horizon);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            atmo.deep,
            atmo.mid,
            Color.lerp(atmo.mid, atmo.horizon, 0.6)!,
            atmo.horizon,
          ],
          stops: const [0, 0.42, 0.78, 1],
        ).createShader(skyRect),
    );

    final body = Offset(w * atmo.bodyX, h * atmo.bodyY);
    final haloRadius = h * (0.46 + 0.03 * breathe);
    canvas.drawCircle(
      body,
      haloRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            atmo.glow.withValues(alpha: 0.30),
            atmo.glow.withValues(alpha: 0.07),
            atmo.glow.withValues(alpha: 0),
          ],
          stops: const [0, 0.34, 1],
        ).createShader(Rect.fromCircle(center: body, radius: haloRadius)),
    );
    canvas.drawCircle(
      body,
      h * 0.045,
      Paint()
        ..color = Color.lerp(atmo.glow, Colors.white, 0.55)!.withValues(alpha: 0.85)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
    if (atmo.moon) {
      // Crescent: the lit disc with an offset shadow disc cutting into it.
      canvas.saveLayer(Offset.zero & size, Paint());
      canvas.drawCircle(body, h * 0.030, Paint()..color = Colors.white.withValues(alpha: 0.95));
      canvas.drawCircle(
        body.translate(h * 0.015, -h * 0.010),
        h * 0.028,
        Paint()..blendMode = BlendMode.clear,
      );
      canvas.restore();
    } else {
      canvas.drawCircle(body, h * 0.030, Paint()..color = Colors.white.withValues(alpha: 0.95));
    }

    final stars = math.Random(7);
    for (var i = 0; i < atmo.stars; i++) {
      final x = stars.nextDouble() * w;
      final y = stars.nextDouble() * horizon * 0.88;
      final radius = 0.5 + stars.nextDouble() * 1.3;
      final seed = stars.nextDouble();
      final alpha = 0.16 + stars.nextDouble() * 0.5;
      final twinkle = 0.55 + 0.45 * math.sin(phase * 2 * math.pi + seed * 6.283);
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()
          ..color = Color.lerp(Colors.white, atmo.glow, 0.4)!
              .withValues(alpha: alpha * twinkle),
      );
    }

    final farRidge = Path()..moveTo(0, horizon);
    for (var x = 0.0; x <= w; x += w / 48) {
      final t = x / w;
      final y = horizon -
          h * 0.058 * (0.55 + 0.45 * math.sin(t * 5.3 + 0.7)) -
          h * 0.026 * math.sin(t * 11 + 2.1);
      farRidge.lineTo(x, y);
    }
    farRidge
      ..lineTo(w, horizon)
      ..close();
    canvas.drawPath(
      farRidge,
      Paint()..color = Color.lerp(atmo.deep, atmo.horizon, 0.22)!.withValues(alpha: 0.85),
    );

    final nearRidge = Path()..moveTo(0, horizon + 1);
    for (var x = 0.0; x <= w; x += w / 64) {
      final t = x / w;
      final y = horizon -
          h * 0.026 * (0.5 + 0.5 * math.sin(t * 8.4 + 1.9)) -
          h * 0.016 * math.sin(t * 17 + 0.3);
      nearRidge.lineTo(x, y);
    }
    nearRidge
      ..lineTo(w, horizon + 1)
      ..close();
    canvas.drawPath(
      nearRidge,
      Paint()..color = Color.lerp(atmo.deep, Colors.black, 0.3)!.withValues(alpha: 0.92),
    );

    final waterRect = Rect.fromLTWH(0, horizon, w, h - horizon);
    canvas.drawRect(
      waterRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(atmo.horizon, atmo.mid, 0.5)!, atmo.deep],
        ).createShader(waterRect),
    );

    for (var i = 0; i < 16; i++) {
      final t = i / 15;
      final y = horizon + 6 + (h - horizon - 24) * t * t;
      final spread = w * (0.035 + 0.08 * t);
      final wobble = math.sin(phase * 2 * math.pi + i * 0.9) * spread * 0.22;
      final band = Rect.fromCenter(
        center: Offset(body.dx + wobble, y),
        width: spread,
        height: 1.4 + 1.8 * t,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(band, const Radius.circular(4)),
        Paint()..color = atmo.glow.withValues(alpha: 0.22 * (1 - t * 0.7)),
      );
    }

    final motes = math.Random(19);
    for (var i = 0; i < 26; i++) {
      final x = motes.nextDouble() * w;
      final y = horizon * (0.32 + motes.nextDouble() * 0.62);
      final drift = math.sin(phase * 2 * math.pi + i) * 12;
      final rise = ((phase + i * 0.137) % 1.0) * 28 - 14;
      final radius = 0.8 + motes.nextDouble() * 1.6;
      final alpha = 0.10 + 0.26 * (0.5 + 0.5 * math.sin(phase * 2 * math.pi + i * 1.7));
      canvas.drawCircle(
        Offset(x + drift, y + rise),
        radius,
        Paint()
          ..color = atmo.glow.withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
      );
    }

    final fogRect = Rect.fromLTWH(0, horizon - h * 0.06, w, h * 0.12);
    canvas.drawRect(
      fogRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            atmo.horizon.withValues(alpha: 0),
            atmo.glow.withValues(alpha: 0.10),
            atmo.horizon.withValues(alpha: 0),
          ],
        ).createShader(fogRect),
    );

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.48)],
          stops: const [0.55, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_StageBackdropPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.atmo != atmo;
}

/// Translucent pill rendered on the stage; quiet unless emphasized.
class StageAction extends StatelessWidget {
  const StageAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final tint = color ?? palette.accent;
    final foreground = emphasized
        ? Color.lerp(tint, Colors.white, 0.35)!
        : Colors.white.withValues(alpha: 0.84);
    final radius = BorderRadius.circular(999);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: emphasized
              ? tint.withValues(alpha: 0.20)
              : Colors.white.withValues(alpha: 0.07),
          border: Border.all(
            color: emphasized
                ? tint.withValues(alpha: 0.55)
                : Colors.white.withValues(alpha: 0.16),
          ),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: radius),
          onTap: onPressed,
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: foreground),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: emphasized ? FontWeight.w600 : FontWeight.w500,
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
