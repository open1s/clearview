import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/content/routine_catalog.dart';
import '../../core/services/eye_care_guide.dart';
import '../../ui/theme.dart';
import '../../ui/visuals.dart';

/// Floating micro-break companion: a 20-second 20-20-20 pause that lives on
/// top of whatever page the user is working on.
///
/// It never navigates and never starts by itself: the ring waits in its ready
/// state until the user presses 开始. The breathing halo only animates while a
/// step is actually running and honours the platform's reduced-motion setting.
/// Completion reports the time actually spent; postponing, closing, or a
/// paused session never reports a completion.
class MicroBreakCard extends StatefulWidget {
  const MicroBreakCard({
    super.key,
    this.routine = microBreakRoutine,
    this.onCompleted,
    this.onSnooze,
    this.onClose,
    this.autoCloseAfterCompletion = const Duration(milliseconds: 1800),
  });

  final GuideRoutine routine;

  /// Fired once when the last step finishes, with the time actually spent in
  /// running steps.
  final void Function(Duration elapsed)? onCompleted;

  /// Fired when the user postpones the break; the owner decides whether and
  /// for how long reminders are deferred.
  final void Function(int minutes)? onSnooze;

  /// Fired when the user closes the card or its completion recap auto-closes.
  final VoidCallback? onClose;

  /// How long the completion state stays visible before [onClose] is called.
  final Duration autoCloseAfterCompletion;

  @override
  State<MicroBreakCard> createState() => _MicroBreakCardState();
}

class _MicroBreakCardState extends State<MicroBreakCard>
    with SingleTickerProviderStateMixin {
  late final EyeCareGuide _guide;
  late final AnimationController _breath;
  Timer? _autoClose;
  bool _reducedMotion = false;
  bool _reportedCompletion = false;

  @override
  void initState() {
    super.initState();
    _guide = EyeCareGuide(onChanged: _onGuideChanged, steps: widget.routine.steps);
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    _syncBreath();
  }

  @override
  void dispose() {
    _autoClose?.cancel();
    _guide.dispose();
    _breath.dispose();
    super.dispose();
  }

  void _syncBreath() {
    final shouldAnimate = _guide.isRunning && !_reducedMotion;
    if (shouldAnimate) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else if (_breath.isAnimating) {
      _breath.stop();
    }
  }

  void _onGuideChanged() {
    if (!mounted) return;
    if (_guide.isCompleted && !_reportedCompletion) {
      _reportedCompletion = true;
      widget.onCompleted?.call(_guide.elapsed);
      _autoClose?.cancel();
      _autoClose = Timer(widget.autoCloseAfterCompletion, () {
        if (mounted) widget.onClose?.call();
      });
    }
    _syncBreath();
    setState(() {});
  }

  void _start() => _guide.start();
  void _pause() => _guide.pause();
  void _resume() => _guide.start();

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final step = _guide.currentStep;
    final completed = _guide.isCompleted;
    final started = _guide.hasStarted;
    final running = _guide.isRunning;
    final seconds = _guide.remaining.inSeconds;

    return Semantics(
      container: true,
      // Keep the card as its own labelled node so the start/pause/snooze
      // controls inside stay reachable for assistive technology.
      explicitChildNodes: true,
      label: '工作微休息：${widget.routine.name}',
      child: CvGlass(
        padding: const EdgeInsets.all(20),
        radius: 24,
        glow: true,
        width: 344,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CvTag(
                  label: '工作微休息 · 20-20-20',
                  icon: Icons.air_rounded,
                  color: palette.accent,
                ),
                const Spacer(),
                IconButton(
                  tooltip: '关闭微休息',
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  color: palette.muted,
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: Semantics(
                    label: completed
                        ? '已完成'
                        : started
                            ? '剩余约 ${(seconds + 4) ~/ 5 * 5} 秒'
                            : '准备开始，共 ${step.duration.inSeconds} 秒',
                    child: AnimatedBuilder(
                      animation: _breath,
                      builder: (context, child) => CustomPaint(
                        painter: _BreathRingPainter(
                          progress: _guide.stepProgress,
                          breath: running && !_reducedMotion ? _breath.value : 0.5,
                          completed: completed,
                          accent: completed ? palette.success : palette.accent,
                          accentAlt: palette.accentAlt,
                          track: palette.glassBorder.withValues(alpha: 0.16),
                        ),
                        child: child,
                      ),
                      child: Center(
                        child: completed
                            ? Icon(Icons.check_rounded,
                                size: 34, color: palette.success)
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$seconds',
                                    style: TextStyle(
                                      fontSize: 30,
                                      height: 1.05,
                                      fontWeight: FontWeight.w600,
                                      color: palette.ink,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    '秒',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: palette.faint,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        completed ? '眼睛休息好了' : step.title,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          completed ? '继续专注，稍后再来一次。' : step.instruction,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: palette.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (completed)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '已记录这次微休息',
                      style: TextStyle(fontSize: 12, color: palette.success),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: palette.accent,
                      minimumSize: const Size(0, CvTokens.controlMinHeight),
                    ),
                    onPressed: widget.onClose,
                    child: const Text('好的'),
                  ),
                ],
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!started)
                    CvPrimaryButton(
                      label: '开始',
                      icon: Icons.play_arrow_rounded,
                      minWidth: 104,
                      height: 42,
                      onPressed: _start,
                    )
                  else if (running)
                    OutlinedButton.icon(
                      style: _secondaryStyle(palette),
                      onPressed: _pause,
                      icon: const Icon(Icons.pause_rounded, size: 18),
                      label: const Text('暂停'),
                    )
                  else
                    CvPrimaryButton(
                      label: '继续',
                      icon: Icons.play_arrow_rounded,
                      minWidth: 104,
                      height: 42,
                      onPressed: _resume,
                    ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: palette.muted,
                      minimumSize: const Size(0, CvTokens.controlMinHeight),
                    ),
                    onPressed: () => widget.onSnooze?.call(5),
                    child: const Text('稍后'),
                  ),
                  if (started)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: palette.muted,
                        minimumSize: const Size(0, CvTokens.controlMinHeight),
                      ),
                      onPressed: widget.onClose,
                      child: const Text('结束'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _secondaryStyle(CvPalette palette) => OutlinedButton.styleFrom(
        foregroundColor: palette.ink,
        side: BorderSide(color: palette.glassBorder.withValues(alpha: 0.24)),
        minimumSize: const Size(72, 42),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
}

/// Progress ring with a soft breathing halo behind it. The halo breathes with
/// [breath] (0..1); the arc shows [progress] through the current step.
class _BreathRingPainter extends CustomPainter {
  const _BreathRingPainter({
    required this.progress,
    required this.breath,
    required this.completed,
    required this.accent,
    required this.accentAlt,
    required this.track,
  });

  final double progress;
  final double breath;
  final bool completed;
  final Color accent;
  final Color accentAlt;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 8;

    final halo = Paint()
      ..color = accent.withValues(alpha: 0.10 + 0.10 * breath)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawCircle(center, radius - 2 + 5 * breath, halo);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    final sweep = progress.clamp(0.0, 1.0);
    if (sweep <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 6
      ..shader = SweepGradient(
        colors: completed ? [accent, accent] : [accentAlt, accent],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * sweep, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _BreathRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.breath != breath ||
      oldDelegate.completed != completed ||
      oldDelegate.accent != accent ||
      oldDelegate.accentAlt != accentAlt ||
      oldDelegate.track != track;
}
