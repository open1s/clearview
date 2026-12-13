import 'package:material_ui/material_ui.dart';

import '../../core/content/routine_catalog.dart';
import '../../core/models/usage_event.dart';
import '../../core/services/streak_calculator.dart';
import '../../core/services/usage_event_store.dart';
import '../../ui/theme.dart';
import '../../ui/visuals.dart';

/// UX-05 Training Records (visual-design-spec §6): what the user actually
/// did in ClearView, derived only from completion events. No vision or
/// eye-health interpretation of any kind.
enum RecordsPeriod { last7Days, last30Days, all }

class TrainingRecordsPage extends StatefulWidget {
  const TrainingRecordsPage({
    super.key,
    this.eventStore,
    this.clock,
    this.revision = 0,
    required this.onBrowseLibrary,
  });

  /// Null when the local store is not connected; the page then says so
  /// instead of showing an empty-but-successful state.
  final UsageEventStore? eventStore;

  /// Injected clock so period windows and day buckets stay deterministic.
  final DateTime Function()? clock;

  /// Bumped by the shell on every visit so the history is re-read; the page
  /// stays mounted in the IndexedStack while sessions finish on other pages.
  final int revision;

  /// Shown in the empty state so the user can go find a course to start.
  final VoidCallback onBrowseLibrary;

  @override
  State<TrainingRecordsPage> createState() => _TrainingRecordsPageState();
}

enum _LoadStatus { loading, ready, error }

class _TrainingRecordsPageState extends State<TrainingRecordsPage> {
  _LoadStatus _status = _LoadStatus.loading;
  List<UsageEvent> _events = const [];
  RecordsPeriod _period = RecordsPeriod.last7Days;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  @override
  void didUpdateWidget(covariant TrainingRecordsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _loadEvents(quiet: true);
  }

  /// Reads the full local history once and filters per period in memory, so
  /// switching periods keeps chart and list consistent without re-querying.
  /// [quiet] refreshes in place without flashing the loading state.
  Future<void> _loadEvents({bool quiet = false}) async {
    final store = widget.eventStore;
    if (store == null) {
      if (mounted) setState(() => _status = _LoadStatus.error);
      return;
    }
    if (!quiet) setState(() => _status = _LoadStatus.loading);
    try {
      final events = await store
          .listSince(DateTime.fromMillisecondsSinceEpoch(0));
      if (!mounted) return;
      setState(() {
        _events = events;
        _status = _LoadStatus.ready;
      });
    } catch (_) {
      if (mounted) setState(() => _status = _LoadStatus.error);
    }
  }

  DateTime get _periodStart => switch (_period) {
        RecordsPeriod.last7Days =>
          _now().subtract(const Duration(days: 7)),
        RecordsPeriod.last30Days =>
          _now().subtract(const Duration(days: 30)),
        RecordsPeriod.all => DateTime.fromMillisecondsSinceEpoch(0),
      };

  /// FR-06: only routine completions are aggregated; offered, deferred,
  /// skipped and interrupted signals never inflate the summary.
  List<UsageEvent> get _periodCompletions => _events
      .where((event) =>
          event.type.isRoutineCompletion && !event.completedAt.isBefore(_periodStart))
      .toList(growable: false);

  List<UsageEvent> get _periodInterrupted => _events
      .where((event) =>
          event.type == UsageEventType.interrupted &&
          !event.completedAt.isBefore(_periodStart))
      .toList(growable: false);

  GuideRoutine? _routineOf(UsageEventType type) {
    for (final routine in shippedRoutines) {
      if (routine.eventType == type) return routine;
    }
    return null;
  }

  String _protocolName(UsageEventType type) =>
      _routineOf(type)?.name ?? '未识别的方案';

  String _formatSeconds(int seconds) {
    if (seconds < 60) return '$seconds 秒';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final rest = seconds % 60;
    if (hours > 0) {
      return minutes > 0 ? '$hours 小时 $minutes 分钟' : '$hours 小时';
    }
    return rest > 0 ? '$minutes 分 $rest 秒' : '$minutes 分钟';
  }

  String _formatTime(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.month}/${time.day} ${two(time.hour)}:${two(time.minute)}';
  }

  /// Day buckets covered by the chart. "All" is capped at 60 days and the
  /// covered range is labeled, so partial history is never extrapolated.
  List<DateTime> _chartDays(List<UsageEvent> completions) {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    final length = switch (_period) {
      RecordsPeriod.last7Days => 7,
      RecordsPeriod.last30Days => 30,
      RecordsPeriod.all => () {
          if (completions.isEmpty) return 1;
          final earliest = completions
              .map((event) => event.completedAt)
              .reduce((a, b) => a.isBefore(b) ? a : b);
          final earliestDay = DateTime(earliest.year, earliest.month, earliest.day);
          final days = today.difference(earliestDay).inDays + 1;
          return days > 60 ? 60 : days;
        }(),
    };
    return List.generate(
        length, (index) => today.subtract(Duration(days: length - 1 - index)));
  }

  String _chartSemanticsLabel(List<DateTime> days, List<int> counts) {
    final parts = <String>[];
    for (var i = 0; i < days.length; i++) {
      if (counts[i] == 0) continue;
      parts.add('${days[i].month} 月 ${days[i].day} 日 ${counts[i]} 次');
    }
    return parts.isEmpty ? '所选时间段内没有完成记录。' : '每日完成记录：${parts.join('，')}。';
  }

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final heading = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('训练记录',
                  style: TextStyle(
                      fontSize: 24,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: palette.ink)),
              const SizedBox(height: 6),
              Text('这里只记录你在 ClearView 完成的训练；不评估视力，也不推测整体屏幕使用时间。',
                  style: TextStyle(
                      fontSize: 13.5, height: 20 / 13.5, color: palette.muted)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        CvTag(
          label: '仅本机记录',
          icon: Icons.lock_outline_rounded,
          color: palette.success,
        ),
      ],
    );

    if (widget.eventStore == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          const SizedBox(height: 18),
          _Panel(
            palette: palette,
            child: Row(children: [
              CvIconBadge(
                  icon: Icons.cloud_off_outlined,
                  size: 38,
                  color: palette.faint),
              const SizedBox(width: 12),
              Expanded(
                child: Text('本地事件存储未连接，训练记录不可用。',
                    style: TextStyle(fontSize: 14, color: palette.muted)),
              ),
            ]),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading,
        const SizedBox(height: 18),
        switch (_status) {
          _LoadStatus.loading => const LinearProgressIndicator(),
          _LoadStatus.error => _Panel(
              palette: palette,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    CvIconBadge(
                        icon: Icons.error_outline_rounded,
                        size: 38,
                        color: palette.danger),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('读取训练记录失败。',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: palette.ink)),
                          const SizedBox(height: 4),
                          Text('本地记录暂时无法读取，没有可展示的数据。',
                              style: TextStyle(
                                  fontSize: 13.5, color: palette.muted)),
                        ],
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  CvPrimaryButton(
                    label: '重试',
                    icon: Icons.refresh_rounded,
                    minWidth: 120,
                    height: 44,
                    onPressed: _loadEvents,
                  ),
                ],
              ),
            ),
          _LoadStatus.ready => _buildReady(context, palette),
        },
      ],
    );
  }

  Widget _buildReady(BuildContext context, CvPalette palette) {
    final completions = _periodCompletions;
    if (completions.isEmpty) {
      return _Panel(
        palette: palette,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              CvIconBadge(
                  icon: Icons.insights_rounded,
                  size: 38,
                  color: palette.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('还没有训练记录。',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: palette.ink)),
                    const SizedBox(height: 4),
                    Text('完成一次训练后，记录会出现在这里。',
                        style: TextStyle(fontSize: 13.5, color: palette.muted)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 16),
            CvPrimaryButton(
              label: '浏览课程',
              icon: Icons.arrow_forward_rounded,
              minWidth: 140,
              height: 44,
              onPressed: widget.onBrowseLibrary,
            ),
          ],
        ),
      );
    }

    final totalSeconds =
        completions.fold(0, (sum, event) => sum + event.durationSeconds);
    final distinctProtocols =
        completions.map((event) => event.type).toSet().length;
    final interrupted = _periodInterrupted;
    // The streak is a consistency measure over the whole local history, so it
    // is computed from every event rather than the selected period window.
    final streak = StreakCalculator.summarize(_events, _now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StreakPanel(summary: streak, palette: palette),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: _Metric(
              icon: Icons.check_circle_outline_rounded,
              color: palette.accent,
              label: '完成会话',
              value: '${completions.length} 次',
              palette: palette,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _Metric(
              icon: Icons.hourglass_bottom_rounded,
              color: palette.accentAlt,
              label: '累计参与时长',
              value: _formatSeconds(totalSeconds),
              palette: palette,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _Metric(
              icon: Icons.auto_awesome_outlined,
              color: palette.success,
              label: '使用方案',
              value: '$distinctProtocols 种',
              palette: palette,
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Text('统计来自 ClearView 本地完成记录，只覆盖所选时间段。',
            style: TextStyle(fontSize: 12, color: palette.faint)),
        const SizedBox(height: 18),
        SegmentedButton<RecordsPeriod>(
          segments: const [
            ButtonSegment(
                value: RecordsPeriod.last7Days, label: Text('近 7 天')),
            ButtonSegment(
                value: RecordsPeriod.last30Days, label: Text('近 30 天')),
            ButtonSegment(value: RecordsPeriod.all, label: Text('全部')),
          ],
          selected: {_period},
          onSelectionChanged: (selection) =>
              setState(() => _period = selection.first),
          showSelectedIcon: false,
        ),
        const SizedBox(height: 18),
        _DailyChart(
          days: _chartDays(completions),
          completions: completions,
          now: (widget.clock ?? DateTime.now)(),
          palette: palette,
          semanticsLabelBuilder: _chartSemanticsLabel,
        ),
        const SizedBox(height: 18),
        _ProtocolBreakdown(
          completions: completions,
          interruptedCount: interrupted.length,
          palette: palette,
          protocolName: _protocolName,
          formatSeconds: _formatSeconds,
        ),
        const SizedBox(height: 18),
        _RecentSessions(
          completions: completions,
          palette: palette,
          protocolName: _protocolName,
          formatSeconds: _formatSeconds,
          formatTime: _formatTime,
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.palette, required this.child});

  final CvPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CvGlass(
      padding: const EdgeInsets.all(CvTokens.paddingPanel),
      child: child,
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.palette,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final CvPalette palette;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CvGlass(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      radius: 18,
      child: Row(children: [
        CvIconBadge(icon: icon, size: 42, color: color),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(fontSize: 12.5, color: palette.muted)),
              const SizedBox(height: 4),
              Text(value,
                  style: TextStyle(
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: palette.ink)),
            ],
          ),
        ),
      ]),
    );
  }
}

/// The eye-care consistency banner: a live streak count over the whole local
/// history, with the best record and the next milestone as the nudge. It is
/// derived only from completion days and makes no eye-health claim.
class _StreakPanel extends StatelessWidget {
  const _StreakPanel({required this.summary, required this.palette});

  final StreakSummary summary;
  final CvPalette palette;

  @override
  Widget build(BuildContext context) {
    final milestone =
        StreakCalculator.nextMilestoneAfter(summary.currentStreak);
    final remaining = milestone == null ? null : milestone - summary.currentStreak;
    return CvGlass(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      radius: 20,
      glow: true,
      borderColor: palette.accent.withValues(alpha: 0.22),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.accent, palette.accentAlt],
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.accent.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              Icons.local_fire_department_rounded,
              color: palette.onAccent,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('连续护眼',
                        style: TextStyle(fontSize: 13, color: palette.muted)),
                    const SizedBox(width: 10),
                    Text('${summary.currentStreak}',
                        style: TextStyle(
                            fontSize: 28,
                            height: 1.05,
                            fontWeight: FontWeight.w800,
                            color: palette.ink)),
                    Text(' 天',
                        style: TextStyle(fontSize: 14, color: palette.ink)),
                    const SizedBox(width: 12),
                    CvTag(
                      label: '最佳 ${summary.bestStreak} 天',
                      color: palette.accentAlt,
                      background: palette.accentAlt.withValues(alpha: 0.10),
                      border: palette.accentAlt.withValues(alpha: 0.20),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(_statusLine(summary),
                    style: TextStyle(fontSize: 12.5, color: palette.muted)),
              ],
            ),
          ),
          if (remaining != null && summary.currentStreak >= 1) ...[
            const SizedBox(width: 14),
            _MilestoneHint(
              milestone: milestone!,
              remaining: remaining,
              palette: palette,
            ),
          ],
        ],
      ),
    );
  }

  static String _statusLine(StreakSummary summary) {
    if (summary.isEmpty) {
      return '完成一次训练，开启你的护眼连续记录。';
    }
    if (summary.completedToday) {
      return summary.currentStreak >= 2
          ? '今天已经休息过了，继续保持这个节奏。'
          : '今天完成了第一次，明天接着来。';
    }
    if (summary.currentStreak >= 1) {
      return '今天还没休息，完成一次就能续上连续记录。';
    }
    return '连续记录中断了，完成一次就能重新开始。';
  }
}

/// The "next milestone" nudge on the right of the streak banner.
class _MilestoneHint extends StatelessWidget {
  const _MilestoneHint({
    required this.milestone,
    required this.remaining,
    required this.palette,
  });

  final int milestone;
  final int remaining;
  final CvPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: palette.glass.withValues(alpha: 0.4),
        border: Border.all(color: palette.glassBorder.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('下一个里程碑',
              style: TextStyle(fontSize: 11, color: palette.faint)),
          const SizedBox(height: 3),
          Text('$milestone 天',
              style: TextStyle(
                  fontSize: 17,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: palette.accent)),
          Text('再来 $remaining 天',
              style: TextStyle(fontSize: 11.5, color: palette.muted)),
        ],
      ),
    );
  }
}

class _DailyChart extends StatelessWidget {
  const _DailyChart({
    required this.days,
    required this.completions,
    required this.now,
    required this.palette,
    required this.semanticsLabelBuilder,
  });

  final List<DateTime> days;
  final List<UsageEvent> completions;
  final DateTime now;
  final CvPalette palette;
  final String Function(List<DateTime> days, List<int> counts)
      semanticsLabelBuilder;

  @override
  Widget build(BuildContext context) {
    final counts = [
      for (final day in days)
        completions
            .where((event) =>
                event.completedAt.year == day.year &&
                event.completedAt.month == day.month &&
                event.completedAt.day == day.day)
            .length,
    ];
    final maxCount = counts.fold(1, (a, b) => a > b ? a : b);
    final first = days.first;
    final last = days.last;
    final coveredRange = first == last
        ? '${first.month}/${first.day}'
        : '${first.month}/${first.day} – ${last.month}/${last.day}';
    final today = now;
    final compact = days.length > 10;

    final columns = <Widget>[
      for (var i = 0; i < days.length; i++)
        _ChartBar(
          day: days[i],
          count: counts[i],
          maxCount: maxCount,
          palette: palette,
          compact: compact,
          isToday: days[i].year == today.year &&
              days[i].month == today.month &&
              days[i].day == today.day,
        ),
    ];

    return _Panel(
      palette: palette,
      child: Semantics(
        container: true,
        label: semanticsLabelBuilder(days, counts),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              CvIconBadge(icon: Icons.bar_chart_rounded, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text('每日完成记录（$coveredRange）',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600,
                        color: palette.ink)),
              ),
              CvTag(
                label: '每日次数',
                color: palette.faint,
                border: palette.glassBorder.withValues(alpha: 0.12),
                background: palette.glass.withValues(alpha: 0.35),
              ),
            ]),
            const SizedBox(height: 18),
            SizedBox(
              height: 176,
              child: compact
                  ? SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final column in columns)
                            SizedBox(width: 46, child: column),
                        ],
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final column in columns)
                          Expanded(child: column),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartBar extends StatelessWidget {
  const _ChartBar({
    required this.day,
    required this.count,
    required this.maxCount,
    required this.palette,
    required this.compact,
    required this.isToday,
  });

  final DateTime day;
  final int count;
  final int maxCount;
  final CvPalette palette;
  final bool compact;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final barHeight = count == 0 ? 6.0 : 14 + 96 * (count / maxCount);
    final active = count > 0;
    final barWidth = compact ? 12.0 : 22.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('$count 次',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: active ? palette.muted : palette.faint.withValues(alpha: 0.65),
            )),
        const SizedBox(height: 6),
        Container(
          width: barWidth,
          height: barHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(barWidth / 2),
            gradient: active
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isToday
                        ? [palette.accent, palette.accentAlt]
                        : [
                            palette.accent.withValues(alpha: 0.72),
                            palette.accentAlt.withValues(alpha: 0.5),
                          ],
                  )
                : null,
            color: active ? null : palette.surfaceAlt.withValues(alpha: 0.7),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: palette.accent.withValues(alpha: 0.26),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 8),
        Text('${day.month}/${day.day}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
              color: isToday ? palette.accent : palette.muted,
            )),
      ],
    );
  }
}

/// Completed sessions per protocol, with interrupted sessions shown
/// separately and never merged into the completed counts. The event store
/// does not attribute interrupted sessions to a protocol, so they are
/// reported as a period total only.
class _ProtocolBreakdown extends StatelessWidget {
  const _ProtocolBreakdown({
    required this.completions,
    required this.interruptedCount,
    required this.palette,
    required this.protocolName,
    required this.formatSeconds,
  });

  final List<UsageEvent> completions;
  final int interruptedCount;
  final CvPalette palette;
  final String Function(UsageEventType type) protocolName;
  final String Function(int seconds) formatSeconds;

  @override
  Widget build(BuildContext context) {
    final byType = <UsageEventType, List<UsageEvent>>{};
    for (final event in completions) {
      byType.putIfAbsent(event.type, () => []).add(event);
    }

    return _Panel(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CvIconBadge(icon: Icons.donut_small_outlined, size: 28),
            const SizedBox(width: 10),
            Text('按方案查看',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600,
                    color: palette.ink)),
          ]),
          const SizedBox(height: 14),
          for (final type in byType.keys)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: palette.glass.withValues(alpha: 0.36),
                  border: Border.all(
                    color: palette.glassBorder.withValues(alpha: 0.09),
                  ),
                ),
                child: Row(
                  children: [
                    CvIconBadge(
                      icon: type == UsageEventType.blinkTrainingCompleted
                          ? Icons.visibility_outlined
                          : Icons.landscape_outlined,
                      size: 30,
                      color: type == UsageEventType.blinkTrainingCompleted
                          ? palette.accentAlt
                          : palette.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(protocolName(type),
                          style: TextStyle(
                              fontSize: 14, color: palette.ink)),
                    ),
                    Text(
                      '已完成 ${byType[type]!.length} 次 · '
                      '累计 ${formatSeconds(byType[type]!.fold(0, (sum, event) => sum + event.durationSeconds))}',
                      style: TextStyle(fontSize: 13, color: palette.muted),
                    ),
                  ],
                ),
              ),
            ),
          if (interruptedCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: palette.warning.withValues(alpha: 0.07),
                  border: Border.all(
                    color: palette.warning.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  children: [
                    CvIconBadge(
                      icon: Icons.pause_circle_outline_rounded,
                      size: 30,
                      color: palette.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('中断或提前结束',
                          style: TextStyle(
                              fontSize: 14, color: palette.ink)),
                    ),
                    Text('$interruptedCount 次（未完成，不计入完成记录）',
                        style: TextStyle(fontSize: 13, color: palette.muted)),
                  ],
                ),
              ),
            ),
          Text('未完成的会话不会计入完成记录；这里没有视力或眼部健康的评估。',
              style: TextStyle(fontSize: 12, color: palette.faint)),
        ],
      ),
    );
  }
}

class _RecentSessions extends StatelessWidget {
  const _RecentSessions({
    required this.completions,
    required this.palette,
    required this.protocolName,
    required this.formatSeconds,
    required this.formatTime,
  });

  final List<UsageEvent> completions;
  final CvPalette palette;
  final String Function(UsageEventType type) protocolName;
  final String Function(int seconds) formatSeconds;
  final String Function(DateTime time) formatTime;

  @override
  Widget build(BuildContext context) {
    final recent = [...completions]
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));

    return _Panel(
      palette: palette,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CvIconBadge(icon: Icons.history_rounded, size: 28),
            const SizedBox(width: 10),
            Text('最近的会话',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600,
                    color: palette.ink)),
          ]),
          const SizedBox(height: 10),
          for (final event in recent)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: palette.glass.withValues(alpha: 0.32),
                  border: Border.all(
                    color: palette.glassBorder.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  children: [
                    CvIconBadge(
                      icon: event.type == UsageEventType.blinkTrainingCompleted
                          ? Icons.visibility_outlined
                          : Icons.landscape_outlined,
                      size: 30,
                      color: event.type == UsageEventType.blinkTrainingCompleted
                          ? palette.accentAlt
                          : palette.accent,
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 104,
                      child: Text(formatTime(event.completedAt),
                          style: TextStyle(fontSize: 12.5, color: palette.faint)),
                    ),
                    Expanded(
                      child: Text(protocolName(event.type),
                          style: TextStyle(
                              fontSize: 14, color: palette.ink)),
                    ),
                    Text(
                      '${formatSeconds(event.durationSeconds)} · 已完成',
                      style: TextStyle(fontSize: 12.5, color: palette.success),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
