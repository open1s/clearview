import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/guidance/guidance_engine.dart';
import '../../core/models/clear_view_settings.dart';
import '../../core/models/usage_event.dart';
import '../../core/services/usage_event_store.dart';
import '../../ui/theme.dart';
import '../guide/routine_player_page.dart';
import '../../core/content/routine_catalog.dart';

/// Where the shell should navigate when a journey link is tapped.
enum JourneyLink { library, progress, settings }

/// FR-01 Guided Journey home: answers "what should I do now?" with one
/// recommendation card, an active/paused routine strip while a session is
/// underway, and a calm no-recommendation state. Statistics, settings and
/// routine access stay secondary (ux-guide §4.1).
class JourneyHomePage extends StatefulWidget {
  const JourneyHomePage({
    super.key,
    required this.settings,
    this.eventStore,
    this.engine,
    this.clock,
    this.liveSession,
    this.interruptedRoutine,
    required this.onStartRoutine,
    required this.onOpenRoutine,
    required this.onOpenLink,
  });

  final ClearViewSettings settings;
  final UsageEventStore? eventStore;

  /// Overrides the shell-level engine (and its clock) for deterministic
  /// tests; the home creates its own engine otherwise.
  final GuidanceEngine? engine;

  /// Injected clock so the refresh path never reads wall-clock directly.
  final DateTime Function()? clock;

  /// Non-null while a routine session is running or paused; replaces the
  /// recommendation card with the routine strip.
  final RoutineSessionSnapshot? liveSession;

  /// Non-null after a routine was ended without completing; shows the
  /// neutral interrupted state.
  final GuideRoutine? interruptedRoutine;

  final ValueChanged<GuideRoutine> onStartRoutine;
  final ValueChanged<GuideRoutine> onOpenRoutine;
  final ValueChanged<JourneyLink> onOpenLink;

  @override
  State<JourneyHomePage> createState() => _JourneyHomePageState();
}

class _JourneyHomePageState extends State<JourneyHomePage> {
  late GuidanceEngine _engine;
  List<UsageEvent> _recentEvents = const [];
  bool _eventsLoaded = false;
  bool _deferOpen = false;

  Timer? _refreshTimer;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _engine = widget.engine ?? GuidanceEngine(clock: _now);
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
  void didUpdateWidget(JourneyHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.engine != null && widget.engine != oldWidget.engine) {
      _engine = widget.engine!;
    }
    // A session just finished recorded an event; re-read it so the next
    // recommendation reflects the fresh last-break time.
    if (oldWidget.liveSession != null && widget.liveSession == null) {
      _refreshEvents();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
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
    return _engine.evaluate(
      settings: widget.settings,
      recentEvents: _recentEvents,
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

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final session = widget.liveSession;

    final Widget primary;
    if (session != null) {
      primary = _RoutineStrip(
        snapshot: session,
        palette: palette,
        onOpen: () => widget.onOpenRoutine(session.routine),
      );
    } else if (widget.interruptedRoutine != null) {
      primary = _InterruptedCard(
        routine: widget.interruptedRoutine!,
        palette: palette,
        onRestart: () => widget.onStartRoutine(widget.interruptedRoutine!),
        onOpen: () => widget.onOpenRoutine(widget.interruptedRoutine!),
      );
    } else {
      final decision = _decision();
      final recommendation = decision?.recommendation;
      if (decision != null && recommendation != null) {
        // Engine mutation and the async record must not run inside build;
        // schedule them for after the frame (UE review, wave 3).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _noteOffered(decision);
        });
      }
      primary = recommendation == null
          ? _CalmPanel(palette: palette, onOpenLibrary: () => widget.onOpenLink(JourneyLink.library))
          : _RecommendationCard(
              recommendation: recommendation,
              palette: palette,
              deferOpen: _deferOpen,
              onStart: () => _startRoutine(recommendation.routine),
              onDeferRequested: () => setState(() => _deferOpen = true),
              onDefer: _defer,
              onDismiss: _dismissForToday,
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        primary,
        const SizedBox(height: 24),
        _SecondaryRow(palette: palette, onOpenLink: widget.onOpenLink),
      ],
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.recommendation,
    required this.palette,
    required this.deferOpen,
    required this.onStart,
    required this.onDeferRequested,
    required this.onDefer,
    required this.onDismiss,
  });

  final GuidanceRecommendation recommendation;
  final CvPalette palette;
  final bool deferOpen;
  final VoidCallback onStart;
  final VoidCallback onDeferRequested;
  final ValueChanged<int> onDefer;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final routine = recommendation.routine;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
        border: Border.all(color: palette.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // The 3 px accent edge signals "action available"; it is absent
            // in the calm state (ux-guide §5.1).
            Container(width: 3, color: palette.accent),
            Expanded(
              child: Container(
                color: palette.surface,
                padding: const EdgeInsets.all(CvTokens.paddingPanel),
                constraints: const BoxConstraints(minHeight: 180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(recommendation.reason,
                        style: TextStyle(
                            fontSize: 13,
                            height: 18 / 13,
                            fontWeight: FontWeight.w600,
                            color: palette.accent)),
                    const SizedBox(height: 8),
                    Text(routine.name,
                        style: TextStyle(
                            fontSize: 28,
                            height: 36 / 28,
                            fontWeight: FontWeight.w600,
                            color: palette.ink)),
                    const SizedBox(height: 8),
                    Text(routine.purpose,
                        style: TextStyle(
                            fontSize: 15, height: 22 / 15, color: palette.muted)),
                    const SizedBox(height: 24),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accent,
                        foregroundColor: palette.onAccent,
                        minimumSize: const Size(120, CvTokens.heroButtonHeight),
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(CvTokens.radiusControl)),
                      ),
                      onPressed: onStart,
                      child: const Text('开始'),
                    ),
                    const SizedBox(height: 12),
                    if (deferOpen)
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final minutes in const [5, 15, 30])
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.ink,
                                side: BorderSide(color: palette.border),
                                minimumSize: const Size(
                                    0, CvTokens.controlMinHeight),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                        CvTokens.radiusControl)),
                              ),
                              onPressed: () => onDefer(minutes),
                              child: Text('$minutes 分钟后'),
                            ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: palette.accent,
                              minimumSize:
                                  const Size(0, CvTokens.controlMinHeight),
                            ),
                            onPressed: onDeferRequested,
                            child: const Text('稍后提醒'),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: palette.accent,
                              minimumSize:
                                  const Size(0, CvTokens.controlMinHeight),
                            ),
                            onPressed: onDismiss,
                            child: const Text('今天不用'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoutineStrip extends StatelessWidget {
  const _RoutineStrip({
    required this.snapshot,
    required this.palette,
    required this.onOpen,
  });

  final RoutineSessionSnapshot snapshot;
  final CvPalette palette;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isPaused = snapshot.phase == RoutineSessionPhase.paused;
    return Semantics(
      button: true,
      label: '${snapshot.routine.name}，'
          '第 ${snapshot.stepIndex + 1} 步，共 ${snapshot.totalSteps} 步，'
          '${isPaused ? '已暂停' : '进行中'}，回到引导',
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
          side: BorderSide(color: palette.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(CvTokens.paddingPanel),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(snapshot.routine.name,
                          style: TextStyle(
                              fontSize: 18,
                              height: 26 / 18,
                              fontWeight: FontWeight.w600,
                              color: palette.ink)),
                      const SizedBox(height: 4),
                      Text(
                        isPaused
                            ? '已暂停 · 第 ${snapshot.stepIndex + 1} 步 · 共 ${snapshot.totalSteps} 步'
                            : '第 ${snapshot.stepIndex + 1} 步 · 共 ${snapshot.totalSteps} 步',
                        style: TextStyle(
                            fontSize: 13, height: 18 / 13, color: palette.muted),
                      ),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: (snapshot.stepIndex + snapshot.stepProgress) /
                            snapshot.totalSteps,
                        minHeight: 4,
                        borderRadius:
                            BorderRadius.circular(CvTokens.radiusBar),
                        backgroundColor: palette.surfaceAlt,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(palette.accent),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.ink,
                    side: BorderSide(color: palette.border),
                    minimumSize: const Size(96, CvTokens.controlMinHeight),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(CvTokens.radiusControl)),
                  ),
                  onPressed: onOpen,
                  child: const Text('回到引导'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InterruptedCard extends StatelessWidget {
  const _InterruptedCard({
    required this.routine,
    required this.palette,
    required this.onRestart,
    required this.onOpen,
  });

  final GuideRoutine routine;
  final CvPalette palette;
  final VoidCallback onRestart;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(CvTokens.paddingPanel),
      constraints: const BoxConstraints(minHeight: 180),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('上次引导被中断了',
              style: TextStyle(
                  fontSize: 22,
                  height: 30 / 22,
                  fontWeight: FontWeight.w600,
                  color: palette.ink)),
          const SizedBox(height: 8),
          Text('${routine.name}没有完成，可以继续或重新开始。',
              style: TextStyle(
                  fontSize: 15, height: 22 / 15, color: palette.muted)),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.onAccent,
                  minimumSize: const Size(120, CvTokens.heroButtonHeight),
                  shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(CvTokens.radiusControl)),
                ),
                onPressed: onRestart,
                child: const Text('重新开始'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: palette.accent,
                  minimumSize: const Size(0, CvTokens.heroButtonHeight),
                ),
                onPressed: onOpen,
                child: const Text('回到引导'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalmPanel extends StatelessWidget {
  const _CalmPanel({required this.palette, required this.onOpenLibrary});

  final CvPalette palette;
  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(CvTokens.paddingPanel),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.spa_outlined, size: 32, color: palette.faint),
          const SizedBox(height: 12),
          Text('现在没有需要提醒的事。',
              style: TextStyle(
                  fontSize: 16,
                  height: 24 / 16,
                  fontWeight: FontWeight.w600,
                  color: palette.ink)),
          const SizedBox(height: 4),
          Text('你可以随时从引导库开始一次休息。',
              style: TextStyle(
                  fontSize: 15, height: 22 / 15, color: palette.muted)),
          const SizedBox(height: 16),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: palette.accent,
              minimumSize: const Size(0, CvTokens.controlMinHeight),
            ),
            onPressed: onOpenLibrary,
            child: const Text('浏览引导库'),
          ),
        ],
      ),
    );
  }
}

class _SecondaryRow extends StatelessWidget {
  const _SecondaryRow({required this.palette, required this.onOpenLink});

  final CvPalette palette;
  final ValueChanged<JourneyLink> onOpenLink;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 16,
      children: [
        for (final (link, label) in const [
          (JourneyLink.library, '引导库'),
          (JourneyLink.progress, '统计'),
          (JourneyLink.settings, '设置'),
        ])
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: palette.muted,
              minimumSize: const Size(0, CvTokens.controlMinHeight),
              textStyle:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
            ),
            onPressed: () => onOpenLink(link),
            child: Text(label),
          ),
      ],
    );
  }
}
