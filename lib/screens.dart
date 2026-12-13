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
import 'core/services/multi_display_overlay_controller.dart';
import 'core/services/notification_service.dart';
import 'core/services/reminder_delivery.dart';
import 'core/services/reminder_scheduler.dart';
import 'core/services/system_state_monitor.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';
import 'core/services/usage_export_service.dart';
import 'features/guide/routine_player_page.dart';
import 'core/content/routine_catalog.dart';
import 'features/journey/journey_home_page.dart';
import 'features/scenario/scenario_mode_page.dart';
import 'ui/theme.dart';

enum AppPage {
  journey,
  library,
  breakPlayer,
  trainingPlayer,
  scenarios,
  progress,
  settings,
}

class ClearViewShell extends StatefulWidget {
  const ClearViewShell({
    super.key,
    this.settingsRepository,
    this.usageEventStore,
    this.platform = const UnsupportedDesktopPlatform(),
    this.clock,
  });

  final SettingsRepository? settingsRepository;
  final UsageEventStore? usageEventStore;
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
  ReminderScheduler? _reminderScheduler;
  NotificationService? _notifier;
  SystemStateMonitor? _stateMonitor;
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

  final GlobalKey<RoutinePlayerPageState> _breakPlayerKey = GlobalKey();
  final GlobalKey<RoutinePlayerPageState> _trainingPlayerKey = GlobalKey();
  final Set<AppPage> _visited = {AppPage.journey};

  static const _navItems = [
    (AppPage.journey, '引导', Icons.spa_outlined),
    (AppPage.library, '引导库', Icons.menu_book_outlined),
    (AppPage.progress, '统计', Icons.query_stats_outlined),
    (AppPage.settings, '设置', Icons.settings_outlined),
  ];

  static const _pageTitles = {
    AppPage.journey: '引导',
    AppPage.library: '引导库',
    AppPage.breakPlayer: '休息引导',
    AppPage.trainingPlayer: '眨眼训练',
    AppPage.scenarios: '沉浸场景',
    AppPage.progress: '用眼统计',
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
    _stateMonitor = SystemStateMonitor(
      platform: widget.platform,
      onFullscreenChanged: (active) => _reminderScheduler?.setFullscreenActive(active),
      onAwayChanged: (away) => _reminderScheduler?.setUserAway(away),
    )..start();
    _breakOverlay = BreakOverlayController();
    _multiDisplayOverlay = MultiDisplayOverlayController(
      topology: NativeDisplayTopology(),
      factory: const NativeOverlayWindowFactory(),
      // The primary display shows the in-app break UI; secondary displays
      // get the passive guidance overlay (FR-10).
      shouldCover: (display) => !display.isPrimary,
    )..onSkip = () => _breakPlayerKey.currentState?.skipFromOverlay();
    _loadSettings();
  }

  @override
  void dispose() {
    _stateMonitor?.dispose();
    _reminderScheduler?.dispose();
    unawaited(_breakOverlay?.end());
    _multiDisplayOverlay?.dispose();
    super.dispose();
  }

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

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
    unawaited((_notifier!.notify(title: 'ClearView', body: message)).then((delivered) {
      if (delivered || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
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
  /// in-app with the same defer and return-to-journey actions: the banner
  /// body taps through to the journey, the action defers.
  void _showInAppPrompt(ReminderPrompt prompt) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: GestureDetector(
        onTap: prompt.onOpenJourney,
        child: Text(prompt.message),
      ),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: '稍后提醒',
        onPressed: () => prompt.onDefer(5),
      ),
    ));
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
    _reminderScheduler?.setSessionActive(active);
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
      setState(() {});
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
      liveSession: _liveSession,
      interruptedRoutine: _interruptedRoutine,
      onStartRoutine: (routine) => _openRoutine(routine, startImmediately: true),
      onOpenRoutine: (routine) => _openRoutine(routine, startImmediately: false),
      onOpenLink: _openJourneyLink,
    ),
    AppPage.library => _LibraryPage(
      onOpenRoutine: (routine) => _openRoutine(routine, startImmediately: false),
      onOpenScenarios: () => _navigate(AppPage.scenarios),
    ),
    AppPage.breakPlayer => RoutinePlayerPage(
      key: _breakPlayerKey,
      routine: breakRoutine,
      eventStore: widget.usageEventStore,
      onSessionActiveChanged: _onSessionActiveChanged,
      onSessionSnapshot: _handleSessionSnapshot,
      overlay: settings.breakOverlayEnabled ? _breakOverlay : null,
      multiDisplayOverlay:
          settings.breakOverlayEnabled ? _multiDisplayOverlay : null,
    ),
    AppPage.trainingPlayer => RoutinePlayerPage(
      key: _trainingPlayerKey,
      routine: blinkTrainingRoutine,
      eventStore: widget.usageEventStore,
      onSessionActiveChanged: _onSessionActiveChanged,
      onSessionSnapshot: _handleSessionSnapshot,
    ),
    AppPage.scenarios => const ScenarioModePage(),
    AppPage.progress => _StatisticsPage(eventStore: widget.usageEventStore, clock: widget.clock),
    AppPage.settings => _SettingsPage(settings: settings, onChanged: _updateSettings, loading: settingsLoading, onExport: _exportData, onClearData: _clearData, onResetSettings: _resetSettings, hasEventStore: widget.usageEventStore != null),
  };

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final compact = MediaQuery.sizeOf(context).width < 1050;
    return Scaffold(
      body: SafeArea(child: Row(children: [
        if (!compact) _buildSidebar(palette),
        Expanded(child: Column(children: [
          Container(
            height: 64, padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: palette.surface,
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            alignment: Alignment.centerLeft,
            child: Text(_pageTitles[page]!,
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: palette.ink)),
          ),
          Expanded(child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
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
      ])),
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

  Widget _buildSidebar(CvPalette palette) => Container(
    width: 220, padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(border: Border(right: BorderSide(color: palette.border))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text('◉  ClearView',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: palette.ink)),
      ),
      const SizedBox(height: 20),
      for (final item in _navItems) _NavTile(
        item: item,
        selected: page == item.$1,
        palette: palette,
        onTap: () => _navigate(item.$1),
      ),
      const Spacer(),
      Text(
        widget.usageEventStore == null ? '演示模式 · 未连接本地记录' : '本地记录 · 未连接系统活动监测',
        style: TextStyle(color: palette.faint, fontSize: 11),
      ),
      const SizedBox(height: 4),
      Text('Desktop · v0.2.0', style: TextStyle(color: palette.faint, fontSize: 11)),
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
  Widget build(BuildContext context) => ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        tileColor: selected ? palette.accentSoft : null,
        leading: Icon(item.$3, size: 20, color: selected ? palette.accent : palette.muted),
        title: Text(item.$2,
            style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? palette.ink : palette.muted)),
        onTap: onTap,
      );
}

class _LibraryPage extends StatelessWidget {
  const _LibraryPage({required this.onOpenRoutine, required this.onOpenScenarios});

  final ValueChanged<GuideRoutine> onOpenRoutine;
  final VoidCallback onOpenScenarios;

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Heading('引导库', '选择一次引导，按自己的节奏来。', palette),
      const SizedBox(height: 18),
      for (final routine in [breakRoutine, blinkTrainingRoutine]) ...[
        _RoutineCard(
          title: routine.name,
          purpose: routine.purpose,
          meta: '共 ${routine.steps.length} 步 · 约 ${routine.totalDuration.inMinutes == 0 ? 1 : routine.totalDuration.inMinutes} 分钟',
          palette: palette,
          onTap: () => onOpenRoutine(routine),
        ),
        const SizedBox(height: 12),
      ],
      _RoutineCard(
        title: '沉浸场景',
        purpose: '在安静的环境动画里休息片刻。',
        meta: '可选时长',
        palette: palette,
        onTap: onOpenScenarios,
      ),
    ]);
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.title,
    required this.purpose,
    required this.meta,
    required this.palette,
    required this.onTap,
  });

  final String title, purpose, meta;
  final CvPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
      side: BorderSide(color: palette.border),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.ink)),
            const SizedBox(height: 4),
            Text(purpose, style: TextStyle(fontSize: 14, height: 20 / 14, color: palette.muted)),
            const SizedBox(height: 4),
            Text(meta, style: TextStyle(fontSize: 13, color: palette.faint)),
          ])),
          Icon(Icons.chevron_right, color: palette.faint),
        ]),
      ),
    ),
  );
}

class _StatisticsPage extends StatelessWidget {
  const _StatisticsPage({this.eventStore, this.clock});
  final UsageEventStore? eventStore;

  /// Injected clock so the 7-day window and day buckets stay deterministic
  /// in tests (same pattern as the journey home).
  final DateTime Function()? clock;

  DateTime _now() => clock?.call() ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    if (eventStore == null) {
      final unavailable = _Panel(child: Text('本地事件存储未连接，统计数据不可用。', style: TextStyle(color: palette.muted)));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_Heading('用眼统计', '仅展示实际记录的 ClearView 引导事件，不推测整个系统的屏幕使用时间。', palette), const SizedBox(height: 18), unavailable],
      );
    }
    return FutureBuilder<List<UsageEvent>>(
      future: eventStore!.listSince(_now().subtract(const Duration(days: 7))),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_Heading('用眼统计', '最近 7 天', palette), const SizedBox(height: 18), _Panel(child: Text('读取统计记录失败。', style: TextStyle(color: palette.muted)))],
          );
        }
        if (!snapshot.hasData) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_Heading('用眼统计', '最近 7 天', palette), const SizedBox(height: 18), const LinearProgressIndicator()],
          );
        }
        // FR-06: only routine completions are aggregated; offered, deferred,
        // skipped and interrupted signals must never inflate these counts.
        final completions =
            snapshot.data!.where((e) => e.type.isRoutineCompletion).toList();
        final breaks = completions.where((e) => e.type == UsageEventType.breakCompleted).length;
        final trainings = completions.where((e) => e.type == UsageEventType.blinkTrainingCompleted).length;
        final dayRows = List.generate(7, (index) {
          final day = _now().subtract(Duration(days: 6 - index));
          final count = completions.where((event) =>
            event.completedAt.year == day.year &&
            event.completedAt.month == day.month &&
            event.completedAt.day == day.day).length;
          return (day, count);
        });
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Heading('用眼统计', '最近 7 天的本地完成记录；不包含未监测的系统屏幕活动。', palette),
          const SizedBox(height: 18),
          Wrap(spacing: 14, runSpacing: 14, children: [
            _Metric('完成休息', '$breaks 次', Icons.coffee_outlined, palette),
            _Metric('完成训练', '$trainings 次', Icons.visibility_outlined, palette),
            _Metric('完成引导', '${completions.length} 次', Icons.check_circle_outline, palette),
          ]),
          const SizedBox(height: 18),
          _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('每日完成记录', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.ink)),
            const SizedBox(height: 12),
            for (final row in dayRows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(width: 84, child: Text('${row.$1.month}/${row.$1.day}', style: TextStyle(color: palette.muted))),
                  Expanded(child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: completions.isEmpty ? 0 : row.$2 / completions.length,
                      minHeight: 8,
                      backgroundColor: palette.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                    ),
                  )),
                  SizedBox(width: 42, child: Text('${row.$2} 次', textAlign: TextAlign.end, style: TextStyle(color: palette.ink))),
                ]),
              ),
            const SizedBox(height: 10),
            Text('数据来源：ClearView 本地完成事件。系统活跃屏幕时长、其他应用活动和眨眼提示响应率尚未采集。', style: TextStyle(fontSize: 11, color: palette.muted)),
          ])),
        ]);
      },
    );
  }
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({
    required this.settings,
    required this.onChanged,
    required this.onExport,
    required this.onClearData,
    required this.onResetSettings,
    required this.hasEventStore,
    this.loading = false,
  });

  String _minuteLabel(int minuteOfDay) {
    final h = minuteOfDay ~/ 60;
    final m = minuteOfDay % 60;
    return '$h:${m.toString().padLeft(2, '0')}';
  }

  final ClearViewSettings settings;
  final ValueChanged<ClearViewSettings> onChanged;
  final bool loading;
  final VoidCallback onExport;
  final VoidCallback onClearData;
  final VoidCallback onResetSettings;
  final bool hasEventStore;
  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Heading('设置中心', '按自己的工作节奏调整提醒。', palette),
      if (loading) const LinearProgressIndicator(),
      const SizedBox(height: 18),
      _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('眨眼提示', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.ink)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('启用眨眼提示'), value: settings.blinkRemindersEnabled, onChanged: (v) => onChanged(settings.copyWith(blinkRemindersEnabled: v))),
        Text('每分钟提示次数：${settings.blinkRatePerMinute}', style: TextStyle(color: palette.ink)),
        Slider(value: settings.blinkRatePerMinute.toDouble(), min: 6, max: 8, divisions: 2, onChanged: (v) => onChanged(settings.copyWith(blinkRatePerMinute: v.round()))),
        const Divider(),
        Text('休息提醒', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.ink)),
        Text('连续使用间隔：${settings.breakIntervalMinutes} 分钟', style: TextStyle(color: palette.ink)),
        Slider(value: settings.breakIntervalMinutes.toDouble(), min: 5, max: 30, divisions: 25, onChanged: (v) => onChanged(settings.copyWith(breakIntervalMinutes: v.round()))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('柔和提醒'), subtitle: const Text('开启后提醒文案更平缓温和。'), value: settings.gentleReminders, onChanged: (v) => onChanged(settings.copyWith(gentleReminders: v))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('全屏时暂停提醒'), value: settings.pauseDuringFullscreen, onChanged: (v) => onChanged(settings.copyWith(pauseDuringFullscreen: v))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('休息时全屏覆盖'), subtitle: const Text('休息进行中将主窗口切换为全屏，可随时跳过。'), value: settings.breakOverlayEnabled, onChanged: (v) => onChanged(settings.copyWith(breakOverlayEnabled: v))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('登录时启动'), value: settings.launchAtLogin, onChanged: (v) => onChanged(settings.copyWith(launchAtLogin: v))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('关闭窗口时最小化到托盘'), subtitle: const Text('关闭后可从系统托盘重新打开或退出。'), value: settings.closeToTray, onChanged: (v) => onChanged(settings.copyWith(closeToTray: v))),
        const Divider(),
        Text('主动引导', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.ink)),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('主动推荐引导'), subtitle: const Text('关闭后首页不再主动推荐，你仍可随时从引导库开始。'), value: settings.autoGuideEnabled, onChanged: (v) => onChanged(settings.copyWith(autoGuideEnabled: v))),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('静音时段'), subtitle: Text(settings.quietHours.enabled ? '在静音时段内不会主动提醒。' : '关闭中；开启后可设定不提醒的时间段。'), value: settings.quietHours.enabled, onChanged: (v) => onChanged(settings.copyWith(quietHours: settings.quietHours.copyWith(enabled: v)))),
        if (settings.quietHours.enabled) ...[
          Text('开始：${_minuteLabel(settings.quietHours.startMinuteOfDay)}', style: TextStyle(color: palette.ink)),
          Slider(
            value: settings.quietHours.startMinuteOfDay.toDouble(),
            min: 0,
            max: 24 * 60 - 30,
            divisions: 48,
            onChanged: (v) => onChanged(settings.copyWith(quietHours: settings.quietHours.copyWith(startMinuteOfDay: (v.round() / 30).round() * 30))),
          ),
          Text('结束：${_minuteLabel(settings.quietHours.endMinuteOfDay)}', style: TextStyle(color: palette.ink)),
          Slider(
            value: settings.quietHours.endMinuteOfDay.toDouble(),
            min: 30,
            max: 24 * 60,
            divisions: 48,
            onChanged: (v) => onChanged(settings.copyWith(quietHours: settings.quietHours.copyWith(endMinuteOfDay: (v.round() / 30).round() * 30))),
          ),
        ],
        const Divider(),
        Wrap(spacing: 10, children: [
          OutlinedButton.icon(
            onPressed: onResetSettings,
            icon: const Icon(Icons.restart_alt),
            label: const Text('恢复默认设置'),
          ),
        ]),
        const Divider(),
        Text('提醒方式', style: TextStyle(fontWeight: FontWeight.w600, color: palette.ink)),
        RadioGroup<ReminderStyle>(
          groupValue: settings.reminderStyle,
          onChanged: (v) => onChanged(settings.copyWith(reminderStyle: v)),
          child: const Column(children: [
            RadioListTile<ReminderStyle>(value: ReminderStyle.gentle, title: Text('柔和提示')),
            RadioListTile<ReminderStyle>(value: ReminderStyle.standard, title: Text('标准提示')),
            RadioListTile<ReminderStyle>(value: ReminderStyle.silent, title: Text('仅记录，不提示')),
          ]),
        ),
      ])),
      const SizedBox(height: 18),
      _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('数据与隐私', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: palette.ink)),
        const SizedBox(height: 8),
        const Text('事件记录仅保存在本机，默认保留最近 90 天；不记录屏幕截图、窗口标题或键盘内容。', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 12),
        Wrap(spacing: 10, children: [
          OutlinedButton.icon(onPressed: hasEventStore ? onExport : null, icon: const Icon(Icons.download_outlined), label: const Text('导出 CSV')),
          TextButton.icon(
            onPressed: hasEventStore ? onClearData : null,
            icon: Icon(Icons.delete_outline, color: palette.danger),
            label: Text('清除本地记录', style: TextStyle(color: palette.danger)),
          ),
        ]),
      ])),
      const SizedBox(height: 10),
      Text('设置保存在本地偏好存储中。系统通知、登录启动和托盘行为已接入系统；全屏与离开检测暂不可用，相关选项暂不生效。', style: TextStyle(fontSize: 11, color: palette.muted)),
    ]);
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle, this.palette);
  final String title, subtitle;
  final CvPalette palette;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: palette.ink)),
    const SizedBox(height: 5),
    Text(subtitle, style: TextStyle(fontSize: 12, color: palette.muted)),
  ]);
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CvTokens.radiusPanel),
          side: BorderSide(color: palette.border),
        ),
        child: Padding(padding: const EdgeInsets.all(20), child: child),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.title, this.value, this.icon, this.palette);
  final String title, value;
  final IconData icon;
  final CvPalette palette;
  @override
  Widget build(BuildContext context) => SizedBox(width: 240, child: _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: palette.accent), const SizedBox(height: 12),
    Text(title, style: TextStyle(fontSize: 12, color: palette.muted)),
    const SizedBox(height: 5),
    Text(value, style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600, color: palette.ink)),

  ])));
}
