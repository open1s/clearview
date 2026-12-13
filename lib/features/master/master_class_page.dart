import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../../core/content/routine_catalog.dart';
import '../../core/models/usage_event.dart';
import '../../core/services/eye_care_guide.dart';
import '../../core/services/master_lesson.dart';
import '../../core/services/usage_event_store.dart';
import '../../ui/theme.dart';
import '../../ui/visuals.dart';

/// 大师临境带练: the same eye-care routine, taught the way a teacher teaches
/// in the room — the master demonstrates each movement first, then paces the
/// user through the repetitions with a rhythm ring, a breath orb and a spoken
/// caption, one step at a time.
///
/// The step clock is still [EyeCareGuide]; [MasterLesson] only turns it into
/// a rhythm to watch and copy. Nothing is inferred about the user's eyes: the
/// page never scores, detects or judges whether the user followed.
class MasterClassPage extends StatefulWidget {
  const MasterClassPage({
    super.key,
    this.routine = breakRoutine,
    this.eventStore,
    this.onEventRecorded,
    this.onCompleted,
    this.onSessionActiveChanged,
    this.onViewRecords,
    this.onExit,
  });

  final GuideRoutine routine;
  final UsageEventStore? eventStore;

  /// Called after an event has been written to [eventStore] so the shell can
  /// refresh the records page and journey home with the saved event.
  final VoidCallback? onEventRecorded;

  /// Fired once when the last step finishes, with the time actually spent in
  /// running steps.
  final void Function(Duration elapsed)? onCompleted;

  /// Lets the shell keep reminder delivery quiet while a class is running.
  final ValueChanged<bool>? onSessionActiveChanged;

  /// Optional shell hook behind the recap's 查看训练记录 action; the button
  /// only appears when this is provided.
  final VoidCallback? onViewRecords;

  /// Optional shell hook behind the recap's 完成 action; when null the page
  /// resets to its ready state in place.
  final VoidCallback? onExit;

  @override
  State<MasterClassPage> createState() => _MasterClassPageState();
}

class _MasterClassPageState extends State<MasterClassPage>
    with SingleTickerProviderStateMixin {
  late final EyeCareGuide _guide;
  late final AnimationController _ambient;
  int _skippedSteps = 0;
  bool _recorded = false;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    _guide = EyeCareGuide(onChanged: _handleGuideChanged, steps: widget.routine.steps);
    _ambient = AnimationController(vsync: this, duration: const Duration(seconds: 26));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateAmbient();
  }

  @override
  void dispose() {
    _ambient.dispose();
    _guide.dispose();
    widget.onSessionActiveChanged?.call(false);
    super.dispose();
  }

  bool get _reducedMotion => MediaQuery.disableAnimationsOf(context);

  /// The drifting stage only moves while a class is actually running and the
  /// platform has not asked for reduced motion.
  void _updateAmbient() {
    final shouldAnimate = _guide.isRunning && !_reducedMotion;
    if (shouldAnimate && !_ambient.isAnimating) {
      _ambient.repeat();
    } else if (!shouldAnimate && _ambient.isAnimating) {
      _ambient.stop();
    }
  }

  void _handleGuideChanged() {
    if (_guide.isCompleted) {
      widget.onSessionActiveChanged?.call(false);
      _recordCompletion();
    }
    _updateAmbient();
    if (mounted) setState(() {});
  }

  void _recordCompletion() {
    if (_recorded) return;
    _recorded = true;
    // FR-06: skipped steps count only for the time actually spent in them, and
    // an instantly-skipped class records nothing rather than a fabricated
    // duration the store would reject.
    final elapsed = _guide.elapsed;
    if (elapsed <= Duration.zero) return;
    widget.onCompleted?.call(elapsed);
    final store = widget.eventStore;
    if (store == null) return;
    unawaited(store.record(widget.routine.eventType, elapsed)
        .then((_) => widget.onEventRecorded?.call())
        .catchError((Object _) {}));
  }

  /// Signal events may carry zero elapsed time; completions are validated by
  /// the store instead (FR-06).
  void _recordSignal(UsageEventType type, Duration duration) {
    final store = widget.eventStore;
    if (store == null) return;
    unawaited(store.record(type, duration).catchError((Object _) {}));
  }

  void _start() {
    setState(() {
      _stopped = false;
      _recorded = false;
      _skippedSteps = 0;
    });
    _guide.start();
    widget.onSessionActiveChanged?.call(true);
    _updateAmbient();
  }

  /// Continues a paused class without touching the running totals.
  void _resume() {
    if (_guide.isCompleted || !_guide.hasStarted) return;
    _guide.start();
    widget.onSessionActiveChanged?.call(true);
    _updateAmbient();
  }

  /// Restarts the whole class from the recap or the stopped state.
  void _restart() {
    _guide.reset();
    _start();
  }

  void _pause() {
    _guide.pause();
    widget.onSessionActiveChanged?.call(false);
    _updateAmbient();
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
    if (_guide.isCompleted) {
      _exitClass();
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('结束这次带练？'),
        content: const Text('已完成的步骤会保留，这次带练不会记为完成。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('结束')),
        ],
      ),
    );
    if (confirmed != true || !mounted || _guide.isCompleted) return;
    if (_guide.hasStarted) {
      _recordSignal(UsageEventType.interrupted, _guide.elapsed);
    }
    _exitClass();
  }

  void _exitClass() {
    setState(() => _stopped = true);
    _guide.reset();
    widget.onSessionActiveChanged?.call(false);
    _updateAmbient();
  }

  void _finish() {
    _guide.reset();
    setState(() {
      _recorded = false;
      _skippedSteps = 0;
    });
  }

  String _formatElapsed(Duration elapsed) {
    final minutes = elapsed.inMinutes;
    final seconds = elapsed.inSeconds % 60;
    if (minutes == 0) return '$seconds 秒';
    if (seconds == 0) return '$minutes 分钟';
    return '$minutes 分 $seconds 秒';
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
      body = _buildLesson(palette);
    }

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
              constraints: const BoxConstraints(maxWidth: 920),
              child: body,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Ready: the master introduces the class and the four movements.
  // ---------------------------------------------------------------------------

  Widget _buildReady(CvPalette palette) {
    final routine = widget.routine;
    final minutes = routine.totalDuration.inMinutes;
    final first = routine.steps.first;
    final previewCue = MasterLesson.cueFor(step: first, remaining: first.duration);
    return CvGlass(
      padding: const EdgeInsets.all(24),
      radius: 28,
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const CvEyeMark(size: 42),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CvTag(
                      label: '大师临境带练',
                      icon: Icons.self_improvement_rounded,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      routine.name,
                      style: TextStyle(
                        fontSize: 24,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ),
              ),
              CvTag(
                label: '${routine.steps.length} 步 · 约 ${minutes == 0 ? 1 : minutes} 分钟',
                icon: Icons.schedule_rounded,
                color: palette.muted,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            MasterLesson.welcomeLine,
            style: TextStyle(fontSize: 14.5, height: 1.55, color: palette.muted),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final stage = _buildStage(
                palette,
                step: first,
                cue: previewCue,
                active: false,
                caption: MasterLesson.openingLine(first),
                beatLabel: '大师准备中',
              );
              final outline = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < routine.steps.length; i++)
                    Padding(
                      padding: EdgeInsets.only(bottom: i == routine.steps.length - 1 ? 0 : 8),
                      child: _StepOutlineRow(
                        index: i + 1,
                        step: routine.steps[i],
                        palette: palette,
                      ),
                    ),
                ],
              );
              if (constraints.maxWidth < 760) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    stage,
                    const SizedBox(height: 14),
                    outline,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: stage),
                  const SizedBox(width: 16),
                  Expanded(flex: 5, child: outline),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CvPrimaryButton(
                label: '开始带练',
                icon: Icons.play_arrow_rounded,
                minWidth: 150,
                height: 46,
                onPressed: _start,
              ),
              Text(
                '全程约 ${minutes == 0 ? 1 : minutes} 分钟 · 每一步都可以暂停或跳过',
                style: TextStyle(fontSize: 12.5, height: 1.4, color: palette.faint),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Lesson: the master demonstrates, then leads the user repetition by
  // repetition.
  // ---------------------------------------------------------------------------

  Widget _buildLesson(CvPalette palette) {
    final guide = _guide;
    final step = guide.currentStep;
    final stepNumber = guide.stepIndex + 1;
    final total = guide.totalSteps;
    final isPaused = !guide.isRunning;
    final cue = MasterLesson.cueFor(step: step, remaining: guide.remaining);
    final caption = isPaused ? '已暂停，按「继续」我们再接着练。' : cue.line;

    return CvGlass(
      padding: const EdgeInsets.all(22),
      radius: 28,
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CvEyeMark(size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '大师临境带练',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.2,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${widget.routine.name} · ${step.title}',
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CvTag(
                label: '第 $stepNumber 步 · 共 $total 步',
                icon: Icons.format_list_numbered_rounded,
                color: palette.accent,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: '第 $stepNumber 步，共 $total 步',
            child: CvProgressBar(value: stepNumber / total, height: 4),
          ),
          const SizedBox(height: 16),
          _buildStage(
            palette,
            step: step,
            cue: cue,
            active: guide.isRunning,
            caption: caption,
            beatLabel: _beatLabel(cue.beat),
          ),
          const SizedBox(height: 14),
          _buildTickerRow(palette, step: step, cue: cue, isPaused: isPaused),
          const SizedBox(height: 8),
          Text(
            step.instruction,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.5,
              fontWeight: FontWeight.w500,
              color: palette.ink,
            ),
          ),
          if (step.type == GuideStepType.lookFar) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 14, color: palette.faint),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '请看向真实物体——屏幕上的动画不能代替远眺。',
                    style: TextStyle(fontSize: 11.5, height: 1.5, color: palette.muted),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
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
              if (isPaused)
                Text(
                  '已暂停',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: palette.accent,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _beatLabel(MasterBeat beat) => switch (beat) {
        MasterBeat.demonstrate => '示范中',
        MasterBeat.follow => '跟我练',
        MasterBeat.praise => '收一收',
      };

  /// The cue word the user copies right now, plus how far into the repetitions
  /// the step is. Repetitions are shown as dots so the user can see "three
  /// more" without reading a number first.
  Widget _buildTickerRow(
    CvPalette palette, {
    required GuideStep step,
    required MasterCue cue,
    required bool isPaused,
  }) {
    final accent = _glowFor(step.type);
    final dots = cue.repetitions > 0 && cue.repetitions <= 20
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= cue.repetitions; i++)
                Container(
                  width: 5,
                  height: i <= cue.repetition ? 14 : 8,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    color: i < cue.repetition
                        ? accent
                        : i == cue.repetition
                            ? accent
                            : palette.faint.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(3),
                    boxShadow: i == cue.repetition
                        ? [BoxShadow(color: accent.withValues(alpha: 0.55), blurRadius: 8)]
                        : null,
                  ),
                ),
            ],
          )
        : null;

    return Semantics(
      liveRegion: true,
      label: isPaused ? '已暂停' : '现在：${cue.cue}',
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _ambient,
            builder: (context, child) {
              final pulse = _ambient.isAnimating ? _ambient.value : 0.35;
              final bright = 0.55 + 0.45 * math.sin(pulse * 2 * math.pi).abs();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: isPaused ? 0.35 : bright),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: isPaused ? 0.15 : 0.5),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    cue.cue,
                    style: TextStyle(
                      fontSize: 24,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: isPaused ? palette.muted : palette.ink,
                    ),
                  ),
                ],
              );
            },
          ),
          Text(
            cue.repetitions > 0 ? '第 ${cue.repetition} / ${cue.repetitions} 次' : '保持住',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
          if (dots != null) dots,
          CvTag(
            label: '约 ${_guide.remaining.inSeconds} 秒',
            icon: Icons.hourglass_bottom_rounded,
            color: palette.faint,
            fontSize: 11,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Recap and stopped states.
  // ---------------------------------------------------------------------------

  Widget _buildCompleted(CvPalette palette) {
    final total = _guide.totalSteps;
    final completed = total - _skippedSteps;
    final summary = _skippedSteps == 0
        ? '跟完 $completed/$total 步 · 本次用时 ${_formatElapsed(_guide.elapsed)}'
        : '跟完 $completed/$total 步；跳过的步骤已记录 · 本次用时 ${_formatElapsed(_guide.elapsed)}';
    return CvGlass(
      padding: const EdgeInsets.all(26),
      radius: 28,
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
                    Text(
                      '这一课完成了',
                      style: TextStyle(
                        fontSize: 23,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      summary,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                        color: palette.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            MasterLesson.completionLine,
            style: TextStyle(fontSize: 14.5, height: 1.55, color: palette.muted),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CvPrimaryButton(
                label: '完成',
                icon: Icons.check_rounded,
                height: 44,
                minWidth: 120,
                onPressed: () {
                  _finish();
                  widget.onExit?.call();
                },
              ),
              OutlinedButton.icon(
                style: _secondaryStyle(palette),
                onPressed: _restart,
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text('再跟练一遍'),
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

  Widget _buildStopped(CvPalette palette) {
    return CvGlass(
      padding: const EdgeInsets.all(26),
      radius: 28,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CvIconBadge(
            icon: Icons.pause_rounded,
            size: 42,
            color: palette.muted,
          ),
          const SizedBox(height: 14),
          Text(
            '这一课先停在这里。',
            style: TextStyle(
              fontSize: 20,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '需要时随时可以重新开始，我会再带你走一遍。',
            style: TextStyle(fontSize: 14.5, height: 1.55, color: palette.muted),
          ),
          const SizedBox(height: 20),
          CvPrimaryButton(
            label: '重新开始',
            icon: Icons.replay_rounded,
            minWidth: 140,
            height: 44,
            onPressed: _restart,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // The stage: the master, the rhythm ring and the spoken caption.
  // ---------------------------------------------------------------------------

  Color _glowFor(GuideStepType type) => switch (type) {
        GuideStepType.lookFar => const Color(0xFF7FE0D4),
        GuideStepType.slowBlink => const Color(0xFF93B8FF),
        GuideStepType.closeEyes => const Color(0xFFB9A8FF),
        GuideStepType.posture => const Color(0xFF9BE6B4),
      };

  Widget _buildStage(
    CvPalette palette, {
    required GuideStep step,
    required MasterCue cue,
    required bool active,
    required String caption,
    required String beatLabel,
  }) {
    final glow = _glowFor(step.type);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: AspectRatio(
        aspectRatio: 16 / 8.6,
        child: AnimatedBuilder(
          animation: _ambient,
          builder: (context, _) {
            final phase = _reducedMotion ? 0.0 : _ambient.value;
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _MasterStagePainter(
                    type: step.type,
                    cue: cue,
                    phase: phase,
                    animate: !_reducedMotion && active,
                    glow: glow,
                  ),
                ),
                Positioned(
                  left: 16,
                  top: 14,
                  child: _StageChip(
                    label: 'CLEARVIEW  /  临境课堂',
                    color: Colors.white70,
                    fontSize: 9.5,
                    letterSpacing: 1.4,
                  ),
                ),
                Positioned(
                  right: 16,
                  top: 14,
                  child: _StageChip(
                    label: beatLabel,
                    icon: active ? Icons.graphic_eq_rounded : Icons.self_improvement_rounded,
                    color: glow,
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: _MasterCaption(
                    line: caption,
                    accent: glow,
                    reducedMotion: _reducedMotion,
                  ),
                ),
              ],
            );
          },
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

  ButtonStyle _textStyle(CvPalette palette, {bool muted = false}) =>
      TextButton.styleFrom(
        foregroundColor: muted ? palette.muted : palette.accent,
        minimumSize: const Size(64, 42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
}

/// The master's spoken caption, placed inside the stage right under the figure.
class _MasterCaption extends StatelessWidget {
  const _MasterCaption({
    required this.line,
    required this.accent,
    required this.reducedMotion,
  });

  final String line;
  final Color accent;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: '老师：$line',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
        decoration: BoxDecoration(
          color: const Color(0x8C060B16),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.record_voice_over_rounded, size: 12, color: accent),
                const SizedBox(width: 6),
                Text(
                  '大师说',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.2,
                    letterSpacing: 2.0,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            AnimatedSwitcher(
              duration: reducedMotion
                  ? const Duration(milliseconds: 100)
                  : const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topLeft,
                children: [...previous, if (current != null) current],
              ),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  line,
                  key: ValueKey(line),
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  const _StageChip({
    required this.label,
    required this.color,
    this.icon,
    this.fontSize = 11,
    this.letterSpacing = 0.4,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final double fontSize;
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 3, color: color),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              height: 1.2,
              letterSpacing: letterSpacing,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of the class outline on the ready screen.
class _StepOutlineRow extends StatelessWidget {
  const _StepOutlineRow({
    required this.index,
    required this.step,
    required this.palette,
  });

  final int index;
  final GuideStep step;
  final CvPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.glass.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.glassBorder.withValues(alpha: 0.10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CvIconBadge(icon: _iconFor(step.type), size: 30, color: palette.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$index · ${step.title}',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                if (step.purpose.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    step.purpose,
                    style: TextStyle(fontSize: 12.5, height: 1.45, color: palette.muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '约 ${step.duration.inSeconds} 秒',
            style: TextStyle(fontSize: 12, height: 1.4, color: palette.faint),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(GuideStepType type) => switch (type) {
        GuideStepType.lookFar => Icons.landscape_outlined,
        GuideStepType.slowBlink => Icons.visibility_outlined,
        GuideStepType.closeEyes => Icons.bedtime_outlined,
        GuideStepType.posture => Icons.accessibility_new_rounded,
      };
}

/// Paints the whole stage: a lit floor, the master figure breathing and
/// blinking on the cue rhythm, the rhythm ring around it, and the scenery the
/// current step looks toward.
class _MasterStagePainter extends CustomPainter {
  const _MasterStagePainter({
    required this.type,
    required this.cue,
    required this.phase,
    required this.animate,
    required this.glow,
  });

  final GuideStepType type;
  final MasterCue cue;

  /// 0..1 ambient loop; frozen when the class is paused or motion is reduced.
  final double phase;
  final bool animate;
  final Color glow;

  static const _deep = Color(0xFF080D1A);
  static const _ink = Color(0xFF0B1426);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Base room: deep, quiet, lit from behind the figure.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF0C1528),
            Color.lerp(const Color(0xFF16233C), glow, 0.10)!,
            _deep,
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glow.withValues(alpha: 0.30),
            glow.withValues(alpha: 0.08),
            glow.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(
          Rect.fromCircle(center: Offset(cx, h * 0.46), radius: w * 0.46),
        ),
    );

    _paintScenery(canvas, size);
    _paintLightCone(canvas, size);
    _paintMotes(canvas, size);
    _paintRing(canvas, size);
    _paintFigure(canvas, size);
    if (type == GuideStepType.lookFar) _paintBeacon(canvas, size);
  }

  void _paintScenery(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (type == GuideStepType.lookFar) {
      // A far ridge so "look into the distance" has somewhere to land.
      final ridge = Path()
        ..moveTo(0, h * 0.40)
        ..lineTo(w * 0.12, h * 0.345)
        ..lineTo(w * 0.24, h * 0.375)
        ..lineTo(w * 0.40, h * 0.315)
        ..lineTo(w * 0.54, h * 0.355)
        ..lineTo(w * 0.70, h * 0.325)
        ..lineTo(w * 0.86, h * 0.360)
        ..lineTo(w, h * 0.335);
      final fill = Path.from(ridge)
        ..lineTo(w, h * 0.52)
        ..lineTo(0, h * 0.52)
        ..close();
      canvas.drawPath(fill, Paint()..color = Colors.white.withValues(alpha: 0.035));
      canvas.drawPath(
        ridge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Color.lerp(glow, Colors.white, 0.35)!.withValues(alpha: 0.55),
      );
      return;
    }
    // Two calm studio arcs behind the figure.
    final center = Offset(w / 2, h * 0.60);
    for (final radius in [h * 0.40, h * 0.56, h * 0.74]) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.055),
      );
    }
  }

  void _paintLightCone(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cone = Path()
      ..moveTo(cx - w * 0.035, 0)
      ..lineTo(cx + w * 0.035, 0)
      ..lineTo(cx + w * 0.27, h)
      ..lineTo(cx - w * 0.27, h)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.055),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  void _paintMotes(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const count = 22;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final baseX = ((i * 37) % 100) / 100;
      final baseY = ((i * 61) % 100) / 100;
      final speed = 0.08 + (i % 5) * 0.025;
      final drift = phase * speed;
      final yy = ((baseY - drift) % 1 + 1) % 1;
      final xx = baseX + math.sin((phase + baseY) * 2 * math.pi) * 0.012;
      final radius = 1.0 + (i % 3) * 0.85;
      final twinkle = 0.5 + 0.5 * math.sin((phase * 2 + i * 0.13) * 2 * math.pi);
      final alpha = (0.12 + 0.30 * twinkle) * (animate ? 1.0 : 0.55);
      paint.color = glow.withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(xx * w, yy * h), radius, paint);
    }
  }

  void _paintRing(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h * 0.60);
    final radius = h * 0.305;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = Colors.white.withValues(alpha: 0.07),
    );

    final demonstrating = cue.beat == MasterBeat.demonstrate;
    final ringColor = demonstrating ? Colors.white.withValues(alpha: 0.62) : glow;
    const start = -math.pi / 2;
    final sweep = 2 * math.pi * cue.cycleProgress.clamp(0.0, 1.0);
    if (sweep > 0.001) {
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..color = ringColor.withValues(alpha: 0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..strokeCap = StrokeCap.round
          ..color = ringColor,
      );
      final head = Offset(
        center.dx + radius * math.cos(start + sweep),
        center.dy + radius * math.sin(start + sweep),
      );
      canvas.drawCircle(
        head,
        7,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.95)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
    }
  }

  void _paintFigure(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final inhale = cue.inhale.clamp(0.0, 1.0);

    final headY = h * 0.43;
    final hr = h * 0.115;
    final shoulderY = h * 0.655 - h * 0.022 * inhale;
    final bodyHalf = w * 0.150;
    final neckHalf = hr * 0.34;

    // Floor pool under the figure.
    final poolRect = Rect.fromCenter(
      center: Offset(cx, h * 0.985),
      width: w * 0.62,
      height: h * 0.16,
    );
    canvas.drawOval(
      poolRect,
      Paint()
        ..shader = RadialGradient(
          colors: [glow.withValues(alpha: 0.20), glow.withValues(alpha: 0.0)],
        ).createShader(poolRect),
    );

    // Robe / shoulders.
    final body = Path()
      ..moveTo(cx - bodyHalf, h + 1)
      ..cubicTo(cx - bodyHalf * 0.98, shoulderY + h * 0.05, cx - bodyHalf * 0.70,
          shoulderY + 2, cx - neckHalf * 1.7, shoulderY - 4)
      ..lineTo(cx + neckHalf * 1.7, shoulderY - 4)
      ..cubicTo(cx + bodyHalf * 0.70, shoulderY + 2, cx + bodyHalf * 0.98,
          shoulderY + h * 0.05, cx + bodyHalf, h + 1)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            glow.withValues(alpha: 0.34),
            glow.withValues(alpha: 0.12),
            glow.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTRB(cx - bodyHalf, shoulderY - 4, cx + bodyHalf, h)),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Color.lerp(glow, Colors.white, 0.25)!.withValues(alpha: 0.42),
    );

    // Collar fold.
    final collar = Path()
      ..moveTo(cx - neckHalf * 1.7, shoulderY - 2)
      ..quadraticBezierTo(cx, shoulderY + h * 0.06, cx + neckHalf * 1.7, shoulderY - 2);
    canvas.drawPath(
      collar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Color.lerp(glow, Colors.white, 0.3)!.withValues(alpha: 0.45),
    );

    // Neck.
    final neck = Path()
      ..moveTo(cx - neckHalf, headY + hr * 0.60)
      ..lineTo(cx + neckHalf, headY + hr * 0.60)
      ..lineTo(cx + neckHalf * 1.25, shoulderY - 2)
      ..lineTo(cx - neckHalf * 1.25, shoulderY - 2)
      ..close();
    canvas.drawPath(neck, Paint()..color = glow.withValues(alpha: 0.16));

    // Hands and the breath orb (or a guiding arm for the look-far step).
    if (type == GuideStepType.lookFar) {
      _paintGuidingArm(canvas, size, shoulderY: shoulderY, bodyHalf: bodyHalf);
    } else {
      _paintBreathOrb(canvas, size, hr: hr, inhale: inhale, shoulderY: shoulderY, bodyHalf: bodyHalf);
    }

    // Head, lit from the upper left.
    final headRect = Rect.fromCircle(center: Offset(cx, headY), radius: hr);
    canvas.drawCircle(
      Offset(cx, headY),
      hr,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.45, -0.55),
          radius: 1.2,
          colors: [
            Color.lerp(glow, Colors.white, 0.45)!.withValues(alpha: 0.82),
            glow.withValues(alpha: 0.40),
            glow.withValues(alpha: 0.18),
          ],
        ).createShader(headRect),
    );
    canvas.drawCircle(
      Offset(cx, headY),
      hr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.34),
    );
    // Top knot: a quiet sign this is a teacher figure.
    canvas.drawCircle(
      Offset(cx, headY - hr * 1.04),
      hr * 0.30,
      Paint()..color = Color.lerp(glow, Colors.white, 0.35)!.withValues(alpha: 0.65),
    );

    _paintFace(canvas, size, headY: headY, hr: hr, cx: cx, inhale: inhale);
  }

  void _paintFace(
    Canvas canvas,
    Size size, {
    required double headY,
    required double hr,
    required double cx,
    required double inhale,
  }) {
    final eyeY = headY - hr * 0.02;
    final eyeDx = hr * 0.36;
    final open = cue.eyelidOpenness.clamp(0.0, 1.0);

    for (final sign in const [-1.0, 1.0]) {
      final ex = cx + sign * eyeDx;

      // Brow.
      final lift = (type == GuideStepType.posture ? hr * 0.03 * inhale : 0.0);
      final brow = Path()
        ..moveTo(ex - hr * 0.18, eyeY - hr * 0.25 - lift)
        ..quadraticBezierTo(ex, eyeY - hr * 0.32 - lift, ex + hr * 0.18, eyeY - hr * 0.25 - lift);
      canvas.drawPath(
        brow,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = _ink.withValues(alpha: 0.50),
      );

      // Open eye: an iris that shifts toward the far point during look-far.
      if (open > 0.05) {
        final ew = hr * 0.30;
        final eh = hr * 0.20 * open;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(ex, eyeY), width: ew, height: eh),
          Paint()..color = _ink.withValues(alpha: 0.86 * open),
        );
        final look = type == GuideStepType.lookFar ? ew * 0.20 : 0.0;
        canvas.drawCircle(
          Offset(ex + look, eyeY),
          math.max(1.0, eh * 0.28),
          Paint()..color = Colors.white.withValues(alpha: 0.85 * open),
        );
      }

      // Closed lid: a soft curved line fading in as the eye closes.
      if (open < 0.95) {
        final lid = Path()
          ..moveTo(ex - hr * 0.17, eyeY)
          ..quadraticBezierTo(ex, eyeY + hr * 0.11, ex + hr * 0.17, eyeY);
        canvas.drawPath(
          lid,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = Color.lerp(_ink, glow, 0.55)!.withValues(alpha: 0.80 * (1 - open)),
        );
      }
    }

    // A small, unhurried smile.
    final my = headY + hr * 0.42;
    final mouth = Path()
      ..moveTo(cx - hr * 0.20, my)
      ..quadraticBezierTo(cx, my + hr * 0.16, cx + hr * 0.20, my);
    canvas.drawPath(
      mouth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = _ink.withValues(alpha: 0.62),
    );
  }

  void _paintGuidingArm(
    Canvas canvas,
    Size size, {
    required double shoulderY,
    required double bodyHalf,
  }) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final shoulder = Offset(cx + bodyHalf * 0.55, shoulderY + h * 0.05);
    final hand = Offset(cx + w * 0.135, h * 0.405);
    final arm = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(shoulder.dx + w * 0.025, h * 0.46, hand.dx, hand.dy);
    canvas.drawPath(
      arm,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..color = glow.withValues(alpha: 0.26),
    );
    canvas.drawPath(
      arm,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(glow, Colors.white, 0.35)!.withValues(alpha: 0.80),
    );
    canvas.drawCircle(
      hand,
      math.max(5.0, h * 0.018),
      Paint()..color = Color.lerp(glow, Colors.white, 0.3)!.withValues(alpha: 0.9),
    );

    // A dotted sight line from the master's eyes to the far point.
    final from = Offset(cx + h * 0.115 * 0.36, h * 0.43);
    final to = Offset(w * 0.80, h * 0.30);
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(glow, Colors.white, 0.3)!.withValues(alpha: 0.30);
    const segments = 9;
    for (var i = 0; i < segments; i++) {
      final t0 = i / segments;
      final t1 = t0 + 0.55 / segments;
      canvas.drawLine(
        Offset.lerp(from, to, t0)!,
        Offset.lerp(from, to, t1)!,
        dash,
      );
    }
  }

  void _paintBeacon(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final beacon = Offset(w * 0.80, h * 0.30);
    final pulse = 1 + 0.30 * cue.inhale.clamp(0.0, 1.0);
    canvas.drawCircle(
      beacon,
      h * 0.085 * pulse,
      Paint()
        ..color = glow.withValues(alpha: 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawCircle(
      beacon,
      h * 0.022 * pulse,
      Paint()..color = glow.withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      beacon,
      h * 0.010,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );
  }

  void _paintBreathOrb(
    Canvas canvas,
    Size size, {
    required double hr,
    required double inhale,
    required double shoulderY,
    required double bodyHalf,
  }) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final orbCenter = Offset(cx, h * 0.80 - h * 0.012 * inhale);
    final handY = orbCenter.dy + h * 0.038;
    final handDx = w * 0.082;

    for (final sign in const [-1.0, 1.0]) {
      final hand = Offset(cx + sign * handDx, handY);
      final forearm = Path()
        ..moveTo(cx + sign * bodyHalf * 0.86, shoulderY + h * 0.10)
        ..quadraticBezierTo(cx + sign * handDx * 1.25, handY + h * 0.02, hand.dx,
            hand.dy - 4);
      canvas.drawPath(
        forearm,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..color = glow.withValues(alpha: 0.20),
      );
      canvas.drawPath(
        forearm,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(glow, Colors.white, 0.35)!.withValues(alpha: 0.70),
      );
      canvas.drawCircle(
        hand,
        hr * 0.22,
        Paint()..color = Color.lerp(glow, Colors.white, 0.2)!.withValues(alpha: 0.62),
      );
    }

    // The orb the master breathes with: it grows on the inhale, settles on
    // the exhale, so the pace can be copied with the eyes alone.
    final orbRadius = hr * (0.36 + 0.34 * inhale.clamp(0.0, 1.0));
    final orbRect = Rect.fromCircle(center: orbCenter, radius: orbRadius);
    canvas.drawCircle(
      orbCenter,
      orbRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.80),
            glow.withValues(alpha: 0.48),
            glow.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(orbRect),
    );
    canvas.drawCircle(
      orbCenter,
      orbRadius * 0.28,
      Paint()..color = Colors.white.withValues(alpha: 0.88),
    );
  }

  @override
  bool shouldRepaint(covariant _MasterStagePainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.phase != phase ||
      oldDelegate.animate != animate ||
      oldDelegate.glow != glow ||
      oldDelegate.cue.beat != cue.beat ||
      oldDelegate.cue.cycleProgress != cue.cycleProgress ||
      oldDelegate.cue.eyelidOpenness != cue.eyelidOpenness ||
      oldDelegate.cue.inhale != cue.inhale ||
      oldDelegate.cue.repetition != cue.repetition ||
      oldDelegate.cue.repetitions != cue.repetitions;
}
