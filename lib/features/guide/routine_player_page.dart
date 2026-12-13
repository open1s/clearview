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
import '../../ui/visuals.dart';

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
    this.onEventRecorded,
    this.onSessionActiveChanged,
    this.onSessionSnapshot,
    this.onViewRecords,
    this.onExit,
    this.overlay,
    this.multiDisplayOverlay,
  });

  final GuideRoutine routine;
  final UsageEventStore? eventStore;

  /// Called after an event has been written to [eventStore] so the shell can
  /// refresh the records page and journey home with the saved event.
  final VoidCallback? onEventRecorded;
  final ValueChanged<bool>? onSessionActiveChanged;

  /// Reports every session phase and step-progress change; the shell feeds
  /// this to the journey home strip.
  final RoutineSessionListener? onSessionSnapshot;

  /// Optional shell hook behind the recap's 查看训练记录 action; the button
  /// only appears when this is provided.
  final VoidCallback? onViewRecords;

  /// Optional shell hook behind the recap's 返回训练首页 action; when null
  /// the player resets to its ready state in place.
  final VoidCallback? onExit;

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

  // Spec §8 self-report: purely local recap UI state, never persisted and
  // never interpreted as a measured outcome.
  String? _selfReport;
  bool _selfReportDismissed = false;

  @override
  void initState() {
    super.initState();
    _guide = EyeCareGuide(onChanged: _handleGuideChanged, steps: widget.routine.steps);
    _pulse = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  }

  @override
  void didUpdateWidget(covariant RoutinePlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final active = _guide.isRunning;
    if (oldWidget.overlay != widget.overlay && active) {
      unawaited(oldWidget.overlay?.end());
      if (widget.overlay != null) unawaited(widget.overlay!.start());
    }
    if (oldWidget.multiDisplayOverlay != widget.multiDisplayOverlay && active) {
      unawaited(oldWidget.multiDisplayOverlay?.end());
      if (widget.multiDisplayOverlay != null) {
        unawaited(widget.multiDisplayOverlay!.start());
      }
    }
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
    unawaited(store.record(widget.routine.eventType, elapsed)
        .then((_) => widget.onEventRecorded?.call())
        .catchError((Object _) {}));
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
      _selfReport = null;
      _selfReportDismissed = false;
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
    if (_guide.isCompleted) return;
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
    if (confirmed != true || !mounted || _guide.isCompleted) return;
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

    // Spec §4 keyboard contract: Space toggles pause/resume and Escape opens
    // the paused state, but only while a session is running or paused — never
    // from the ready/recap screens, and never in a way that discards a
    // session (stopping still goes through the confirmation dialog).
    final canControlKey = !_stopped && guide.hasStarted && !guide.isCompleted;
    return CallbackShortcuts(
      bindings: {
        if (canControlKey) const SingleActivator(LogicalKeyboardKey.escape): _pause,
        if (canControlKey && guide.isRunning)
          const SingleActivator(LogicalKeyboardKey.space): _pause,
        if (canControlKey && !guide.isRunning)
          const SingleActivator(LogicalKeyboardKey.space): _resume,
      },
      child: Focus(
        autofocus: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: body,
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconFor(GuideStepType type) => switch (type) {
        GuideStepType.lookFar => Icons.landscape_outlined,
        GuideStepType.slowBlink => Icons.visibility_outlined,
        GuideStepType.closeEyes => Icons.bedtime_outlined,
        GuideStepType.posture => Icons.accessibility_new_rounded,
      };

  int _sceneFor(GuideStepType type) => switch (type) {
        GuideStepType.lookFar => 0,
        GuideStepType.slowBlink => 1,
        GuideStepType.closeEyes => 2,
        GuideStepType.posture => 3,
      };

  Widget _buildReady(CvPalette palette) {
    final routine = widget.routine;
    final minutes = routine.totalDuration.inMinutes;
    return CvGlass(
      padding: const EdgeInsets.all(26),
      radius: 24,
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CvEyeMark(size: 42),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CvTag(
                      label: '准备开始',
                      icon: Icons.spa_outlined,
                    ),
                    const SizedBox(height: 8),
                    Text(routine.name,
                        style: TextStyle(
                            fontSize: 24,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: palette.ink)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(routine.purpose,
              style: TextStyle(
                  fontSize: 14.5, height: 1.55, color: palette.muted)),
          const SizedBox(height: 4),
          Text('共 ${routine.steps.length} 步 · 约 ${minutes == 0 ? 1 : minutes} 分钟',
              style: TextStyle(
                  fontSize: 13, height: 1.4, color: palette.faint)),
          if (routine.note != null) ...[
            const SizedBox(height: 4),
            Text(routine.note!,
                style: TextStyle(
                    fontSize: 11.5, height: 1.5, color: palette.faint)),
          ],
          const SizedBox(height: 16),
          CvScenic(
            variant: 0,
            height: 142,
            showOrb: true,
            borderRadius: 16,
            topLeft: CvTag(
              label: '约 ${minutes == 0 ? 1 : minutes} 分钟',
              icon: Icons.schedule_rounded,
              color: palette.ink,
              background: palette.sceneTop.withValues(alpha: 0.45),
              border: palette.glassBorder.withValues(alpha: 0.22),
            ),
            bottomLeft: CvTag(
              label: '${routine.steps.length} 步引导',
              icon: Icons.format_list_numbered_rounded,
              color: palette.accent,
              background: palette.sceneTop.withValues(alpha: 0.45),
              border: palette.accent.withValues(alpha: 0.24),
            ),
          ),
          const SizedBox(height: 18),
          CvPrimaryButton(
            label: '开始',
            icon: Icons.play_arrow_rounded,
            minWidth: 140,
            height: 46,
            onPressed: _start,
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
    final statusLabel = isPaused ? '已暂停' : '约 ${guide.remaining.inSeconds} 秒';

    final stepBody = LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 560;
        final cue = SizedBox(
          width: narrow ? double.infinity : 196,
          height: 140,
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) => CvScenic(
              variant: _sceneFor(step.type),
              height: 140,
              showOrb: true,
              pulse: _reducedMotion || !guide.isRunning ? 0.5 : _pulse.value,
              borderRadius: 16,
            ),
          ),
        );
        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (step.purpose.isNotEmpty)
              Text(step.purpose,
                  style: TextStyle(
                      fontSize: 13, height: 1.45, color: palette.accent)),
            if (step.purpose.isNotEmpty) const SizedBox(height: 5),
            Text(step.instruction,
                style: TextStyle(
                    fontSize: 17,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: palette.ink)),
            if (step.type == GuideStepType.lookFar) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 14, color: palette.faint),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '请看向真实物体——屏幕上的动画不能代替远眺。',
                      style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: palette.muted),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
        if (narrow) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [cue, const SizedBox(height: 14), details],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            cue,
            const SizedBox(width: 18),
            Expanded(child: details),
          ],
        );
      },
    );

    return CvGlass(
      padding: const EdgeInsets.all(24),
      radius: 24,
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CvIconBadge(
                icon: _iconFor(step.type),
                size: 36,
                color: palette.accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(routine.name,
                    style: TextStyle(
                        fontSize: 17,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: palette.ink)),
              ),
              const SizedBox(width: 8),
              CvTag(
                label: '第 $stepNumber 步 · 共 $total 步',
                icon: Icons.format_list_numbered_rounded,
                color: palette.accent,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: '第 $stepNumber 步，共 $total 步',
            child: CvProgressBar(value: stepNumber / total, height: 4),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: palette.glass.withValues(alpha: 0.45),
              border: Border.all(
                color: palette.glassBorder.withValues(alpha: 0.12),
              ),
            ),
            child: Semantics(
              liveRegion: true,
              label: '第 $stepNumber 步：${step.instruction}',
              child: AnimatedSwitcher(
                duration: _reducedMotion
                    ? const Duration(milliseconds: 120)
                    : const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOut,
                transitionBuilder: (child, animation) {
                  if (_reducedMotion) {
                    return FadeTransition(opacity: animation, child: child);
                  }
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                              begin: const Offset(0, 0.04),
                              end: Offset.zero)
                          .animate(animation),
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey(guide.stepIndex),
                  child: stepBody,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  // Quantized to 5-second buckets so screen readers are not
                  // re-announced on every one-second tick.
                  label: isPaused
                      ? '已暂停'
                      : '本步剩余约 ${(guide.remaining.inSeconds + 4) ~/ 5 * 5} 秒',
                  child: CvProgressBar(
                      value: guide.stepProgress, height: 4),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  fontWeight: isPaused ? FontWeight.w600 : FontWeight.w400,
                  color: isPaused ? palette.accent : palette.muted,
                ),
              ),
            ],
          ),
          if (showPreview) ...[
            const SizedBox(height: 8),
            Text('下一步：${routine.steps[guide.stepIndex + 1].title}',
                style: TextStyle(
                    fontSize: 12.5, height: 1.4, color: palette.faint)),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (isPaused)
                Tooltip(
                  message: '快捷键：空格',
                  child: CvPrimaryButton(
                    label: '继续',
                    icon: Icons.play_arrow_rounded,
                    minWidth: 104,
                    height: 42,
                    onPressed: _resume,
                  ),
                )
              else
                Tooltip(
                  message: '快捷键：空格',
                  child: OutlinedButton.icon(
                    style: _secondaryStyle(palette),
                    onPressed: _pause,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: const Text('暂停'),
                  ),
                ),
              TextButton(
                style: _textStyle(palette),
                onPressed: _skipStep,
                child: const Text('跳过此步'),
              ),
              Tooltip(
                message: 'Esc 键会先暂停，不会直接结束',
                child: TextButton(
                  style: _textStyle(palette, muted: true),
                  onPressed: _stop,
                  child: const Text('结束'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Display form of the recorded duration; the recap must reconcile with
  /// the event the store received (spec §8 acceptance).
  String _formatElapsed(Duration elapsed) {
    final minutes = elapsed.inMinutes;
    final seconds = elapsed.inSeconds % 60;
    if (minutes == 0) return '$seconds 秒';
    if (seconds == 0) return '$minutes 分钟';
    return '$minutes 分 $seconds 秒';
  }

  Widget _buildCompleted(CvPalette palette) {
    final total = _guide.totalSteps;
    final completed = total - _skippedSteps;
    final summary = _skippedSteps == 0
        ? '已完成 $completed/$total 步 · 本次用时 ${_formatElapsed(_guide.elapsed)}'
        : '已完成 $completed/$total 步；未完成步骤已记录 · 本次用时 ${_formatElapsed(_guide.elapsed)}';
    return CvGlass(
      padding: const EdgeInsets.all(26),
      radius: 24,
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CvIconBadge(
                icon: Icons.check_rounded,
                size: 46,
                color: palette.success,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('训练已完成',
                        style: TextStyle(
                            fontSize: 23,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: palette.ink)),
                    const SizedBox(height: 6),
                    Text(summary,
                        style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            fontWeight: FontWeight.w500,
                            color: palette.success)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('接下来可以起身活动一下，喝口水，再回到屏幕。',
              style: TextStyle(
                  fontSize: 14.5, height: 1.55, color: palette.muted)),
          const SizedBox(height: 16),
          _buildSelfReport(palette),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CvPrimaryButton(
                label: '返回训练首页',
                icon: Icons.home_outlined,
                height: 44,
                minWidth: 140,
                onPressed: () {
                  _finish();
                  widget.onExit?.call();
                },
              ),
              if (widget.onViewRecords != null)
                OutlinedButton.icon(
                  style: _secondaryStyle(palette),
                  onPressed: widget.onViewRecords,
                  icon: const Icon(Icons.bar_chart_rounded, size: 18),
                  label: const Text('查看训练记录'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static const _selfReportChoices = ['轻松', '一般', '略疲惫'];

  /// Optional subjective self-report (spec §8): neutral choices, explicit
  /// 跳过, and a plain statement that this is the user's own feeling — not a
  /// measurement, not persisted, and not interpreted by the app.
  Widget _buildSelfReport(CvPalette palette) {
    if (_selfReport != null) {
      return Row(
        children: [
          Icon(Icons.favorite_border_rounded,
              size: 16, color: palette.success),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '你的主观感受：$_selfReport。谢谢你的反馈。',
              style: TextStyle(fontSize: 14, height: 1.5, color: palette.muted),
            ),
          ),
        ],
      );
    }
    if (_selfReportDismissed) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.glass.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.glassBorder.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('现在感觉如何？',
              style: TextStyle(
                  fontSize: 14.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: palette.ink)),
          const SizedBox(height: 4),
          Text('这是你的主观感受，只显示在这里，不会被保存或评分。',
              style: TextStyle(fontSize: 12.5, height: 1.5, color: palette.muted)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final choice in _selfReportChoices)
                OutlinedButton(
                  style: _secondaryStyle(palette),
                  onPressed: () => setState(() => _selfReport = choice),
                  child: Text(choice),
                ),
              TextButton(
                style: _textStyle(palette, muted: true),
                onPressed: () => setState(() => _selfReportDismissed = true),
                child: const Text('跳过'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStopped(CvPalette palette) {
    return CvGlass(
      padding: const EdgeInsets.all(26),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CvIconBadge(
            icon: Icons.pause_rounded,
            size: 42,
            color: palette.muted,
          ),
          const SizedBox(height: 14),
          Text('引导已结束。',
              style: TextStyle(
                  fontSize: 20,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: palette.ink)),
          const SizedBox(height: 8),
          Text('需要时可以随时重新开始，按你的节奏来。',
              style: TextStyle(
                  fontSize: 14.5, height: 1.55, color: palette.muted)),
          const SizedBox(height: 20),
          CvPrimaryButton(
            label: '重新开始',
            icon: Icons.replay_rounded,
            minWidth: 140,
            height: 44,
            onPressed: _start,
          ),
        ],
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

  ButtonStyle _textStyle(CvPalette palette, {bool muted = false}) =>
      TextButton.styleFrom(
        foregroundColor: muted ? palette.muted : palette.accent,
        minimumSize: const Size(64, 42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
}
