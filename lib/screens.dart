import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'core/models/clear_view_settings.dart';
import 'core/platform/desktop_platform.dart';
import 'core/platform/desktop_runtime.dart';
import 'core/services/break_overlay_controller.dart';
import 'core/services/notification_service.dart';
import 'core/services/reminder_scheduler.dart';
import 'core/services/session_timer.dart';
import 'core/services/system_state_monitor.dart';
import 'core/models/usage_event.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';
import 'core/services/usage_export_service.dart';
import 'features/scenario/scenario_mode_page.dart';

const ink = Color(0xFF24364E);
const muted = Color(0xFF8290A2);
const blue = Color(0xFF3478E5);
const line = Color(0xFFE9EDF3);

enum AppPage { dashboard, breakGuide, training, statistics, settings, scenarios }

class ClearViewShell extends StatefulWidget {
  const ClearViewShell({
    super.key,
    this.settingsRepository,
    this.usageEventStore,
    this.platform = const UnsupportedDesktopPlatform(),
  });

  final SettingsRepository? settingsRepository;
  final UsageEventStore? usageEventStore;
  final DesktopPlatform platform;
  @override
  State<ClearViewShell> createState() => _ClearViewShellState();
}

class _ClearViewShellState extends State<ClearViewShell> {
  AppPage page = AppPage.dashboard;
  ClearViewSettings settings = const ClearViewSettings();
  bool settingsLoading = false;
  String? settingsError;
  ReminderScheduler? _reminderScheduler;
  NotificationService? _notifier;
  SystemStateMonitor? _stateMonitor;
  BreakOverlayController? _breakOverlay;

  @override
  void initState() {
    super.initState();
    _reminderScheduler = ReminderScheduler(onReminder: _handleReminder)
      ..updateSettings(settings);
    _notifier = NotificationService(platform: widget.platform);
    _stateMonitor = SystemStateMonitor(
      platform: widget.platform,
      onFullscreenChanged: (active) => _reminderScheduler?.setFullscreenActive(active),
      onAwayChanged: (away) => _reminderScheduler?.setUserAway(away),
    )..start();
    _breakOverlay = BreakOverlayController();
    _loadSettings();
  }

  @override
  void dispose() {
    _stateMonitor?.dispose();
    _reminderScheduler?.dispose();
    unawaited(_breakOverlay?.end());
    super.dispose();
  }

  void _handleReminder(ReminderKind kind) {
    if (!mounted || settings.reminderStyle == ReminderStyle.silent) return;
    final title = 'ClearView';
    final message = kind == ReminderKind.blinkCue
        ? '轻柔眨眼几次，保持眼睛湿润。'
        : '已连续使用一段时间，安排一次 20 秒休息吧。';
    unawaited((_notifier!.notify(title: title, body: message)).then((delivered) {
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

  void _onSessionActiveChanged(bool active) {
    _reminderScheduler?.setSessionActive(active);
  }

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
  static const items = [
    (AppPage.dashboard, '总览', Icons.space_dashboard_outlined),
    (AppPage.breakGuide, '休息引导', Icons.coffee_outlined),
    (AppPage.training, '眨眼训练', Icons.remove_red_eye_outlined),
    (AppPage.statistics, '用眼统计', Icons.query_stats_outlined),
    (AppPage.settings, '设置中心', Icons.settings_outlined),
    (AppPage.scenarios, '沉浸场景', Icons.auto_awesome_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 1050;
    return Scaffold(
      body: SafeArea(child: Row(children: [
        if (!compact) Container(
          width: 220, padding: const EdgeInsets.all(18),
          decoration: const BoxDecoration(border: Border(right: BorderSide(color: line))),
          child: Material(color: Colors.white, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('◉  ClearView', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: ink)),
            const SizedBox(height: 28),
            for (final item in items)
              ListTile(
                dense: true, leading: Icon(item.$3, color: page == item.$1 ? blue : muted),
                title: Text(item.$2, style: TextStyle(color: page == item.$1 ? blue : ink)),
                selected: page == item.$1, onTap: () => setState(() => page = item.$1),
              ),
            const Spacer(),
            const Text('Desktop · v0.2.0', style: TextStyle(color: muted, fontSize: 11)),
          ])),
        ),
        Expanded(child: Column(children: [
          Container(
            height: 68, padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: line))),
            child: Row(children: [
              Expanded(child: Text(items[page.index].$2, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: ink))),
              const Icon(Icons.circle, size: 8, color: muted),
              const SizedBox(width: 8),
              Text(widget.usageEventStore == null ? '演示模式 · 未连接本地记录' : '本地记录 · 未连接系统活动监测', style: const TextStyle(color: muted, fontSize: 12)),
            ]),
          ),
          Expanded(child: SingleChildScrollView(
            key: ValueKey(page), padding: const EdgeInsets.all(24),
            child: Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (settingsError != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(settingsError!, style: const TextStyle(color: Colors.red))),
                _buildPage(),
              ]),
            )),
          )),
        ])),
      ])),
      bottomNavigationBar: compact ? NavigationBar(
        selectedIndex: page.index,
        onDestinationSelected: (i) => setState(() => page = AppPage.values[i]),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), label: '总览'),
          NavigationDestination(icon: Icon(Icons.coffee_outlined), label: '休息'),
          NavigationDestination(icon: Icon(Icons.remove_red_eye_outlined), label: '训练'),
          NavigationDestination(icon: Icon(Icons.query_stats_outlined), label: '统计'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: '设置'),
          NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), label: '场景'),
        ],
      ) : null,
    );
  }

  Widget _buildPage() => switch (page) {
    AppPage.dashboard => _Dashboard(
      eventStore: widget.usageEventStore,
      onBreak: () => setState(() => page = AppPage.breakGuide),
      onTraining: () => setState(() => page = AppPage.training),
      onScenario: () => setState(() => page = AppPage.scenarios),
    ),
    AppPage.breakGuide => _InfoPage(title: '休息引导', description: '看向窗外或房间另一端的真实物体，放松视线。', isTraining: false, eventStore: widget.usageEventStore, onSessionActiveChanged: _onSessionActiveChanged, overlay: settings.breakOverlayEnabled ? _breakOverlay : null),
    AppPage.training => _InfoPage(title: '眨眼训练', description: '自然眨眼 30 秒 · 轻柔完整眨眼 60 秒 · 自然恢复 30 秒。不要用力挤眼。', isTraining: true, eventStore: widget.usageEventStore, onSessionActiveChanged: _onSessionActiveChanged),
    AppPage.statistics => _StatisticsPage(eventStore: widget.usageEventStore),
    AppPage.settings => _SettingsPage(settings: settings, onChanged: _updateSettings, loading: settingsLoading, onExport: _exportData, onClearData: _clearData, hasEventStore: widget.usageEventStore != null),
    AppPage.scenarios => const ScenarioModePage(),
  };
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.onBreak, required this.onTraining, required this.onScenario, this.eventStore});
  final VoidCallback onBreak, onTraining, onScenario;
  final UsageEventStore? eventStore;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const _Heading('今天的节奏', '了解屏幕使用情况，适时给眼睛一点空间。'),
    const SizedBox(height: 18),
    _UsageSummary(eventStore: eventStore),
    const SizedBox(height: 20),
    _WeeklyUsage(eventStore: eventStore),
    const SizedBox(height: 20),
    const Text('快速开始', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
    const SizedBox(height: 12),
    Wrap(spacing: 12, children: [
      FilledButton.icon(onPressed: onBreak, icon: const Icon(Icons.coffee), label: const Text('开始休息')),
      OutlinedButton.icon(onPressed: onTraining, icon: const Icon(Icons.visibility), label: const Text('眨眼练习')),
      OutlinedButton.icon(onPressed: onScenario, icon: const Icon(Icons.auto_awesome), label: const Text('沉浸式休息')),
    ]),
  ]);
}


class _UsageSummary extends StatelessWidget {
  const _UsageSummary({required this.eventStore});
  final UsageEventStore? eventStore;

  @override
  Widget build(BuildContext context) {
    if (eventStore == null) {
      return const _Panel(child: Text('本地事件存储未连接。当前不展示模拟统计数据。', style: TextStyle(color: muted)));
    }
    return FutureBuilder<List<UsageEvent>>(
      future: eventStore!.listSince(DateTime.now().subtract(const Duration(hours: 24))),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const _Panel(child: Text('读取本地统计失败。', style: TextStyle(color: muted)));
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final events = snapshot.data!;
        final breaks = events.where((e) => e.type == UsageEventType.breakCompleted).length;
        final trainings = events.where((e) => e.type == UsageEventType.blinkTrainingCompleted).length;
        final minutes = events.fold<int>(0, (sum, event) => sum + event.durationSeconds) ~/ 60;
        return Wrap(spacing: 14, runSpacing: 14, children: [
          _Metric('近 24 小时完成休息', '$breaks 次', Icons.coffee_outlined),
          _Metric('近 24 小时训练', '$trainings 次', Icons.remove_red_eye_outlined),
          _Metric('累计引导时长', '$minutes 分钟', Icons.timelapse_outlined),
        ]);
      },
    );
  }
}

class _WeeklyUsage extends StatelessWidget {
  const _WeeklyUsage({required this.eventStore});
  final UsageEventStore? eventStore;

  @override
  Widget build(BuildContext context) {
    if (eventStore == null) {
      return const _Panel(child: Text('本地事件趋势尚不可用。', style: TextStyle(color: muted)));
    }
    return FutureBuilder<List<UsageEvent>>(
      future: eventStore!.listSince(DateTime.now().subtract(const Duration(days: 7))),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final events = snapshot.data!;
        final counts = List.generate(7, (index) {
          final date = DateTime.now().subtract(Duration(days: 6 - index));
          return events.where((event) =>
            event.completedAt.year == date.year &&
            event.completedAt.month == date.month &&
            event.completedAt.day == date.day).length;
        });
        final maxCount = counts.fold<int>(1, (maxValue, count) => count > maxValue ? count : maxValue);
        return _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('最近 7 天完成趋势', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
          const SizedBox(height: 8),
          const Text('只统计 ClearView 中实际完成的休息与训练，不代表系统屏幕使用时长。', style: TextStyle(fontSize: 11, color: muted)),
          const SizedBox(height: 20),
          SizedBox(height: 96, child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [for (final count in counts) Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text('$count', style: const TextStyle(fontSize: 10, color: muted)),
                const SizedBox(height: 4),
                Container(
                  height: count == 0 ? 3 : 72 * count / maxCount,
                  decoration: BoxDecoration(color: blue.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(4)),
                ),
              ]),
            ))],
          )),
        ]));
      },
    );
  }
}

class _StatisticsPage extends StatelessWidget {
  const _StatisticsPage({this.eventStore});
  final UsageEventStore? eventStore;

  @override
  Widget build(BuildContext context) {
    const unavailable = _Panel(child: Text('本地事件存储未连接，统计数据不可用。', style: TextStyle(color: muted)));
    if (eventStore == null) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_Heading('用眼统计', '仅展示实际记录的 ClearView 引导事件，不推测整个系统的屏幕使用时间。'), SizedBox(height: 18), unavailable],
      );
    }
    return FutureBuilder<List<UsageEvent>>(
      future: eventStore!.listSince(DateTime.now().subtract(const Duration(days: 7))),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_Heading('用眼统计', '最近 7 天'), SizedBox(height: 18), _Panel(child: Text('读取统计记录失败。', style: TextStyle(color: muted)))],
          );
        }
        if (!snapshot.hasData) {
          return const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_Heading('用眼统计', '最近 7 天'), SizedBox(height: 18), LinearProgressIndicator()],
          );
        }
        final events = snapshot.data!;
        final breaks = events.where((e) => e.type == UsageEventType.breakCompleted).length;
        final trainings = events.where((e) => e.type == UsageEventType.blinkTrainingCompleted).length;
        final dayRows = List.generate(7, (index) {
          final day = DateTime.now().subtract(Duration(days: 6 - index));
          final count = events.where((event) =>
            event.completedAt.year == day.year &&
            event.completedAt.month == day.month &&
            event.completedAt.day == day.day).length;
          return (day, count);
        });
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Heading('用眼统计', '最近 7 天的本地完成记录；不包含未监测的系统屏幕活动。'),
          const SizedBox(height: 18),
          Wrap(spacing: 14, runSpacing: 14, children: [
            _Metric('完成休息', '$breaks 次', Icons.coffee_outlined),
            _Metric('完成训练', '$trainings 次', Icons.visibility_outlined),
            _Metric('完成引导', '${events.length} 次', Icons.check_circle_outline),
          ]),
          const SizedBox(height: 18),
          _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('每日完成记录', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
            const SizedBox(height: 12),
            for (final row in dayRows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(width: 84, child: Text('${row.$1.month}/${row.$1.day}', style: const TextStyle(color: muted))),
                  Expanded(child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: events.isEmpty ? 0 : row.$2 / events.length, minHeight: 8),
                  )),
                  SizedBox(width: 42, child: Text('${row.$2} 次', textAlign: TextAlign.end)),
                ]),
              ),
            const SizedBox(height: 10),
            const Text('数据来源：ClearView 本地完成事件。系统活跃屏幕时长、其他应用活动和眨眼提示响应率尚未采集。', style: TextStyle(fontSize: 11, color: muted)),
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
    required this.hasEventStore,
    this.loading = false,
  });
  final ClearViewSettings settings;
  final ValueChanged<ClearViewSettings> onChanged;
  final bool loading;
  final VoidCallback onExport;
  final VoidCallback onClearData;
  final bool hasEventStore;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const _Heading('设置中心', '按自己的工作节奏调整提醒。'),
    if (loading) const LinearProgressIndicator(),
    const SizedBox(height: 18),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('眨眼提示', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('启用眨眼提示'), value: settings.blinkRemindersEnabled, onChanged: (v) => onChanged(settings.copyWith(blinkRemindersEnabled: v))),
      Text('每分钟提示次数：${settings.blinkRatePerMinute}'),
      Slider(value: settings.blinkRatePerMinute.toDouble(), min: 6, max: 8, divisions: 2, onChanged: (v) => onChanged(settings.copyWith(blinkRatePerMinute: v.round()))),
      const Divider(),
      const Text('休息提醒', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
      Text('连续使用间隔：${settings.breakIntervalMinutes} 分钟'),
      Slider(value: settings.breakIntervalMinutes.toDouble(), min: 5, max: 30, divisions: 25, onChanged: (v) => onChanged(settings.copyWith(breakIntervalMinutes: v.round()))),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('柔和提醒'), value: settings.gentleReminders, onChanged: (v) => onChanged(settings.copyWith(gentleReminders: v))),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('全屏时暂停提醒'), value: settings.pauseDuringFullscreen, onChanged: (v) => onChanged(settings.copyWith(pauseDuringFullscreen: v))),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('休息时全屏覆盖'), subtitle: const Text('休息进行中将主窗口切换为全屏，可随时跳过。'), value: settings.breakOverlayEnabled, onChanged: (v) => onChanged(settings.copyWith(breakOverlayEnabled: v))),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('登录时启动'), value: settings.launchAtLogin, onChanged: (v) => onChanged(settings.copyWith(launchAtLogin: v))),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('关闭窗口时最小化到托盘'), subtitle: const Text('关闭后可从系统托盘重新打开或退出。'), value: settings.closeToTray, onChanged: (v) => onChanged(settings.copyWith(closeToTray: v))),
      const Divider(),
      const Text('提醒方式', style: TextStyle(fontWeight: FontWeight.bold, color: ink)),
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
      const Text('数据与隐私', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
      const SizedBox(height: 8),
      const Text('事件记录仅保存在本机，默认保留最近 90 天；不记录屏幕截图、窗口标题或键盘内容。', style: TextStyle(fontSize: 12, color: muted)),
      const SizedBox(height: 12),
      Wrap(spacing: 10, children: [
        OutlinedButton.icon(onPressed: hasEventStore ? onExport : null, icon: const Icon(Icons.download_outlined), label: const Text('导出 CSV')),
        TextButton.icon(onPressed: hasEventStore ? onClearData : null, icon: const Icon(Icons.delete_outline), label: const Text('清除本地记录')),
      ]),
    ])),
    const SizedBox(height: 10),
    const Text('设置保存在本地偏好存储中。系统通知、登录启动和托盘行为已接入系统；全屏与离开检测暂不可用，相关选项暂不生效。', style: TextStyle(fontSize: 11, color: muted)),
  ]);
}

class _InfoPage extends StatefulWidget {
  const _InfoPage({required this.title, required this.description, required this.isTraining, this.eventStore, this.onSessionActiveChanged, this.overlay});
  final String title, description;
  final bool isTraining;
  final UsageEventStore? eventStore;
  final ValueChanged<bool>? onSessionActiveChanged;
  final BreakOverlayController? overlay;

  @override
  State<_InfoPage> createState() => _InfoPageState();
}

class _InfoPageState extends State<_InfoPage> {
  late final Duration _duration;
  late final SessionTimer _timer;
  Duration _remaining = Duration.zero;
  bool _hasStarted = false;
  bool _completed = false;

  bool get _isTraining => widget.isTraining;

  @override
  void initState() {
    super.initState();
    _duration = _isTraining ? const Duration(seconds: 120) : const Duration(seconds: 20);
    _remaining = _duration;
    _timer = SessionTimer(
      onTick: (remaining) {
        if (mounted) setState(() => _remaining = remaining);
      },
      onComplete: () {
        if (mounted) setState(() => _completed = true);
        widget.onSessionActiveChanged?.call(false);
        unawaited(widget.overlay?.end());
        final store = widget.eventStore;
        if (store != null) {
          final type = _isTraining ? UsageEventType.blinkTrainingCompleted : UsageEventType.breakCompleted;
          unawaited(store.record(type, _duration).catchError((Object _) {}));
        }
      },
    );
  }

  @override
  void dispose() {
    widget.onSessionActiveChanged?.call(false);
    unawaited(widget.overlay?.end());
    _timer.dispose();
    super.dispose();
  }

  String get _timeLabel {
    final minutes = _remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = _remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String get _phaseLabel {
    if (!_isTraining) return '休息时间';
    final elapsed = _duration.inSeconds - _remaining.inSeconds;
    if (elapsed < 30) return '阶段 1/3 · 自然眨眼';
    if (elapsed < 90) return '阶段 2/3 · 轻柔完整眨眼';
    return '阶段 3/3 · 自然恢复';
  }

  void _startOrResume() {
    if (_completed || _remaining == Duration.zero) {
      setState(() {
        _remaining = _duration;
        _completed = false;
        _hasStarted = true;
      });
      _timer.start(_duration);
    } else if (_hasStarted) {
      _timer.resume();
    } else {
      setState(() => _hasStarted = true);
      _timer.start(_duration);
    }
    widget.onSessionActiveChanged?.call(true);
    if (!_isTraining && _timer.isRunning) {
      unawaited(widget.overlay?.start());
    }
  }

  void _pause() {
    _timer.pause();
    widget.onSessionActiveChanged?.call(false);
    unawaited(widget.overlay?.end());
    setState(() {});
  }

  void _reset() {
    _timer.reset();
    widget.onSessionActiveChanged?.call(false);
    unawaited(widget.overlay?.end());
    setState(() {
      _remaining = _duration;
      _hasStarted = false;
      _completed = false;
    });
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): _pause,
    },
    child: Focus(autofocus: true, child: _buildBody(context)),
  );

  Widget _buildBody(BuildContext context) => Column(children: [
    _Heading(widget.title, widget.description),
    const SizedBox(height: 20),
    _Panel(child: Column(children: [
      const Icon(Icons.spa_outlined, color: blue, size: 64),
      const SizedBox(height: 16),
      Text(_completed ? '已完成' : _timeLabel, style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: blue)),
      const SizedBox(height: 8),
      Text(_completed ? '本次流程已结束，可以按自己的节奏返回工作。' : _phaseLabel,
        textAlign: TextAlign.center, style: const TextStyle(color: muted)),
      const SizedBox(height: 12),
      Text(widget.description, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
      const SizedBox(height: 18),
      Wrap(spacing: 10, alignment: WrapAlignment.center, children: [
        FilledButton(
          onPressed: _timer.isRunning ? null : _startOrResume,
          child: Text(_completed ? '再来一次' : (_hasStarted ? '继续' : '开始')),
        ),
        OutlinedButton(onPressed: _hasStarted && !_completed ? _pause : null, child: const Text('暂停')),
        TextButton(onPressed: _reset, child: const Text('重置')),
      ]),
      const SizedBox(height: 10),
      Text(_isTraining
        ? '全程 120 秒；保持自然、轻柔，不要用力挤眼。'
        : '请看向真实远处的物体；屏幕动画不能替代远眺。',
        textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: muted)),
    ])),
  ]);
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: ink)),
    const SizedBox(height: 5),
    Text(subtitle, style: const TextStyle(fontSize: 12, color: muted)),
  ]);
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: line)),
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.title, this.value, this.icon);
  final String title, value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SizedBox(width: 240, child: _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: blue), const SizedBox(height: 12),
    Text(title, style: const TextStyle(fontSize: 12, color: muted)),
    const SizedBox(height: 5),
    Text(value, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: ink)),

  ])));
}
