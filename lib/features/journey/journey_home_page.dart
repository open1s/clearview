import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/content/routine_catalog.dart';
import '../../core/guidance/guidance_engine.dart';
import '../../core/models/clear_view_settings.dart';
import '../../core/models/usage_event.dart';
import '../../core/scenario/scenario_engine.dart';
import '../../core/services/usage_event_store.dart';
import '../../core/services/usage_time_tracker.dart';
import '../../ui/theme.dart';
import '../../ui/visuals.dart';
import '../guide/routine_player_page.dart';
import 'scenario_stage.dart';

/// Where the shell should navigate when a journey link is tapped.
enum JourneyLink { library, progress, settings, scenarios }

/// FR-01 Guided Journey home: answers "what should I do now?" as one living
/// scene — a stage lit by the real time of day, a guide who narrates the
/// moment, and the single action that fits it. A session in progress or one
/// interrupted mid-way takes over the same stage.
class JourneyHomePage extends StatefulWidget {
  const JourneyHomePage({
    super.key,
    required this.settings,
    this.eventStore,
    this.engine,
    this.clock,
    this.revision = 0,
    this.usageTracker,
    this.liveSession,
    this.interruptedRoutine,
    required this.onStartRoutine,
    required this.onOpenRoutine,
    required this.onOpenLink,
    this.onStartMicroBreak,
  });

  final ClearViewSettings settings;
  final UsageEventStore? eventStore;

  /// Overrides the shell-level engine (and its clock) for deterministic
  /// tests; the home creates its own engine otherwise.
  final GuidanceEngine? engine;

  /// Injected clock so the refresh path never reads wall-clock directly.
  final DateTime Function()? clock;

  /// Bumped by the shell after an event is recorded or the store is cleared;
  /// a change forces a re-read even while the page is off screen.
  final int revision;

  /// Active computer-use time from OS idle readings; when null or without an
  /// OS signal, the stage shows no usage figures.
  final UsageTimeTracker? usageTracker;

  /// Non-null while a routine session is running or paused; the stage then
  /// follows the session instead of the recommendation.
  final RoutineSessionSnapshot? liveSession;

  /// Non-null after a routine was ended without completing; shows the
  /// neutral interrupted state.
  final GuideRoutine? interruptedRoutine;

  final ValueChanged<GuideRoutine> onStartRoutine;
  final ValueChanged<GuideRoutine> onOpenRoutine;
  final ValueChanged<JourneyLink> onOpenLink;

  /// Opens the floating 20-second micro-break over the current page; hidden
  /// when the host does not provide it (tests, demo mode).
  final VoidCallback? onStartMicroBreak;

  @override
  State<JourneyHomePage> createState() => _JourneyHomePageState();
}

/// One resolved moment on the stage.
class _Scene {
  const _Scene({
    required this.period,
    required this.title,
    required this.narrative,
    required this.masterLines,
    required this.actions,
    this.statusLine,
    this.statusColor,
    this.ringValue,
    this.ringLabel,
    this.titleSize = 46,
  });

  final ScenarioPeriod period;
  final String title;
  final String narrative;
  final List<String> masterLines;
  final Widget actions;
  final String? statusLine;
  final Color? statusColor;
  final double? ringValue;
  final String? ringLabel;
  final double titleSize;
}

class _JourneyHomePageState extends State<JourneyHomePage>
    with SingleTickerProviderStateMixin {
  late GuidanceEngine _engine;
  late final AnimationController _ambient;
  List<UsageEvent> _recentEvents = const [];
  bool _eventsLoaded = false;
  bool _deferOpen = false;

  Timer? _refreshTimer;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _engine = widget.engine ?? GuidanceEngine(clock: _now);
    // One slow cycle drives the scene breathing, the guide ring and the pace
    // of the guide's lines (18s / line count = time per line).
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    widget.usageTracker?.addListener(_onUsageChanged);
    _refreshEvents();
    // The "距上次休息已约 N 分钟" reason ages with wall-clock time; refresh
    // it periodically so it never silently goes stale.
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      _refreshEvents();
      setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Motion is the point of the stage, so it stops when the platform asks
    // for reduced motion instead of merely slowing down.
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_ambient.isAnimating) _ambient.stop();
    } else if (!_ambient.isAnimating) {
      _ambient.repeat();
    }
  }

  @override
  void didUpdateWidget(JourneyHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.engine != null && widget.engine != oldWidget.engine) {
      _engine = widget.engine!;
    }
    if (widget.usageTracker != oldWidget.usageTracker) {
      oldWidget.usageTracker?.removeListener(_onUsageChanged);
      widget.usageTracker?.addListener(_onUsageChanged);
    }
    // A session just finished recorded an event; re-read it so the next
    // recommendation reflects the fresh last-break time.
    if (oldWidget.liveSession != null && widget.liveSession == null) {
      _refreshEvents();
    }
    // The shell bumps the revision once a write has landed (including the
    // micro-break card and the master class), so refresh on that signal too.
    if (oldWidget.revision != widget.revision) {
      _refreshEvents();
    }
  }

  @override
  void dispose() {
    widget.usageTracker?.removeListener(_onUsageChanged);
    _refreshTimer?.cancel();
    _ambient.dispose();
    super.dispose();
  }

  /// Measured use changed enough to affect the decision (minute granularity).
  void _onUsageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshEvents() async {
    final store = widget.eventStore;
    if (store == null) {
      if (mounted) setState(() => _eventsLoaded = true);
      return;
    }
    try {
      final events =
          await store.listSince(_now().subtract(const Duration(hours: 24)));
      if (mounted) {
        setState(() {
          _recentEvents = events;
          _eventsLoaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _eventsLoaded = true);
      }
    }
  }

  /// Null before events load; otherwise the engine's single decision,
  /// including an explicit none (quiet hours, deferral, dismissal).
  GuidanceDecision? _decision() {
    if (!_eventsLoaded) return null;
    // FR-08: preferences drive the policy — proactive prompting gate and
    // quiet hours come from settings on every evaluation.
    _engine.applySettings(widget.settings);
    final tracker = widget.usageTracker;
    return _engine.evaluate(
      settings: widget.settings,
      recentEvents: _recentEvents,
      // Only OS-measured continuous use counts as a due signal; without an
      // idle signal the engine falls back to honest schedule-based reasoning.
      activeUse: tracker != null && tracker.hasSignal ? tracker.continuousUse : null,
    );
  }

  void _defer(int minutes) {
    setState(() {
      _engine.noteDeferred(minutes);
      _deferOpen = false;
    });
  }

  void _dismissForToday() {
    setState(() => _engine.noteDismissed(
          lastBreak: GuidanceEngine.lastBreakOf(_recentEvents),
        ));
    // The taxonomy has no separate dismissed type; a dismissal is recorded as
    // deferred and must never count as a completed routine (FR-06).
    _recordSignal(UsageEventType.deferred);
  }

  DateTime? _recordedOfferKey;
  bool _hasRecordedOffer = false;

  /// FR-06: an `offered` event is recorded once per situation, not on every
  /// rebuild; the engine's offer state is keyed to the same situation.
  void _noteOffered(GuidanceDecision decision) {
    if (_hasRecordedOffer && _recordedOfferKey == decision.situationKey) return;
    _hasRecordedOffer = true;
    _recordedOfferKey = decision.situationKey;
    _engine.noteOffered(decision.situationKey);
    _recordSignal(UsageEventType.offered);
  }

  void _startRoutine(GuideRoutine routine) {
    _engine.noteAccepted();
    _recordSignal(UsageEventType.accepted);
    widget.onStartRoutine(routine);
  }

  /// Guidance signals carry no routine time; the store allows zero duration
  /// for them (FR-06).
  void _recordSignal(UsageEventType type) {
    final store = widget.eventStore;
    if (store == null) return;
    unawaited(store.record(type, Duration.zero).catchError((Object _) {}));
  }

  /// Scene for the moment the user is actually in.
  _Scene _sceneFor({
    required DateTime now,
    required ScenarioPeriod period,
    required CvPalette palette,
    required RoutineSessionSnapshot? session,
    required GuidanceRecommendation? recommendation,
    required int? continuousSeconds,
  }) {
    if (session != null) {
      final paused = session.phase == RoutineSessionPhase.paused;
      final step = '第 ${session.stepIndex + 1} 步 · 共 ${session.totalSteps} 步';
      return _Scene(
        period: period,
        title: session.routine.name,
        statusLine: paused ? '已暂停 · $step' : step,
        statusColor: paused ? const Color(0xFFFFC46B) : palette.accent,
        narrative: paused
            ? '不着急。准备好了，就从这一句接着练。'
            : '大师正带着你走这一课。回到引导，从上次停下的地方继续。',
        masterLines: const ['我们继续。', '跟着我的节奏，慢慢来。', '保持放松，我陪着你。'],
        ringValue: (session.stepIndex + session.stepProgress) /
            session.totalSteps,
        actions: CvPrimaryButton(
          label: '回到引导',
          icon: Icons.play_arrow_rounded,
          onPressed: () => widget.onOpenRoutine(session.routine),
          minWidth: 152,
          height: 52,
        ),
      );
    }

    final interrupted = widget.interruptedRoutine;
    if (interrupted != null) {
      return _Scene(
        period: period,
        title: interrupted.name,
        statusLine: '上次引导被中断了',
        statusColor: const Color(0xFFFFC46B),
        narrative: '${interrupted.name}没有完成，可以继续或重新开始。',
        masterLines: const ['刚才停在了那里。', '没关系，随时可以重新开始。', '我会再带你走一遍。'],
        actions: Wrap(
          spacing: 14,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CvPrimaryButton(
              label: '重新开始',
              icon: Icons.replay_rounded,
              onPressed: () => widget.onStartRoutine(interrupted),
              minWidth: 152,
              height: 52,
            ),
            StageAction(
              label: '回到引导',
              onPressed: () => widget.onOpenRoutine(interrupted),
            ),
          ],
        ),
      );
    }

    const scenarios = ScenarioEngine();
    if (recommendation != null) {
      final scenario = scenarios.due(
        now: now,
        continuousUse: continuousSeconds == null
            ? null
            : Duration(seconds: continuousSeconds),
      );
      final routine = recommendation.routine;
      final minutes = (routine.totalDuration.inSeconds / 60).ceil();
      final intervalSeconds = widget.settings.breakIntervalMinutes * 60;
      return _Scene(
        period: period,
        title: routine.name,
        statusLine: recommendation.reason,
        statusColor: palette.accent,
        narrative: scenario.narrative,
        masterLines: scenario.masterLines,
        ringValue: continuousSeconds == null
            ? null
            : (continuousSeconds / intervalSeconds).clamp(0.0, 1.0),
        ringLabel: continuousSeconds == null
            ? null
            : '连续用眼 ${_minutesText(Duration(seconds: continuousSeconds))}'
                ' / ${widget.settings.breakIntervalMinutes} 分钟',
        actions: Wrap(
          spacing: 14,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CvPrimaryButton(
              label: '开始',
              icon: Icons.play_arrow_rounded,
              onPressed: () => _startRoutine(routine),
              minWidth: 152,
              height: 52,
            ),
            if (_deferOpen)
              for (final minutes in const [5, 15, 30])
                StageAction(
                  label: '$minutes 分钟后',
                  onPressed: () => _defer(minutes),
                )
            else ...[
              StageAction(label: '稍后提醒', onPressed: () {
                setState(() => _deferOpen = true);
              }),
              StageAction(label: '今天不用', onPressed: _dismissForToday),
            ],
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                '${routine.steps.length} 步 · 约 $minutes 分钟',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final scenario = scenarios.resting(now: now);
    return _Scene(
      period: period,
      title: scenario.headline,
      titleSize: 34,
      narrative: scenario.narrative,
      masterLines: scenario.masterLines,
      actions: StageAction(
        label: '浏览训练库',
        icon: Icons.menu_book_outlined,
        emphasized: true,
        color: palette.accent,
        onPressed: () => widget.onOpenLink(JourneyLink.library),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final session = widget.liveSession;
    final now = _now();
    final period = ScenarioEngine.periodOf(now);
    final eyebrow = ScenarioEngine.eyebrow(now);

    GuidanceDecision? decision;
    GuidanceRecommendation? recommendation;
    if (session == null && widget.interruptedRoutine == null) {
      decision = _decision();
      recommendation = decision?.recommendation;
      if (decision != null && recommendation != null) {
        // Engine mutation and the async record must not run inside build;
        // schedule them for after the frame (UE review, wave 3).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _noteOffered(decision!);
        });
      }
    }

    final tracker = widget.usageTracker;
    final continuous = tracker != null && tracker.hasSignal
        ? tracker.continuousUse.inSeconds
        : null;

    final scene = _sceneFor(
      now: now,
      period: period,
      palette: palette,
      session: session,
      recommendation: recommendation,
      continuousSeconds: continuous,
    );

    final viewport = MediaQuery.sizeOf(context);
    final compact = viewport.width < 1050;
    final stageHeight =
        (viewport.height - (compact ? 128 : 44)).clamp(520.0, 940.0);

    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final lines = scene.masterLines;

    return AnimatedBuilder(
      animation: _ambient,
      builder: (context, _) {
        final phase = reducedMotion ? 0.12 : _ambient.value;
        return SizedBox(
          height: stageHeight,
          child: ScenarioStage(
            period: scene.period,
            phase: phase,
            eyebrow: eyebrow,
            title: scene.title,
            titleSize: scene.titleSize,
            statusLine: scene.statusLine,
            statusColor: scene.statusColor,
            narrative: scene.narrative,
            masterLines: lines,
            captionIndex: (phase * lines.length).floor() % lines.length,
            ringValue: scene.ringValue,
            ringLabel: scene.ringLabel,
            actions: scene.actions,
            topRight: tracker == null
                ? null
                : ListenableBuilder(
                    listenable: tracker,
                    builder: (context, _) {
                      // No OS reading: stay silent instead of inventing usage.
                      if (!tracker.hasSignal) return const SizedBox.shrink();
                      return _UsageWhisper(
                        text: _usageLine(tracker, widget.settings.breakIntervalMinutes),
                      );
                    },
                  ),
            bottomLeft: widget.onStartMicroBreak == null
                ? null
                : StageAction(
                    label: '20 秒微休息',
                    icon: Icons.air_rounded,
                    onPressed: widget.onStartMicroBreak,
                  ),
            bottomRight: StageAction(
              label: '换个情景',
              icon: Icons.waves_rounded,
              onPressed: () => widget.onOpenLink(JourneyLink.scenarios),
            ),
          ),
        );
      },
    );
  }
}

/// Live usage line in the stage corner; quiet enough not to read as chrome.
class _UsageWhisper extends StatelessWidget {
  const _UsageWhisper({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.computer_rounded,
          size: 13,
          color: Colors.white.withValues(alpha: 0.42),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.58),
            ),
          ),
        ),
      ],
    );
  }
}

String _durationText(Duration value) {
  final minutes = value.inMinutes;
  if (minutes < 1) return '不足 1 分钟';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest 分钟';
  return rest == 0 ? '$hours 小时' : '$hours 小时 $rest 分';
}

String _minutesText(Duration value) {
  final minutes = value.inMinutes;
  return minutes < 1 ? '不到 1 分钟' : '$minutes 分钟';
}

String _usageLine(UsageTimeTracker tracker, int breakIntervalMinutes) {
  final continuous = tracker.continuousUse;
  final interval = Duration(minutes: breakIntervalMinutes);
  final String next;
  if (continuous >= interval) {
    next = '可以休息一下了';
  } else if (continuous < const Duration(minutes: 1)) {
    next = '休息后重新计时';
  } else {
    final remaining = interval - continuous;
    next = remaining < const Duration(minutes: 1)
        ? '马上该休息了'
        : '约 ${remaining.inMinutes} 分钟后提醒休息';
  }
  return '今日已使用电脑 ${_durationText(tracker.activeToday)} · '
      '连续使用 ${_durationText(continuous)} · $next';
}
