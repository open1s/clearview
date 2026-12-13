import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'core/models/clear_view_settings.dart';
import 'core/models/usage_event.dart';
import 'core/guidance/guidance_engine.dart';
import 'core/platform/desktop_platform.dart';
import 'core/platform/desktop_runtime.dart';
import 'core/platform/display_topology.dart';
import 'core/platform/overlay_window_factory.dart';
import 'core/services/break_overlay_controller.dart';
import 'core/services/onboarding_repository.dart';
import 'core/services/multi_display_overlay_controller.dart';
import 'core/services/notification_service.dart';
import 'core/services/reminder_delivery.dart';
import 'core/services/reminder_scheduler.dart';
import 'core/services/system_state_monitor.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';
import 'core/services/usage_export_service.dart';
import 'core/services/usage_stats_store.dart';
import 'core/services/usage_time_tracker.dart';
import 'features/guide/routine_player_page.dart';
import 'features/library/training_library_page.dart';
import 'features/nudge/micro_break_card.dart';
import 'features/onboarding/first_launch_page.dart';
import 'features/records/training_records_page.dart';
import 'core/content/routine_catalog.dart';
import 'features/journey/journey_home_page.dart';
import 'features/master/master_class_page.dart';
import 'features/scenario/scenario_mode_page.dart';
import 'ui/theme.dart';
import 'ui/visuals.dart';

enum AppPage {
  journey,
  library,
  breakPlayer,
  trainingPlayer,
  scenarios,
  master,
  progress,
  settings,
}

class ClearViewShell extends StatefulWidget {
  const ClearViewShell({
    super.key,
    this.settingsRepository,
    this.usageEventStore,
    this.onboardingRepository,
    this.platform = const UnsupportedDesktopPlatform(),
    this.clock,
  });

  final SettingsRepository? settingsRepository;
  final UsageEventStore? usageEventStore;
  final OnboardingRepository? onboardingRepository;
  final DesktopPlatform platform;

  /// Injected clock for deterministic time-dependent surfaces in tests.
  final DateTime Function()? clock;
  @override
  State<ClearViewShell> createState() => _ClearViewShellState();
}

class _ClearViewShellState extends State<ClearViewShell> {
  AppPage page = AppPage.journey;
  ClearViewSettings settings = const ClearViewSettings();
  bool settingsLoading = false;
  String? settingsError;

  /// null = still loading; false = show the first-launch flow; true = shell.
  /// A missing repository (tests, demo mode) counts as completed so the
  /// welcome flow never blocks a surface that cannot persist it.
  bool? _onboardingDone;
  ReminderScheduler? _reminderScheduler;
  NotificationService? _notifier;
  SystemStateMonitor? _stateMonitor;

  /// Active computer-use time measured from OS idle readings; stays empty
  /// (and the UI stays silent about usage) when the platform cannot report.
  late final UsageTimeTracker _usageTracker;
  final UsageStatsStore _usageStatsStore = SharedPreferencesUsageStatsStore();
  int _lastSavedUsageSeconds = -1;
  BreakOverlayController? _breakOverlay;
  MultiDisplayOverlayController? _multiDisplayOverlay;

  /// One engine shared by the journey home and the notification path, so
  /// offer state (situation keys, cooldowns) is consistent across surfaces
  /// and a resumed app cannot re-offer an already-offered situation (FR-04).
  GuidanceEngine? _engine;
  ReminderDelivery? _delivery;

  /// Routine sessions survive navigation: player pages stay mounted in the
  /// IndexedStack, so the journey strip can report live progress (FR-01).
  RoutineSessionSnapshot? _liveSession;
  GuideRoutine? _interruptedRoutine;

  /// True while a full routine player reports an active session; combined
  /// with [_microBreakOpen] to decide whether reminders stay quiet.
  bool _playerSessionActive = false;

  /// True while the floating micro-break card is on screen. It overlays the
  /// current page instead of navigating, so the user's place is kept.
  bool _microBreakOpen = false;

  /// True while an immersive scene countdown is running; holds reminders the
  /// same way a guided routine does.
  bool _scenarioSessionActive = false;

  /// When the last in-app blink cue fallback was shown; see [_presentBlinkCue].
  DateTime? _lastBlinkFallbackAt;
  static const _blinkFallbackInterval = Duration(minutes: 1);

  final GlobalKey<RoutinePlayerPageState> _breakPlayerKey = GlobalKey();
  final GlobalKey<RoutinePlayerPageState> _trainingPlayerKey = GlobalKey();
  final Set<AppPage> _visited = {AppPage.journey};
  int _recordsRevision = 0;

  static const _navItems = [
    (AppPage.journey, '引导', Icons.spa_outlined),
    (AppPage.master, '大师带练', Icons.self_improvement_outlined),
    (AppPage.library, '训练库', Icons.menu_book_outlined),
    (AppPage.progress, '训练记录', Icons.query_stats_outlined),
    (AppPage.settings, '设置', Icons.settings_outlined),
  ];

  static const _pageTitles = {
    AppPage.journey: '引导',
    AppPage.library: '训练库',
    AppPage.breakPlayer: '休息引导',
    AppPage.trainingPlayer: '眨眼训练',
    AppPage.scenarios: '沉浸场景',
    AppPage.master: '大师带练',
    AppPage.progress: '训练记录',
    AppPage.settings: '设置中心',
  };

  @override
  void initState() {
    super.initState();
    _engine = GuidanceEngine(clock: _now);
    _reminderScheduler = ReminderScheduler(onReminder: _handleReminder, now: _now)
      ..updateSettings(settings);
    _notifier = NotificationService(platform: widget.platform);
    _delivery = ReminderDelivery(
      notifier: _notifier!,
      engine: _engine!,
      eventStore: widget.usageEventStore,
      clock: _now,
      onInAppPrompt: _showInAppPrompt,
      onOpenJourney: _openCurrentJourney,
      onDeferScheduled: (delay) => _reminderScheduler?.defer(delay),
    );
    _usageTracker = UsageTimeTracker(
      clock: _now,
      onResumeFromGap: () => _reminderScheduler?.reanchor(),
    )..addListener(_onUsageChanged);
    _stateMonitor = SystemStateMonitor(
      platform: widget.platform,
      onFullscreenChanged: (active) => _reminderScheduler?.setFullscreenActive(active),
      onAwayChanged: (away) => _reminderScheduler?.setUserAway(away),
      onIdleSampled: (idle) => _usageTracker.recordIdle(idle),
    )..start();
    unawaited(_restoreTodayUsage());
    _breakOverlay = BreakOverlayController();
    _multiDisplayOverlay = MultiDisplayOverlayController(
      topology: NativeDisplayTopology(),
      factory: const NativeOverlayWindowFactory(),
      // The primary display shows the in-app break UI; secondary displays
      // get the passive guidance overlay (FR-10).
      shouldCover: (display) => !display.isPrimary,
    )..onSkip = () => _breakPlayerKey.currentState?.skipFromOverlay();
    // Tray entry: start a micro-break without locating the window first.
    DesktopRuntime.instance.onStartMicroBreak = _openMicroBreakFromTray;
    _loadSettings();
    _loadOnboardingState();
  }

  Future<void> _loadOnboardingState() async {
    final repository = widget.onboardingRepository;
    if (repository == null) return;
    try {
      final completed = await repository.isCompleted();
      if (mounted) setState(() => _onboardingDone = completed);
    } catch (_) {
      // A failed read must not trap the user in the welcome flow.
      if (mounted) setState(() => _onboardingDone = true);
    }
  }

  Future<void> _completeOnboarding({VoidCallback? then}) async {
    setState(() => _onboardingDone = true);
    final repository = widget.onboardingRepository;
    if (repository != null) {
      try {
        await repository.markCompleted();
      } catch (_) {
        // Keep the shell usable even if the flag could not be written; the
        // flow may reappear on the next launch, which is safe.
      }
    }
    if (then != null && mounted) then();
  }

  @override
  void dispose() {
    DesktopRuntime.instance.onStartMicroBreak = null;
    _stateMonitor?.dispose();
    _usageTracker.removeListener(_onUsageChanged);
    _usageTracker.dispose();
    _reminderScheduler?.dispose();
    unawaited(_breakOverlay?.end());
    _multiDisplayOverlay?.dispose();
    super.dispose();
  }

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  Future<void> _restoreTodayUsage() async {
    try {
      final seconds = await _usageStatsStore.loadActiveSeconds(
          UsageTimeTracker.dayKeyOf(_now()));
      if (seconds > 0) _usageTracker.restoreToday(Duration(seconds: seconds));
    } catch (_) {
      // Losing the persisted total only resets today's figure; counting goes on.
    }
  }

  /// Saves today's total when it changed. The tracker notifies at most once a
  /// minute, so this never writes on every five-second idle poll.
  void _onUsageChanged() {
    final seconds = _usageTracker.activeToday.inSeconds;
    if (seconds == _lastSavedUsageSeconds) return;
    _lastSavedUsageSeconds = seconds;
    unawaited(_usageStatsStore
        .saveActiveSeconds(_usageTracker.dayKey, seconds)
        .catchError((Object _) {}));
  }

  void _handleReminder(ReminderKind kind) {
    if (!mounted || settings.reminderStyle == ReminderStyle.silent) return;
    // FR-04: quiet hours suppress proactive prompts of both kinds.
    _engine?.applySettings(settings);
    if (_engine?.quietHours.isActive(_now()) ?? false) return;
    if (kind == ReminderKind.breakReminder) {
      // The delivery layer gates on the shared engine (explicit none,
      // duplicate situations, cooldown) and records the outcome honestly.
      unawaited(_delivery?.presentBreakReminder(settings: settings));
      return;
    }
    _presentBlinkCue();
  }

  void _presentBlinkCue() {
    // FR-08: gentleReminders picks calm, non-alarmist copy; the standard
    // variant is more direct but still non-urgent.
    final message = settings.gentleReminders ? '轻柔眨眼几次，保持眼睛湿润。' : '眨眼提示：请眨眼数次。';
    // Resolve the messenger before the async gap: by the time the delivery
    // result arrives the shell may be deactivated (app closing), where
    // ScaffoldMessenger.of(context) asserts.
    final messenger = ScaffoldMessenger.maybeOf(context);
    unawaited((_notifier!.notify(title: 'ClearView', body: message)).then((delivered) {
      if (delivered || messenger == null) return;
      // Blink cues can fire several times a minute. When the OS toast is not
      // delivered, cap the in-app fallback so it prompts without covering
      // the user's work on every cue.
      final now = _now();
      final last = _lastBlinkFallbackAt;
      if (last != null && now.difference(last) < _blinkFallbackInterval) return;
      _lastBlinkFallbackAt = now;
      messenger.showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: '稍后提醒',
          onPressed: () => _reminderScheduler?.defer(const Duration(minutes: 5)),
        ),
      ));
    }));
  }

  /// FR-04: when notifications are denied or unavailable the prompt surfaces
  /// in-app as the floating micro-break card — it stays put while the user
  /// keeps working, offers 开始 / 稍后 / 结束, and never starts by itself.
  void _showInAppPrompt(ReminderPrompt prompt) {
    if (!mounted) return;
    _openMicroBreak();
  }

  /// Opens the micro-break overlay without navigating. Pending reminders are
  /// held while it is visible so cues never stack on top of each other.
  void _openMicroBreak() {
    if (_microBreakOpen) return;
    setState(() => _microBreakOpen = true);
    _syncSessionSuppression();
  }

  void _closeMicroBreak() {
    if (!_microBreakOpen) return;
    setState(() => _microBreakOpen = false);
    _syncSessionSuppression();
  }

  void _openMicroBreakFromTray() {
    if (mounted) _openMicroBreak();
  }

  /// A store write finished: bump the data revision so the records page and
  /// the journey home re-read events, even when they sit behind the
  /// micro-break card or a routine player.
  void _onEventRecorded() {
    if (mounted) setState(() => _recordsRevision++);
  }

  /// A finished micro-break is a real break: the recorded duration is what
  /// was actually spent, the continuous-use stretch resets, and the accepted
  /// signal keeps the guidance engine in step with what happened.
  void _completeMicroBreak(Duration elapsed) {
    _engine?.noteAccepted();
    _usageTracker.noteBreakCompleted();
    final store = widget.usageEventStore;
    if (store == null) return;
    unawaited(
      store.record(UsageEventType.breakCompleted, elapsed)
          .then((_) => _onEventRecorded())
          .catchError((Object _) {}),
    );
  }

  /// A finished immersive scene is a real break: record the countdown's
  /// elapsed time, reset continuous use, and bump the revision so the records
  /// page and the journey home pick it up at once.
  void _completeScenarioBreak(Duration elapsed) {
    _engine?.noteAccepted();
    _usageTracker.noteBreakCompleted();
    final store = widget.usageEventStore;
    if (store == null) return;
    unawaited(
      store.record(UsageEventType.breakCompleted, elapsed)
          .then((_) => _onEventRecorded())
          .catchError((Object _) {}),
    );
  }

  void _snoozeMicroBreak(int minutes) {
    // Close first: closing re-anchors the reminder schedule, and the deferral
    // must be the later instruction so the 5-minute floor wins.
    _closeMicroBreak();
    _delivery?.defer(minutes: minutes);
  }

  void _syncSessionSuppression() {
    _reminderScheduler?.setSessionActive(
        _playerSessionActive || _microBreakOpen || _scenarioSessionActive);
  }

  /// FR-04: return-to-routine navigation — back to the active routine's page
  /// when a session is underway, otherwise to the journey home. Never
  /// auto-starts a routine without consent.
  void _openCurrentJourney() {
    final session = _liveSession;
    if (session != null) {
      _openRoutine(session.routine, startImmediately: false);
      return;
    }
    _navigate(AppPage.journey);
  }

  void _onSessionActiveChanged(bool active) {
    _playerSessionActive = active;
    _syncSessionSuppression();
  }

  /// Feeds player session phases to the journey strip: running/paused keep
  /// the strip live, completion clears it, and a stop without completion
  /// becomes the neutral interrupted state.
  void _handleSessionSnapshot(RoutineSessionSnapshot snapshot) {
    if (!mounted) return;
    setState(() {
      switch (snapshot.phase) {
        case RoutineSessionPhase.running:
        case RoutineSessionPhase.paused:
          _liveSession = snapshot;
          _interruptedRoutine = null;
        case RoutineSessionPhase.completed:
          _liveSession = null;
          _usageTracker.noteBreakCompleted();
        case RoutineSessionPhase.stopped:
          _liveSession = null;
          _interruptedRoutine = snapshot.routine;
      }
    });
  }

  void _navigate(AppPage target) {
    setState(() {
      page = target;
      _visited.add(target);
      if (target == AppPage.progress) _recordsRevision++;
    });
  }

  AppPage _pageOf(GuideRoutine routine) =>
      routine == blinkTrainingRoutine ? AppPage.trainingPlayer : AppPage.breakPlayer;

  void _openRoutine(GuideRoutine routine, {required bool startImmediately}) {
    final target = _pageOf(routine);
    _navigate(target);
    if (!startImmediately) return;
    final key = target == AppPage.trainingPlayer ? _trainingPlayerKey : _breakPlayerKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      key.currentState?.startSession();
    });
  }

  void _openJourneyLink(JourneyLink link) => switch (link) {
        JourneyLink.library => _navigate(AppPage.library),
        JourneyLink.progress => _navigate(AppPage.progress),
        JourneyLink.settings => _navigate(AppPage.settings),
        JourneyLink.scenarios => _navigate(AppPage.scenarios),
      };

  Future<void> _setLaunchAtLogin(bool enabled) async {
    try {
      await widget.platform.setLaunchAtLogin(enabled);
    } catch (_) {
      if (mounted) {
        setState(() => settingsError = '登录启动设置未能应用到系统，请稍后重试。');
      }
    }
  }

  Future<void> _loadSettings() async {
    final repository = widget.settingsRepository;
    if (repository == null) return;
    setState(() => settingsLoading = true);
    try {
      final loaded = await repository.load();
      if (mounted) {
        setState(() { settings = loaded; settingsLoading = false; });
        // The scheduler starts on defaults; persisted preferences must take
        // effect before the first interval elapses.
        _reminderScheduler?.updateSettings(loaded);
        DesktopRuntime.instance.closeToTray = loaded.closeToTray;
      }
    } catch (_) {
      if (mounted) setState(() { settingsLoading = false; settingsError = '设置读取失败，当前使用默认值。'; });
    }
  }

  Future<void> _exportData() async {
    final store = widget.usageEventStore;
    if (store == null) return;
    try {
      final location = await UsageExportService(store).exportCsv();
      if (!mounted || location == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('数据已导出：$location')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('导出失败，请检查文件权限。')));
    }
  }

  Future<void> _clearData() async {
    final store = widget.usageEventStore;
    if (store == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除本地记录？'),
        content: const Text('这会永久删除 ClearView 已记录的休息与训练事件，无法撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('清除记录')),
        ],
      ),
    );
    if (confirmed != true) return;
    await store.deleteAll();
    if (mounted) {
      // Bump the revision so pages caching events reload the now-empty store.
      setState(() => _recordsRevision++);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('本地事件记录已清除。')));
    }
  }

  Future<void> _resetSettings() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('恢复默认设置？'),
        content: const Text('这会把休息间隔、静音时段、提醒方式等全部偏好恢复为默认值。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('恢复默认')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _updateSettings(const ClearViewSettings());
  }

  void _updateSettings(ClearViewSettings value) {
    final launchChanged = value.launchAtLogin != settings.launchAtLogin;
    setState(() { settings = value; settingsError = null; });
    _reminderScheduler?.updateSettings(value);
    DesktopRuntime.instance.closeToTray = value.closeToTray;
    if (launchChanged) unawaited(_setLaunchAtLogin(value.launchAtLogin));
    final repository = widget.settingsRepository;
    if (repository != null) {
      unawaited(repository.save(value).catchError((Object error) {
        if (mounted) setState(() => settingsError = '设置保存失败，请检查本地存储空间。');
      }));
    }
  }

  // Built fresh on every shell rebuild: the element tree (and the players'
  // GlobalKeys) preserve state across rebuilds, while constructor arguments
  // like the live session snapshot stay current.
  Widget _buildPage(AppPage target) => switch (target) {
    AppPage.journey => JourneyHomePage(
      settings: settings,
      eventStore: widget.usageEventStore,
      engine: _engine,
      clock: widget.clock,
      revision: _recordsRevision,
      usageTracker: _usageTracker,
      liveSession: _liveSession,
      interruptedRoutine: _interruptedRoutine,
      onStartRoutine: (routine) => _openRoutine(routine, startImmediately: true),
      onOpenRoutine: (routine) => _openRoutine(routine, startImmediately: false),
      onOpenLink: _openJourneyLink,
      onStartMicroBreak: _openMicroBreak,
    ),
    AppPage.library => TrainingLibraryPage(
      onOpenRoutine: (routine) => _openRoutine(routine, startImmediately: false),
      onOpenScenarios: () => _navigate(AppPage.scenarios),
    ),
    AppPage.breakPlayer => RoutinePlayerPage(
      key: _breakPlayerKey,
      routine: breakRoutine,
      eventStore: widget.usageEventStore,
      onEventRecorded: _onEventRecorded,
      onSessionActiveChanged: _onSessionActiveChanged,
      onViewRecords: () => _navigate(AppPage.progress),
      onExit: () => _navigate(AppPage.journey),
      onSessionSnapshot: _handleSessionSnapshot,
      overlay: settings.breakOverlayEnabled ? _breakOverlay : null,
      multiDisplayOverlay:
          settings.breakOverlayEnabled ? _multiDisplayOverlay : null,
    ),
    AppPage.trainingPlayer => RoutinePlayerPage(
      key: _trainingPlayerKey,
      routine: blinkTrainingRoutine,
      eventStore: widget.usageEventStore,
      onEventRecorded: _onEventRecorded,
      onSessionActiveChanged: _onSessionActiveChanged,
      onViewRecords: () => _navigate(AppPage.progress),
      onExit: () => _navigate(AppPage.journey),
      onSessionSnapshot: _handleSessionSnapshot,
    ),
    AppPage.scenarios => ScenarioModePage(
      onCompleted: _completeScenarioBreak,
      onSessionActiveChanged: (active) {
        _scenarioSessionActive = active;
        _syncSessionSuppression();
      },
    ),
    AppPage.master => MasterClassPage(
      eventStore: widget.usageEventStore,
      onEventRecorded: _onEventRecorded,
      onCompleted: (_) => _usageTracker.noteBreakCompleted(),
      onSessionActiveChanged: _onSessionActiveChanged,
      onViewRecords: () => _navigate(AppPage.progress),
      onExit: () => _navigate(AppPage.journey),
    ),
    AppPage.progress => TrainingRecordsPage(
      eventStore: widget.usageEventStore,
      clock: widget.clock,
      revision: _recordsRevision,
      onBrowseLibrary: () => _navigate(AppPage.library),
    ),
    AppPage.settings => _SettingsPage(settings: settings, onChanged: _updateSettings, loading: settingsLoading, onExport: _exportData, onClearData: _clearData, onResetSettings: _resetSettings, hasEventStore: widget.usageEventStore != null),
  };

  @override
  Widget build(BuildContext context) {
    if (_onboardingDone == false) {
      return FirstLaunchPage(
        reminderStyle: settings.reminderStyle,
        onReminderStyleChanged: (style) =>
            _updateSettings(settings.copyWith(reminderStyle: style)),
        onSkip: () => _completeOnboarding(),
        onOpenSettings: () =>
            _completeOnboarding(then: () => _navigate(AppPage.settings)),
        onStartRoutine: () => _completeOnboarding(
          then: () => _openRoutine(breakRoutine, startImmediately: true),
        ),
      );
    }
    final palette = CvPalette.of(context);
    final compact = MediaQuery.sizeOf(context).width < 1050;
    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: CvBackdrop(
            child: SafeArea(
              child: Row(children: [
                if (!compact) _buildSidebar(palette),
                Expanded(child: Column(children: [
                  // The journey is a full-bleed scene; every other page keeps
                  // the page header so orientation never depends on the scene.
                  if (page != AppPage.journey)
                    Container(
                      height: 72,
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: palette.glassBorder.withValues(alpha: 0.10),
                          ),
                        ),
                      ),
                      child: Row(children: [
                        Text(_pageTitles[page]!,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                              letterSpacing: 0.2,
                            )),
                        const Spacer(),
                        CvTag(
                          label: '本地优先 · 专注护眼',
                          icon: Icons.shield_outlined,
                          color: palette.muted,
                          border: palette.glassBorder.withValues(alpha: 0.16),
                          background: palette.glass.withValues(alpha: 0.42),
                        ),
                      ]),
                    ),
                  Expanded(child: SingleChildScrollView(
                    padding: page == AppPage.journey
                        ? const EdgeInsets.fromLTRB(18, 14, 18, 16)
                        : const EdgeInsets.fromLTRB(28, 24, 28, 28),
                    child: Center(child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: page == AppPage.journey ? 1560 : 1240,
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (settingsError != null) Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(settingsError!, style: TextStyle(color: palette.danger)),
                        ),
                        // Player pages stay mounted so sessions survive navigation;
                        // hidden pages are laid out but not painted or animated.
                        IndexedStack(
                          index: page.index,
                          children: [
                            for (final target in AppPage.values)
                              TickerMode(
                                enabled: target == page,
                                child: _visited.contains(target)
                                    ? _buildPage(target)
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        ),
                      ]),
                    )),
                  )),
                ])),
              ]),
            ),
          ),
          ),
          // The micro-break sits above every page so a pause fits into work
          // without navigating away. It slides in from the corner it docks to.
          Positioned(
            right: 28,
            bottom: 28,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
                  alignment: Alignment.bottomRight,
                  child: child,
                ),
              ),
              child: _microBreakOpen
                  ? MicroBreakCard(
                      key: const ValueKey('micro-break-card'),
                      onCompleted: _completeMicroBreak,
                      onSnooze: _snoozeMicroBreak,
                      onClose: _closeMicroBreak,
                    )
                  : const SizedBox.shrink(key: ValueKey('micro-break-empty')),
            ),
          ),
        ],
      ),
      bottomNavigationBar: compact ? NavigationBar(
        selectedIndex: () {
          final navIndex = _navItems.indexWhere((item) => item.$1 == page);
          return navIndex < 0 ? 0 : navIndex;
        }(),
        onDestinationSelected: (i) => _navigate(_navItems[i].$1),
        destinations: [
          for (final item in _navItems)
            NavigationDestination(icon: Icon(item.$3), label: item.$2),
        ],
      ) : null,
    );
  }

  String _statusLine() {
    if (widget.usageEventStore == null) return '演示模式 · 未连接本地记录';
    if (_usageTracker.hasSignal) return '本地记录 · 使用时间监测中';
    return '本地记录 · 未连接系统活动监测';
  }

  Widget _buildSidebar(CvPalette palette) => Container(
    width: 232,
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
    decoration: BoxDecoration(
      color: palette.glass.withValues(alpha: 0.34),
      border: Border(
        right: BorderSide(color: palette.glassBorder.withValues(alpha: 0.10)),
      ),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          const CvEyeMark(size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('ClearView',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                      letterSpacing: 0.4,
                    )),
                const SizedBox(height: 2),
                Text('视觉健康 · 陪伴式训练',
                    style: TextStyle(fontSize: 10.5, color: palette.faint)),
              ],
            ),
          ),
        ]),
      ),
      const SizedBox(height: 28),
      Padding(
        padding: const EdgeInsets.only(left: 10, bottom: 8),
        child: Text('导航',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              color: palette.faint,
            )),
      ),
      for (final item in _navItems) Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: _NavTile(
          item: item,
          selected: page == item.$1,
          palette: palette,
          onTap: () => _navigate(item.$1),
        ),
      ),
      const Spacer(),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.glass.withValues(alpha: 0.46),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: palette.glassBorder.withValues(alpha: 0.12),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.success,
                boxShadow: [
                  BoxShadow(
                    color: palette.success.withValues(alpha: 0.6),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Text('本地运行',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                )),
          ]),
          const SizedBox(height: 6),
          ListenableBuilder(
            listenable: _usageTracker,
            builder: (context, _) => Text(
              _statusLine(),
              style: TextStyle(color: palette.faint, fontSize: 10.5, height: 1.4),
            ),
          ),
          const SizedBox(height: 4),
          Text('Desktop · v0.2.0', style: TextStyle(color: palette.faint, fontSize: 10.5)),
        ]),
      ),
    ]),
  );
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final (AppPage, String, IconData) item;
  final bool selected;
  final CvPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    palette.accent.withValues(alpha: 0.20),
                    palette.accentAlt.withValues(alpha: 0.10),
                  ],
                )
              : null,
          border: Border.all(
            color: selected
                ? palette.accent.withValues(alpha: 0.34)
                : Colors.transparent,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                Icon(
                  item.$3,
                  size: 20,
                  color: selected ? palette.accent : palette.muted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.$2,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? palette.ink : palette.muted,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.accent,
                      boxShadow: [
                        BoxShadow(
                          color: palette.accent.withValues(alpha: 0.7),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsPage extends StatefulWidget {
  const _SettingsPage({
    required this.settings,
    required this.onChanged,
    required this.onExport,
    required this.onClearData,
    required this.onResetSettings,
    required this.hasEventStore,
    this.loading = false,
  });

  final ClearViewSettings settings;
  final ValueChanged<ClearViewSettings> onChanged;
  final bool loading;
  final VoidCallback onExport;
  final VoidCallback onClearData;
  final VoidCallback onResetSettings;
  final bool hasEventStore;

  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  // Stable keys so the settings rail can scroll to each section.
  final Map<String, GlobalKey> _sectionKeys = {
    '提醒与节奏': GlobalKey(),
    '提醒方式': GlobalKey(),
    '主动引导': GlobalKey(),
    '数据与隐私': GlobalKey(),
  };

  ClearViewSettings get settings => widget.settings;
  ValueChanged<ClearViewSettings> get onChanged => widget.onChanged;
  bool get loading => widget.loading;
  VoidCallback get onExport => widget.onExport;
  VoidCallback get onClearData => widget.onClearData;
  VoidCallback get onResetSettings => widget.onResetSettings;
  bool get hasEventStore => widget.hasEventStore;

  String _minuteLabel(int minuteOfDay) {
    final h = minuteOfDay ~/ 60;
    final m = minuteOfDay % 60;
    return '$h:${m.toString().padLeft(2, '0')}';
  }

  void _scrollToSection(String name) {
    final context = _sectionKeys[name]?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Heading('设置中心', '按自己的工作节奏调整提醒。', palette,
          icon: Icons.tune_rounded),
      if (loading) const LinearProgressIndicator(),
      const SizedBox(height: 18),
      CvGlass(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _SectionTitle(
            key: _sectionKeys['提醒与节奏'],
            icon: Icons.visibility_outlined,
            title: '眨眼提示',
            palette: palette,
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('启用眨眼提示'),
            value: settings.blinkRemindersEnabled,
            onChanged: (v) => onChanged(settings.copyWith(blinkRemindersEnabled: v)),
          ),
          Text('每分钟提示次数：${settings.blinkRatePerMinute}',
              style: TextStyle(fontSize: 13, color: palette.muted)),
          Slider(
            value: settings.blinkRatePerMinute.toDouble(),
            min: 6,
            max: 8,
            divisions: 2,
            onChanged: (v) => onChanged(settings.copyWith(blinkRatePerMinute: v.round())),
          ),
          Divider(color: palette.glassBorder.withValues(alpha: 0.10), height: 22),
          _SectionTitle(
            icon: Icons.timelapse_rounded,
            title: '休息提醒',
            palette: palette,
          ),
          Text('连续使用间隔：${settings.breakIntervalMinutes} 分钟',
              style: TextStyle(fontSize: 13, color: palette.muted)),
          Slider(
            value: settings.breakIntervalMinutes.toDouble(),
            min: 5,
            max: 30,
            divisions: 25,
            onChanged: (v) => onChanged(settings.copyWith(breakIntervalMinutes: v.round())),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('柔和提醒'),
            subtitle: const Text('开启后提醒文案更平缓温和。'),
            value: settings.gentleReminders,
            onChanged: (v) => onChanged(settings.copyWith(gentleReminders: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('全屏时暂停提醒'),
            value: settings.pauseDuringFullscreen,
            onChanged: (v) => onChanged(settings.copyWith(pauseDuringFullscreen: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('休息时全屏覆盖'),
            subtitle: const Text('休息进行中将主窗口切换为全屏，可随时跳过。'),
            value: settings.breakOverlayEnabled,
            onChanged: (v) => onChanged(settings.copyWith(breakOverlayEnabled: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('登录时启动'),
            value: settings.launchAtLogin,
            onChanged: (v) => onChanged(settings.copyWith(launchAtLogin: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('关闭窗口时最小化到托盘'),
            subtitle: const Text('关闭后可从系统托盘重新打开或退出。'),
            value: settings.closeToTray,
            onChanged: (v) => onChanged(settings.copyWith(closeToTray: v)),
          ),
          Divider(color: palette.glassBorder.withValues(alpha: 0.10), height: 22),
          _SectionTitle(
            key: _sectionKeys['主动引导'],
            icon: Icons.auto_awesome_outlined,
            title: '主动引导',
            palette: palette,
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('主动推荐引导'),
            subtitle: const Text('关闭后首页不再主动推荐，你仍可随时从训练库开始。'),
            value: settings.autoGuideEnabled,
            onChanged: (v) => onChanged(settings.copyWith(autoGuideEnabled: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('静音时段'),
            subtitle: Text(settings.quietHours.enabled ? '在静音时段内不会主动提醒。' : '关闭中；开启后可设定不提醒的时间段。'),
            value: settings.quietHours.enabled,
            onChanged: (v) => onChanged(settings.copyWith(quietHours: settings.quietHours.copyWith(enabled: v))),
          ),
          if (settings.quietHours.enabled) ...[
            Text('开始：${_minuteLabel(settings.quietHours.startMinuteOfDay)}',
                style: TextStyle(fontSize: 13, color: palette.muted)),
            Slider(
              value: settings.quietHours.startMinuteOfDay.toDouble(),
              min: 0,
              max: 24 * 60 - 30,
              divisions: 48,
              onChanged: (v) => onChanged(settings.copyWith(
                  quietHours: settings.quietHours
                      .copyWith(startMinuteOfDay: (v.round() / 30).round() * 30))),
            ),
            Text('结束：${_minuteLabel(settings.quietHours.endMinuteOfDay)}',
                style: TextStyle(fontSize: 13, color: palette.muted)),
            Slider(
              value: settings.quietHours.endMinuteOfDay.toDouble(),
              min: 30,
              max: 24 * 60,
              divisions: 48,
              onChanged: (v) => onChanged(settings.copyWith(
                  quietHours: settings.quietHours
                      .copyWith(endMinuteOfDay: (v.round() / 30).round() * 30))),
            ),
          ],
          Divider(color: palette.glassBorder.withValues(alpha: 0.10), height: 22),
          Wrap(spacing: 10, children: [
            OutlinedButton.icon(
              onPressed: onResetSettings,
              icon: const Icon(Icons.restart_alt),
              label: const Text('恢复默认设置'),
            ),
          ]),
          Divider(color: palette.glassBorder.withValues(alpha: 0.10), height: 22),
          _SectionTitle(
            key: _sectionKeys['提醒方式'],
            icon: Icons.notifications_active_outlined,
            title: '提醒方式',
            palette: palette,
          ),
          RadioGroup<ReminderStyle>(
            groupValue: settings.reminderStyle,
            onChanged: (v) => onChanged(settings.copyWith(reminderStyle: v)),
            child: const Column(children: [
              RadioListTile<ReminderStyle>(value: ReminderStyle.gentle, title: Text('柔和提示'), dense: true, contentPadding: EdgeInsets.zero),
              RadioListTile<ReminderStyle>(value: ReminderStyle.standard, title: Text('标准提示'), dense: true, contentPadding: EdgeInsets.zero),
              RadioListTile<ReminderStyle>(value: ReminderStyle.silent, title: Text('仅记录，不提示'), dense: true, contentPadding: EdgeInsets.zero),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      CvGlass(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _SectionTitle(
            key: _sectionKeys['数据与隐私'],
            icon: Icons.lock_outline_rounded,
            title: '数据与隐私',
            palette: palette,
          ),
          const SizedBox(height: 4),
          Text('事件记录仅保存在本机，默认保留最近 90 天；不记录屏幕截图、窗口标题或键盘内容。',
              style: TextStyle(fontSize: 12, height: 1.6, color: palette.muted)),
          const SizedBox(height: 12),
          Wrap(spacing: 10, children: [
            OutlinedButton.icon(
                onPressed: hasEventStore ? onExport : null,
                icon: const Icon(Icons.download_outlined),
                label: const Text('导出 CSV')),
            TextButton.icon(
              onPressed: hasEventStore ? onClearData : null,
              icon: Icon(Icons.delete_outline, color: palette.danger),
              label: Text('清除本地记录', style: TextStyle(color: palette.danger)),
            ),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      Text('设置保存在本地偏好存储中。系统通知、登录启动、托盘和使用时间检测已接入系统；离开、锁屏或休眠时自动暂停计时与提醒。',
          style: TextStyle(fontSize: 11, height: 1.5, color: palette.faint)),
    ]);

    return LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 980) return content;
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 204,
          child: _SettingsRail(
            settings: settings,
            palette: palette,
            onNavigate: _scrollToSection,
          ),
        ),
        const SizedBox(width: 20),
        Expanded(child: content),
      ]);
    });
  }
}

class _SettingsRail extends StatelessWidget {
  const _SettingsRail({
    required this.settings,
    required this.palette,
    required this.onNavigate,
  });

  final ClearViewSettings settings;
  final CvPalette palette;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return CvGlass(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('设置导航',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              color: palette.faint,
            )),
        const SizedBox(height: 12),
        _RailItem(
          icon: Icons.visibility_outlined,
          title: '提醒与节奏',
          subtitle: '眨眼 ${settings.blinkRatePerMinute}/分 · 间隔 ${settings.breakIntervalMinutes} 分',
          palette: palette,
          onTap: () => onNavigate('提醒与节奏'),
        ),
        const SizedBox(height: 8),
        _RailItem(
          icon: Icons.auto_awesome_outlined,
          title: '主动引导',
          subtitle: settings.autoGuideEnabled ? '已开启主动推荐' : '已关闭主动推荐',
          palette: palette,
          onTap: () => onNavigate('主动引导'),
        ),
        const SizedBox(height: 8),
        _RailItem(
          icon: Icons.notifications_active_outlined,
          title: '提醒方式',
          subtitle: switch (settings.reminderStyle) {
            ReminderStyle.gentle => '柔和提示',
            ReminderStyle.standard => '标准提示',
            ReminderStyle.silent => '仅记录，不提示',
          },
          palette: palette,
          onTap: () => onNavigate('提醒方式'),
        ),
        const SizedBox(height: 8),
        _RailItem(
          icon: Icons.lock_outline_rounded,
          title: '数据与隐私',
          subtitle: '仅保存在本机',
          palette: palette,
          onTap: () => onNavigate('数据与隐私'),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: palette.accent.withValues(alpha: 0.08),
            border: Border.all(color: palette.accent.withValues(alpha: 0.18)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lightbulb_outline,
                size: 16, color: palette.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text('20-20-20 法则：每 20 分钟，远眺 20 英尺外至少 20 秒。',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: palette.muted,
                  )),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final CvPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: palette.glass.withValues(alpha: 0.42),
            border: Border.all(
              color: palette.glassBorder.withValues(alpha: 0.10),
            ),
          ),
          child: Row(children: [
            Icon(icon, size: 18, color: palette.accent),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    )),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: palette.faint)),
              ]),
            ),
            Icon(Icons.keyboard_arrow_right_rounded,
                size: 16, color: palette.faint),
          ]),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    super.key,
    required this.icon,
    required this.title,
    required this.palette,
  });

  final IconData icon;
  final String title;
  final CvPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          CvIconBadge(icon: icon, size: 28),
          const SizedBox(width: 10),
          Text(title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              )),
        ]),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle, this.palette, {this.icon});

  final String title, subtitle;
  final CvPalette palette;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (icon != null) ...[
              CvIconBadge(icon: icon!, size: 34),
              const SizedBox(width: 12),
            ],
            Text(title,
                style: TextStyle(
                  fontSize: 24,
                  height: 32 / 24,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                )),
          ]),
          const SizedBox(height: 6),
          Text(subtitle,
              style: TextStyle(fontSize: 13, height: 1.5, color: palette.muted)),
        ],
      );
}
