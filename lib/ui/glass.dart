import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Frosted glass container: blur + translucent gradient fill + hairline border.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 18,
    this.tint,
    this.borderColor,
    this.blur = 18,
    this.glow,
    this.hoverLift = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final Color? borderColor;

  /// Backdrop blur sigma; 0 skips the BackdropFilter entirely.
  final double blur;

  /// Optional soft outer glow color, drawn as a BoxShadow.
  final Color? glow;

  /// On mouse hover, slightly brighten the fill and lift 2px.
  final bool hoverLift;

  @override
  Widget build(BuildContext context) {
    final border = borderColor ?? CvColors.glassLine;
    final fill = tint ?? CvColors.glassFill;

    final panel = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        enabled: blur > 0,
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [fill, fill.withValues(alpha: 0.4)],
            ),
            border: Border.all(color: border),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (!hoverLift && glow == null) return panel;

    return _HoverablePanel(
      hoverLift: hoverLift,
      glow: glow,
      radius: radius,
      child: panel,
    );
  }
}

class _HoverablePanel extends StatefulWidget {
  const _HoverablePanel({
    required this.child,
    required this.hoverLift,
    required this.glow,
    required this.radius,
  });

  final Widget child;
  final bool hoverLift;
  final Color? glow;
  final double radius;

  @override
  State<_HoverablePanel> createState() => _HoverablePanelState();
}

class _HoverablePanelState extends State<_HoverablePanel> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final lifted = widget.hoverLift && _hovering;
    final glowColor = widget.glow;
    final shadows = glowColor == null
        ? null
        : [
            BoxShadow(
              color: glowColor.withValues(alpha: lifted ? 0.35 : 0.22),
              blurRadius: lifted ? 32 : 24,
              spreadRadius: lifted ? 1 : 0,
            ),
          ];

    return MouseRegion(
      onEnter:
          widget.hoverLift ? (_) => setState(() => _hovering = true) : null,
      onExit:
          widget.hoverLift ? (_) => setState(() => _hovering = false) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, lifted ? -2 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          boxShadow: shadows,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Slow drifting aurora blobs behind content.
///
/// [animated] defaults to true and drives an endlessly repeating controller —
/// pages that rely on pumpAndSettle in widget tests must pass animated: false.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({
    super.key,
    required this.child,
    this.colors = CvColors.heroGradient,
    this.animated = true,
  });

  final Widget child;
  final List<Color> colors;
  final bool animated;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
    );
    if (widget.animated) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Stack(
              fit: StackFit.expand,
              children: [
                for (var i = 0; i < widget.colors.length; i++)
                  _AuroraBlob(
                    color: widget.colors[i % widget.colors.length],
                    index: i,
                    count: widget.colors.length,
                    size: size,
                    phase: widget.animated
                        ? _controller.value
                        : (i + 1) / (widget.colors.length + 1),
                  ),
                widget.child,
              ],
            );
          },
        );
      },
    );
  }
}

class _AuroraBlob extends StatelessWidget {
  const _AuroraBlob({
    required this.color,
    required this.index,
    required this.count,
    required this.size,
    required this.phase,
  });

  final Color color;
  final int index;
  final int count;
  final Size size;

  /// Normalized time in [0, 1); fixed when the background is not animated.
  final double phase;

  // Each blob drifts on its own Lissajous path; the small integer frequency
  // pairs keep the combined motion from visibly repeating.
  static const _freqX = [1, 2, 3, 2];
  static const _freqY = [2, 1, 2, 3];

  @override
  Widget build(BuildContext context) {
    final angle = phase * 2 * math.pi;
    final dx = _freqX[index % _freqX.length];
    final dy = _freqY[index % _freqY.length];

    final blobSize = size.shortestSide * (0.55 + 0.05 * (index % 3));
    final blob = Container(
      width: blobSize,
      height: blobSize,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0)],
        ),
      ),
    );

    return Align(
      alignment: Alignment(
        _baseX(index, count) + 0.18 * math.sin(angle * dx),
        _baseY(index, count) + 0.18 * math.sin(angle * dy),
      ),
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: blob,
      ),
    );
  }

  static double _baseX(int index, int count) =>
      -0.9 + 1.8 * (index + 0.5) / count;

  static double _baseY(int index, int count) => index.isEven ? -0.7 : 0.7;
}

/// Text painted with the flowing hero gradient.
class GradientText extends StatelessWidget {
  const GradientText(
    this.text, {
    super.key,
    this.style,
    this.gradient = CvColors.heroGradient,
  });

  final String text;
  final TextStyle? style;
  final List<Color> gradient;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        colors: gradient,
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(bounds),
      child: Text(text, style: style),
    );
  }
}

/// Soft radial glow blob for decoration.
class GlowOrb extends StatelessWidget {
  const GlowOrb({super.key, required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// Primary CTA with a flowing gradient background and subtle press/hover scale.
class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gradient = CvColors.heroGradient,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final List<Color> gradient;
  final EdgeInsetsGeometry padding;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final colors = enabled
        ? widget.gradient
        : widget.gradient
            .map((c) => c.withValues(alpha: 0.35))
            .toList(growable: false);

    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(colors: colors),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: widget.gradient.first.withValues(alpha: 0.30),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onPressed,
            onHighlightChanged: (highlight) =>
                setState(() => _pressed = highlight),
            borderRadius: BorderRadius.circular(14),
            hoverColor: Colors.white.withValues(alpha: 0.10),
            child: Padding(
              padding: widget.padding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 18, color: const Color(0xFFF4F8FF)),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: Color(0xFFF4F8FF),
                      fontWeight: FontWeight.w600,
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
