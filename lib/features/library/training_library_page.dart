import 'package:material_ui/material_ui.dart';

import '../../core/content/routine_catalog.dart';
import '../../core/models/usage_event.dart';
import '../../ui/theme.dart';
import '../../ui/visuals.dart';

/// UX-04 Training Library (visual-design-spec §5): filterable course grid
/// over the real catalog only, with a detail view that shows steps, safety
/// notes and provenance before any start action. T3/clinical protocols are
/// never listed; a non-interactive note explains why.
class TrainingLibraryPage extends StatefulWidget {
  const TrainingLibraryPage({
    super.key,
    required this.onOpenRoutine,
    required this.onOpenScenarios,
  });

  /// Called when the user starts a routine from its detail view; the page
  /// never starts a routine without showing the detail summary first.
  final ValueChanged<GuideRoutine> onOpenRoutine;

  /// Called for the immersive-scenarios entry. Scenarios are hosted outside
  /// the library, so they arrive as an entry card rather than a routine.
  final VoidCallback onOpenScenarios;

  @override
  State<TrainingLibraryPage> createState() => _TrainingLibraryPageState();
}

enum _TierFilter { any, t1, t2, t3 }

enum _ObjectiveFilter { any, rest, blink, scenario }

enum _DurationFilter { any, short, long }

class _CourseEntry {
  const _CourseEntry({
    required this.title,
    required this.tier,
    required this.objective,
    required this.objectiveText,
    required this.durationLabel,
    required this.durationMinutes,
    required this.environment,
    required this.reviewLabel,
    this.routine,
  });

  final String title;
  final String tier;
  final _ObjectiveFilter objective;
  final String objectiveText;

  /// Product default estimate, never a prescription; 0 means open length.
  final String durationLabel;
  final int durationMinutes;
  final String environment;
  final String reviewLabel;

  /// Null for the scenarios entry, which is not a GuideRoutine.
  final GuideRoutine? routine;

  bool get isScenario => routine == null;
}

class _TrainingLibraryPageState extends State<TrainingLibraryPage> {
  _TierFilter _tier = _TierFilter.any;
  _ObjectiveFilter _objective = _ObjectiveFilter.any;
  _DurationFilter _duration = _DurationFilter.any;

  static String _tierLabel(_TierFilter filter) => switch (filter) {
        _TierFilter.any => '全部层级',
        _TierFilter.t1 => 'T1',
        _TierFilter.t2 => 'T2',
        _TierFilter.t3 => 'T3',
      };

  static String _objectiveLabel(_ObjectiveFilter filter) => switch (filter) {
        _ObjectiveFilter.any => '全部目标',
        _ObjectiveFilter.rest => '休息放松',
        _ObjectiveFilter.blink => '眨眼练习',
        _ObjectiveFilter.scenario => '场景放松',
      };

  static String _durationLabel(_DurationFilter filter) => switch (filter) {
        _DurationFilter.any => '全部时长',
        _DurationFilter.short => '5 分钟以内',
        _DurationFilter.long => '5 分钟以上',
      };

  static String _reviewLabel(RoutineProvenance provenance) =>
      switch (provenance.reviewStatus) {
        ContentReviewStatus.approved => '已通过内容与无障碍评审',
        ContentReviewStatus.inReview => '内容评审进行中',
        ContentReviewStatus.draft => '内容准备中',
      };

  /// Only real catalog content; the scenarios entry is a pointer to a surface
  /// hosted elsewhere, so it carries no fabricated provenance of its own.
  static List<_CourseEntry> _catalogEntries() {
    final entries = <_CourseEntry>[];
    for (final routine in shippedRoutines) {
      final minutes = routine.totalDuration.inMinutes;
      entries.add(_CourseEntry(
        title: routine.name,
        tier: 'T1',
        objective: routine.eventType == UsageEventType.blinkTrainingCompleted
            ? _ObjectiveFilter.blink
            : _ObjectiveFilter.rest,
        objectiveText: routine.purpose,
        durationLabel: minutes >= 1 ? '约 $minutes 分钟' : '按步骤完成',
        durationMinutes: minutes,
        environment: routine.eventType == UsageEventType.breakCompleted
            ? '需要屏幕以外的真实远处目标，例如窗外或房间最远处。'
            : '屏幕引导即可，建议在安静、光线舒适的环境中进行。',
        reviewLabel: _reviewLabel(routine.provenance),
        routine: routine,
      ));
    }
    entries.add(const _CourseEntry(
      title: '沉浸场景',
      tier: 'T1',
      objective: _ObjectiveFilter.scenario,
      objectiveText: '在安静的屏幕场景里休息片刻，按自己的节奏离开文字与窗口。',
      durationLabel: '可选时长',
      durationMinutes: 0,
      environment: '屏幕场景，建议在安静、光线舒适的环境中使用。',
      reviewLabel: '随 ClearView 提供',
    ));
    return entries;
  }

  bool _matches(_CourseEntry entry) {
    if (_tier != _TierFilter.any && entry.tier != _tierLabel(_tier)) {
      return false;
    }
    if (_objective != _ObjectiveFilter.any && entry.objective != _objective) {
      return false;
    }
    if (_duration == _DurationFilter.short && entry.durationMinutes > 5) {
      return false;
    }
    if (_duration == _DurationFilter.long && entry.durationMinutes <= 5) {
      return false;
    }
    return true;
  }

  void _resetFilters() {
    setState(() {
      _tier = _TierFilter.any;
      _objective = _ObjectiveFilter.any;
      _duration = _DurationFilter.any;
    });
  }

  void _showDetail(_CourseEntry entry) {
    final routine = entry.routine;
    if (routine == null) {
      widget.onOpenScenarios();
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => _RoutineDetailDialog(
        entry: entry,
        onStart: () {
          Navigator.of(context).pop();
          widget.onOpenRoutine(routine);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final visible =
        _catalogEntries().where(_matches).toList(growable: false);

    final filters = _FilterRow(
      palette: palette,
      tier: _tier,
      objective: _objective,
      duration: _duration,
      onTierChanged: (value) => setState(() => _tier = value),
      onObjectiveChanged: (value) => setState(() => _objective = value),
      onDurationChanged: (value) => setState(() => _duration = value),
    );

    final results = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          CvTag(
            label: '${visible.length} 个课程',
            icon: Icons.grid_view_rounded,
            color: palette.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text('按层级、目标与时长筛选',
                style: TextStyle(fontSize: 12, color: palette.faint)),
          ),
        ]),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          _EmptyFilterState(palette: palette, onReset: _resetFilters)
        else
          _CourseGrid(
            entries: visible,
            palette: palette,
            onOpen: _showDetail,
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('训练库',
                    style: TextStyle(
                        fontSize: 24,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: palette.ink)),
                const SizedBox(height: 6),
                Text('先了解每个课程的目标、环境和安全说明，再按自己的节奏开始。',
                    style: TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: palette.muted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          CvTag(
            label: '已审阅内容',
            icon: Icons.verified_outlined,
            color: palette.success,
          ),
        ]),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, constraints) {
          if (constraints.maxWidth < 900) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                filters,
                const SizedBox(height: 16),
                results,
                const SizedBox(height: 16),
                _LockedTierNote(palette: palette),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 232, child: filters),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    results,
                    const SizedBox(height: 16),
                    _LockedTierNote(palette: palette),
                  ],
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.palette,
    required this.tier,
    required this.objective,
    required this.duration,
    required this.onTierChanged,
    required this.onObjectiveChanged,
    required this.onDurationChanged,
  });

  final CvPalette palette;
  final _TierFilter tier;
  final _ObjectiveFilter objective;
  final _DurationFilter duration;
  final ValueChanged<_TierFilter> onTierChanged;
  final ValueChanged<_ObjectiveFilter> onObjectiveChanged;
  final ValueChanged<_DurationFilter> onDurationChanged;

  Widget _group(String label, IconData icon, List<Widget> chips) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 14, color: palette.faint),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.muted,
                )),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
      );

  ChoiceChip _chip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) =>
      ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.compact,
        showCheckmark: false,
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? palette.onAccent : palette.muted,
        ),
        selectedColor: palette.accent,
        backgroundColor: palette.glass.withValues(alpha: 0.42),
        side: BorderSide(
          color: selected
              ? palette.accent
              : palette.glassBorder.withValues(alpha: 0.14),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return CvGlass(
      padding: const EdgeInsets.all(16),
      radius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CvIconBadge(icon: Icons.tune_rounded, size: 28),
            const SizedBox(width: 8),
            Text('筛选课程',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                )),
          ]),
          const SizedBox(height: 14),
          _group(
            '层级',
            Icons.layers_outlined,
            [
              for (final value in _TierFilter.values)
                _chip(
                  label: _TrainingLibraryPageState._tierLabel(value),
                  selected: tier == value,
                  onSelected: () => onTierChanged(value),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(
              height: 1,
              color: palette.glassBorder.withValues(alpha: 0.10),
            ),
          ),
          _group(
            '目标',
            Icons.flag_outlined,
            [
              for (final value in _ObjectiveFilter.values)
                _chip(
                  label: _TrainingLibraryPageState._objectiveLabel(value),
                  selected: objective == value,
                  onSelected: () => onObjectiveChanged(value),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(
              height: 1,
              color: palette.glassBorder.withValues(alpha: 0.10),
            ),
          ),
          _group(
            '时长',
            Icons.schedule_outlined,
            [
              for (final value in _DurationFilter.values)
                _chip(
                  label: _TrainingLibraryPageState._durationLabel(value),
                  selected: duration == value,
                  onSelected: () => onDurationChanged(value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CourseGrid extends StatelessWidget {
  const _CourseGrid({
    required this.entries,
    required this.palette,
    required this.onOpen,
  });

  final List<_CourseEntry> entries;
  final CvPalette palette;
  final ValueChanged<_CourseEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth > 900
          ? 3
          : constraints.maxWidth > 560
              ? 2
              : 1;
      final rows = <List<_CourseEntry>>[];
      for (var i = 0; i < entries.length; i += columns) {
        rows.add(entries.sublist(i, (i + columns).clamp(0, entries.length)));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final entry in row)
                    Expanded(
                      child: _CourseCard(
                        entry: entry,
                        palette: palette,
                        onOpen: () => onOpen(entry),
                      ),
                    ),
                  // Keep card widths equal when the last row is not full.
                  for (var i = row.length; i < columns; i++)
                    const Expanded(child: SizedBox()),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      );
    });
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.entry,
    required this.palette,
    required this.onOpen,
  });

  final _CourseEntry entry;
  final CvPalette palette;
  final VoidCallback onOpen;

  int get _variant {
    if (entry.isScenario) return 3;
    return switch (entry.objective) {
      _ObjectiveFilter.blink => 1,
      _ObjectiveFilter.rest => 0,
      _ => 2,
    };
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onOpen,
        child: CvGlass(
          padding: EdgeInsets.zero,
          radius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CvScenic(
                variant: _variant,
                height: 112,
                borderRadius: 0,
                showOrb: !entry.isScenario,
                topLeft: CvTag(
                  label: entry.tier,
                  color: palette.accent,
                  background: palette.sceneTop.withValues(alpha: 0.55),
                  border: palette.accent.withValues(alpha: 0.40),
                ),
                bottomLeft: CvTag(
                  label: entry.durationLabel,
                  icon: Icons.schedule_rounded,
                  color: palette.ink,
                  background: palette.sceneTop.withValues(alpha: 0.5),
                  border: palette.glassBorder.withValues(alpha: 0.22),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title,
                        style: TextStyle(
                            fontSize: 16,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: palette.ink)),
                    const SizedBox(height: 6),
                    Text(entry.objectiveText,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5,
                            height: 1.55,
                            color: palette.muted)),
                    const SizedBox(height: 10),
                    _MetaLine(
                        icon: Icons.landscape_outlined,
                        text: entry.environment,
                        palette: palette),
                    const SizedBox(height: 5),
                    _MetaLine(
                        icon: Icons.verified_outlined,
                        text: entry.reviewLabel,
                        palette: palette),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.ink,
                        side: BorderSide(
                          color: palette.glassBorder.withValues(alpha: 0.22),
                        ),
                        minimumSize:
                            const Size(double.infinity, CvTokens.controlMinHeight),
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(CvTokens.radiusControl)),
                      ),
                      onPressed: onOpen,
                      child: Text(entry.isScenario ? '打开场景' : '查看课程'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.icon,
    required this.text,
    required this.palette,
  });

  final IconData icon;
  final String text;
  final CvPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 13, color: palette.faint),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11.5, height: 16 / 11.5, color: palette.faint)),
        ),
      ],
    );
  }
}

class _EmptyFilterState extends StatelessWidget {
  const _EmptyFilterState({required this.palette, required this.onReset});

  final CvPalette palette;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return CvGlass(
      padding: const EdgeInsets.all(CvTokens.paddingPanel),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CvIconBadge(icon: Icons.search_off_rounded, size: 40, color: palette.warning),
          const SizedBox(height: 12),
          Text('没有符合筛选条件的课程。',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600,
                  color: palette.ink)),
          const SizedBox(height: 4),
          Text('可以调整筛选条件，或恢复为全部课程。',
              style: TextStyle(fontSize: 14, color: palette.muted)),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.ink,
              side: BorderSide(
                color: palette.glassBorder.withValues(alpha: 0.22),
              ),
              minimumSize: const Size(0, CvTokens.controlMinHeight),
              shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(CvTokens.radiusControl)),
            ),
            onPressed: onReset,
            child: const Text('重置筛选'),
          ),
        ],
      ),
    );
  }
}

/// T3 informational state (spec §5): explains the governance boundary without
/// offering any start action. Deliberately not a button and not filterable.
class _LockedTierNote extends StatelessWidget {
  const _LockedTierNote({required this.palette});

  final CvPalette palette;

  @override
  Widget build(BuildContext context) {
    return CvGlass(
      padding: const EdgeInsets.all(16),
      radius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CvIconBadge(icon: Icons.lock_outline, size: 34, color: palette.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('康复训练（T3）需要专业指定',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600,
                        color: palette.ink)),
                const SizedBox(height: 4),
                Text(
                  '专业康复方案需要由合格专业人员评估并指定后才会提供，'
                  '不会出现在公开课程列表中，也不能从这里直接开始。',
                  style: TextStyle(
                      fontSize: 12.5, height: 19 / 12.5, color: palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutineDetailDialog extends StatelessWidget {
  const _RoutineDetailDialog({required this.entry, required this.onStart});

  final _CourseEntry entry;
  final VoidCallback onStart;

  String _formatDate(String iso) {
    final date = DateTime.parse(iso);
    return '${date.year} 年 ${date.month} 月 ${date.day} 日';
  }

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    final routine = entry.routine!;
    final provenance = routine.provenance;

    return AlertDialog(
      title: Text(routine.name,
          style: TextStyle(
              fontSize: 20, fontWeight: FontWeight.w600, color: palette.ink)),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('目标',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600,
                      color: palette.ink)),
              const SizedBox(height: 4),
              Text(routine.purpose,
                  style: TextStyle(
                      fontSize: 14, height: 20 / 14, color: palette.muted)),
              const SizedBox(height: 4),
              Text('适合想要按自己节奏休息的屏幕使用者；儿童使用时建议有成人陪同。',
                  style: TextStyle(
                      fontSize: 13, height: 19 / 13, color: palette.faint)),
              const SizedBox(height: 16),
              Text('你将看到的步骤',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600,
                      color: palette.ink)),
              const SizedBox(height: 8),
              for (var i = 0; i < routine.steps.length; i++) ...[
                Text(
                  '第 ${i + 1} 步 · ${routine.steps[i].title}'
                  ' · ${_stepDuration(routine.steps[i].duration)}',
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600,
                      color: palette.ink),
                ),
                const SizedBox(height: 2),
                Text(routine.steps[i].instruction,
                    style: TextStyle(
                        fontSize: 13, height: 19 / 13, color: palette.muted)),
                const SizedBox(height: 8),
              ],
              Text('以上时长是产品默认值，不是要求，按自己的节奏完成即可。',
                  style: TextStyle(
                      fontSize: 12, height: 17 / 12, color: palette.faint)),
              const SizedBox(height: 16),
              Text('所需环境',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600,
                      color: palette.ink)),
              const SizedBox(height: 4),
              Text(entry.environment,
                  style: TextStyle(
                      fontSize: 13, height: 19 / 13, color: palette.muted)),
              Text('支持键盘操作与屏幕阅读器；如需减少动效，可在系统中开启减少动态效果。',
                  style: TextStyle(
                      fontSize: 13, height: 19 / 13, color: palette.faint)),
              const SizedBox(height: 16),
              Text('安全说明',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600,
                      color: palette.ink)),
              const SizedBox(height: 4),
              Text(
                [
                  if (routine.note != null) routine.note!,
                  '如感到不适，请随时暂停或结束；持续不适请咨询专业人士。',
                ].join(''),
                style: TextStyle(
                    fontSize: 13, height: 19 / 13, color: palette.muted),
              ),
              const SizedBox(height: 16),
              Text('来源与评审',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600,
                      color: palette.ink)),
              const SizedBox(height: 4),
              Text(
                '来源：${provenance.source}\n'
                '内容版本：v${provenance.contentVersion}\n'
                '评审状态：${_TrainingLibraryPageState._reviewLabel(provenance)}'
                '${provenance.contentReviewedAtIso == null ? '' : '\n内容评审日期：${_formatDate(provenance.contentReviewedAtIso!)}'}'
                '${provenance.accessibilityReviewedAtIso == null ? '' : '\n无障碍评审日期：${_formatDate(provenance.accessibilityReviewedAtIso!)}'}',
                style: TextStyle(
                    fontSize: 13, height: 19 / 13, color: palette.muted),
              ),
              const SizedBox(height: 12),
              Text('这是通用视觉舒适练习，不是临床处方，也不替代专业建议。',
                  style: TextStyle(
                      fontSize: 13, height: 19 / 13, color: palette.faint)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: palette.muted,
            minimumSize: const Size(0, CvTokens.controlMinHeight),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: palette.accent,
            foregroundColor: palette.onAccent,
            minimumSize: const Size(0, CvTokens.controlMinHeight),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CvTokens.radiusControl)),
          ),
          onPressed: onStart,
          child: const Text('开始训练'),
        ),
      ],
    );
  }

  String _stepDuration(Duration duration) {
    final seconds = duration.inSeconds;
    if (seconds < 60) return '$seconds 秒';
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return rest == 0 ? '$minutes 分钟' : '$minutes 分 $rest 秒';
  }
}
