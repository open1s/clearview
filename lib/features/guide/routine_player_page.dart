import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../../core/models/usage_event.dart';
import '../../core/content/routine_catalog.dart';
import '../../core/services/break_overlay_controller.dart';
import '../../core/services/multi_display_overlay_controller.dart';
import '../../core/services/eye_care_guide.dart';
import '../../core/services/usage_event_store.dart';
import '../../ui/theme.dart';

/// Where a routine session stands, reported to the shell so the journey home
/// can show an honest active/paused/interrupted strip (FR-01).
enum RoutineSessionPhase { running, paused, completed, stopped }

/// Point-in-time state of one routine session.
class RoutineSessionSnapshot {
  const RoutineSessionSnapshot({
    required this.routine,
    required this.phase,
    required this.stepIndex,
    required this.totalSteps,
    required this.stepProgress,
  });

  final GuideRoutine routine;
  final RoutineSessionPhase phase;
  final int stepIndex;
  final int totalSteps;
  final double stepProgress;
}

typedef RoutineSessionListener = void Function(RoutineSessionSnapshot snapshot);

/// FR-03 routine player: one step at a time with purpose, instruction, slim
/// progress, and always-visible pause/skip/stop. Visual treatment follows
/// docs/ux-guide.md §4.2/§5.3 — the countdown is a step property, never the
/// hero of the screen.
class RoutinePlayerPage extends StatefulWidget {
  const RoutinePlayerPage({
    super.key,
    required this.routine,
    this.eventStore,
    this.onSessionActiveChanged,
    this.onSessionSnapshot,
    this.overlay,
    this.multiDisplayOverlay,
  });

  final GuideRoutine routine;
  final UsageEventStore? eventStore;
  final ValueChanged<bool>? onSessionActiveChanged;

  /// Reports every session phase and step-progress change; the shell feeds
  /// this to the journey home strip.
  final RoutineSessionListener? onSessionSnapshot;

  /// Opt-in fullscreen overlay for the primary display; the player ends it on
  /// pause, stop, completion, and disposal.
  final BreakOverlayController? overlay;

  /// Opt-in passive guidance overlays on connected secondary displays
  /// (FR-10); started and ended at the same lifecycle points as [overlay].
  final MultiDisplayOverlayController? multiDisplayOverlay;

  @override
  RoutinePlayerPageState createState() => RoutinePlayerPageState();
}

class RoutinePlayerPageState extends State<RoutinePlayerPage>
    with SingleTickerProviderStateMixin {
  late final EyeCareGuide _guide;
  late final AnimationController _pulse;
  int _skippedSteps = 0;
  bool _recorded = false;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _guide = EyeCareGuide(onChanged: _handleGuideChanged, steps: widget.routine.steps);
    _pulse = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  }

  @override
  void dispose() {
    _pulse.dispose();
    _guide.dispose();
    widget.onSessionActiveChanged?.call(false);
    _endOverlays();
    super.dispose();
  }

  void _startOverlays() {
    final multi = widget.multiDisplayOverlay;
    if (widget.overlay != null) unawaited(widget.overlay!.start());
    if (multi != null) unawaited(multi.start());
  }

  void _endOverlays() {
    unawaited(widget.overlay?.end());
    unawaited(widget.multiDisplayOverlay?.end());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updatePulse();
  }

  bool get _reducedMotion => MediaQuery.disableAnimationsOf(context);

  /// The gentle pulse is the only looping animation in the core product and
  /// is disabled under reduced motion (ux-guide §2.6).
  void _updatePulse() {
    final shouldAnimate = _guide.isRunning && !_reducedMotion;
    if (shouldAnimate && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!shouldAnimate && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  void _handleGuideChanged() {
    if (_guide.isCompleted) {
      widget.onSessionActiveChanged?.call(false);
      _endOverlays();
      _recordCompletion();
    }
    _updatePulse();
    _emitSession();
    if (mounted) setState(() {});
  }

  /// Reports the session phase and step progress to the shell. Emits nothing
  /// before the first start: a never-started routine is not a session.
  void _emitSession() {
    final listener = widget.onSessionSnapshot;
    if (listener == null || !_guide.hasStarted) return;
    final phase = _stopped
        ? RoutineSessionPhase.stopped
        : _guide.isCompleted
            ? RoutineSessionPhase.completed
            : _guide.isRunning
                ? RoutineSessionPhase.running
                : RoutineSessionPhase.paused;
    listener(RoutineSessionSnapshot(
      routine: widget.routine,
      phase: phase,
      stepIndex: _guide.stepIndex,
      totalSteps: _guide.totalSteps,
      stepProgress: _guide.stepProgress,
    ));
  }

  void _recordCompletion() {
    if (_recorded) return;
    _recorded = true;
    final store = widget.eventStore;
    if (store == null) return;
    // FR-06: the event must reconcile with what happened, so skipped steps
    // count only for the time actually spent in them. A zero elapsed time
    // (everything skipped instantly) records nothing rather than fabricating
    // a duration the store would reject.
    final elapsed = _guide.elapsed;
    if (elapsed <= Duration.zero) return;
    unawaited(store.record(widget.routine.eventType, elapsed).catchError((Object _) {}));
  }

  /// Starts (or restarts) the routine on behalf of the journey home; the
  /// shell calls this through its GlobalKey after navigating here.
  void startSession() => _start();

  /// Ends the session on behalf of a secondary-display overlay's skip button
  /// (FR-10). The press itself is the user's consent, so unlike [_stop] there
  /// is no extra confirm; an unfinished session records an interruption, and
  /// the overlays are cleaned up by [_exitRoutine].
  void skipFromOverlay() {
    if (_guide.isCompleted) {
      _exitRoutine();
      return;
    }
    if (_guide.hasStarted) {
      _recordSignal(UsageEventType.interrupted, _guide.elapsed);
    }
    _exitRoutine();
  }

  void _start() {
    setState(() {
      _stopped = false;
      _recorded = false;
      _skippedSteps = 0;
    });
    _beginSession();
  }

  void _resume() => _beginSession();

  void _beginSession() {
    _guide.start();
    widget.onSessionActiveChanged?.call(true);
    _startOverlays();
    _updatePulse();
    _emitSession();
  }

  void _pause() {
    _guide.pause();
    widget.onSessionActiveChanged?.call(false);
    _endOverlays();
    _updatePulse();
    _emitSession();
    setState(() {});
  }

  void _skipStep() {
    final stepElapsed = _guide.currentStep.duration - _guide.remaining;
    setState(() => _skippedSteps += 1);
    _guide.skipStep();
    _recordSignal(UsageEventType.skipped, stepElapsed);
  }

  Future<void> _stop() async {
    // ux-guide §4.2: the confirm exists to warn about losing unfinished
    // progress; with nothing incomplete left there is nothing to confirm.
    if (_guide.isCompleted) {
      _exitRoutine();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('结束这次引导？'),
        content: const Text('已完成的步骤会保留，这次引导不会记为完成。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('结束')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // FR-06: a confirmed stop of a started session is an interruption, kept
    // distinct from completions so aggregates reconcile with what happened.
    if (_guide.hasStarted) {
      _recordSignal(UsageEventType.interrupted, _guide.elapsed);
    }
    _exitRoutine();
  }

  /// Signal events may carry zero elapsed time; completions are validated by
  /// the store instead (FR-06).
  void _recordSignal(UsageEventType type, Duration duration) {
    final store = widget.eventStore;
    if (store == null) return;
    unawaited(store.record(type, duration).catchError((Object _) {}));
  }

  void _exitRoutine() {
    setState(() => _stopped = true);
    // Report the stop while the guide still counts as started; reset() below
    // clears it and would suppress the emission.
    _emitSession();
    _guide.reset();
    widget.onSessionActiveChanged?.call(false);
    _endOverlays();
    _updatePulse();
  }

  void _finish() {
    _guide.reset();
    setState(() => _recorded = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final guide = _guide;

    final Widget body;
    if (_stopped) {
      body = _buildStopped(palette);
    } else if (guide.isCompleted) {
      body = _buildCompleted(palette);
    } else if (!guide.hasStarted) {
      body = _buildReady(palette);
    } else {
      body = _buildStep(guide, palette);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _pause,
      },
      child: Focus(
        autofocus: true,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _panel(CvPalette palette, {required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: child,
      );

  Widget _buildReady(CvPalette palette) {
    final routine = widget.routine;
    final minutes = routine.totalDuration.inMinutes;
    return _panel(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(routine.name, style: TextStyle(fontSize: 20, height: 28 / 20, fontWeight: FontWeight.w600, color: palette.ink)),
          const SizedBox(height: 8),
          Text(routine.purpose, style: TextStyle(fontSize: 15, height: 22 / 15, color: palette.muted)),
          const SizedBox(height: 4),
          Text('共 ${routine.steps.length} 步 · 约 ${minutes == 0 ? 1 : minutes} 分钟',
              style: TextStyle(fontSize: 13, height: 18 / 13, color: palette.muted)),
          if (routine.note != null) ...[
            const SizedBox(height: 4),
            Text(routine.note!, style: TextStyle(fontSize: 11, height: 16 / 11, color: palette.faint)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.onAccent,
              minimumSize: const Size(120, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: _start,
            child: const Text('开始'),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(EyeCareGuide guide, CvPalette palette) {
    final routine = widget.routine;
    final step = guide.currentStep;
    final stepNumber = guide.stepIndex + 1;
    final total = guide.totalSteps;
    final isPaused = !guide.isRunning;
    final isLastStep = guide.stepIndex >= total - 1;
    final showPreview = !isPaused &&
        !isLastStep &&
        guide.remaining <= const Duration(seconds: 3);

    return _panel(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(routine.name,
                    style: TextStyle(fontSize: 20, height: 28 / 20, fontWeight: FontWeight.w600, color: palette.ink)),
              ),
              Text('第 $stepNumber 步 · 共 $total 步',
                  style: TextStyle(fontSize: 13, height: 18 / 13, color: palette.muted)),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: '第 $stepNumber 步，共 $total 步',
            child: LinearProgressIndicator(
              value: stepNumber / total,
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              backgroundColor: palette.surfaceAlt,
              valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
            ),
          ),
          const SizedBox(height: 24),
          Semantics(
            liveRegion: true,
            label: '第 $stepNumber 步：${step.instruction}',
            child: AnimatedSwitcher(
            duration: _reducedMotion ? const Duration(milliseconds: 120) : const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOut,
            transitionBuilder: (child, animation) {
              if (_reducedMotion) {
                return FadeTransition(opacity: animation, child: child);
              }
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(animation),
                  child: child,
                ),
              );
            },
            child: Column(
              key: ValueKey(guide.stepIndex),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (step.purpose.isNotEmpty)
                  Text(step.purpose, style: TextStyle(fontSize: 13, height: 18 / 13, color: palette.muted)),
                const SizedBox(height: 4),
                Text(step.instruction,
                    style: TextStyle(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600, color: palette.ink)),
              ],
            ),
          ),
          ),
          const SizedBox(height: 16),
          _buildCueZone(step, guide, palette),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  // Quantized to 5-second buckets so screen readers are not
                  // re-announced on every one-second tick.
                  label: isPaused
                      ? '已暂停'
                      : '本步剩余约 ${(guide.remaining.inSeconds + 4) ~/ 5 * 5} 秒',
                  child: LinearProgressIndicator(
                    value: guide.stepProgress,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(2),
                    backgroundColor: palette.surfaceAlt,
                    valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                isPaused ? '已暂停' : '约 ${guide.remaining.inSeconds} 秒',
                style: TextStyle(fontSize: 13, height: 18 / 13, color: palette.muted),
              ),
            ],
          ),
          if (showPreview) ...[
            const SizedBox(height: 8),
            Text('下一步：${routine.steps[guide.stepIndex + 1].title}',
                style: TextStyle(fontSize: 13, height: 18 / 13, color: palette.faint)),
          ],
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isPaused)
                FilledButton(
                  style: _primaryStyle(palette),
                  onPressed: _resume,
                  child: const Text('继续'),
                )
              else
                OutlinedButton(
                  style: _secondaryStyle(palette),
                  onPressed: _pause,
                  child: const Text('暂停'),
                ),
              TextButton(
                style: _textStyle(palette),
                onPressed: _skipStep,
                child: const Text('跳过此步'),
              ),
              TextButton(
                style: _textStyle(palette),
                onPressed: _stop,
                child: const Text('结束'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCueZone(GuideStep step, EyeCareGuide guide, CvPalette palette) {
    final isLookAway = step.type == GuideStepType.lookFar;
    final dot = Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(shape: BoxShape.circle, color: palette.accent),
    );
    return Container(
      height: 160,
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_reducedMotion || !guide.isRunning)
            Opacity(opacity: 0.85, child: dot)
          else
            FadeTransition(
              opacity: Tween<double>(begin: 0.7, end: 1.0).animate(
                CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
              ),
              child: dot,
            ),
          if (isLookAway) ...[
            const SizedBox(height: 12),
            Text(
              '请看向真实物体——屏幕上的动画不能代替远眺。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, height: 16 / 11, color: palette.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompleted(CvPalette palette) {
    final total = _guide.totalSteps;
    final completed = total - _skippedSteps;
    final recap = _skippedSteps == 0 ? '完成了 $total 步中的 $total 步。' : '完成了 $completed 步，也很好。';
    return _panel(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_circle_outline, color: palette.success, size: 48),
          const SizedBox(height: 16),
          Text(recap, style: TextStyle(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600, color: palette.ink)),
          const SizedBox(height: 8),
          Text('接下来可以起身活动一下，喝口水，再回到屏幕。',
              style: TextStyle(fontSize: 15, height: 22 / 15, color: palette.muted)),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.onAccent,
              minimumSize: const Size(120, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: _finish,
            child: const Text('完成'),
          ),
        ],
      ),
    );
  }

  Widget _buildStopped(CvPalette palette) {
    return _panel(
      palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('引导已结束。', style: TextStyle(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600, color: palette.ink)),
          const SizedBox(height: 8),
          Text('需要时可以随时重新开始，按你的节奏来。',
              style: TextStyle(fontSize: 15, height: 22 / 15, color: palette.muted)),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: palette.onAccent,
              minimumSize: const Size(120, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: _start,
            child: const Text('重新开始'),
          ),
        ],
      ),
    );
  }

  ButtonStyle _primaryStyle(CvPalette palette) => FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        minimumSize: const Size(72, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      );

  ButtonStyle _secondaryStyle(CvPalette palette) => OutlinedButton.styleFrom(
        foregroundColor: palette.ink,
        side: BorderSide(color: palette.border),
        minimumSize: const Size(72, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      );

  ButtonStyle _textStyle(CvPalette palette) => TextButton.styleFrom(
        foregroundColor: palette.accent,
        minimumSize: const Size(64, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      );
}
