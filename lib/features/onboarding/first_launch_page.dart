import 'package:material_ui/material_ui.dart';

import '../../core/content/routine_catalog.dart';
import '../../core/models/clear_view_settings.dart';
import '../../core/services/eye_care_guide.dart';
import '../../ui/theme.dart';
import '../../ui/visuals.dart';

/// First-launch flow (ux-guide §4.6): three lightweight steps, skippable,
/// designed to be finished in under a minute.
///
/// The page owns only the presentation and the step order; persistence and
/// navigation stay with the shell, which decides what "skip" and "start the
/// routine" mean for the rest of the app.
class FirstLaunchPage extends StatefulWidget {
  const FirstLaunchPage({
    super.key,
    required this.reminderStyle,
    required this.onReminderStyleChanged,
    required this.onSkip,
    required this.onOpenSettings,
    required this.onStartRoutine,
  });

  /// The currently stored reminder style; the sensible default is
  /// pre-selected so the first launch never starts from an empty choice.
  final ReminderStyle reminderStyle;

  final ValueChanged<ReminderStyle> onReminderStyleChanged;

  /// Leaves the flow without starting anything.
  final VoidCallback onSkip;

  /// Leaves the flow and opens the settings page.
  final VoidCallback onOpenSettings;

  /// Leaves the flow and starts the first guided routine.
  final VoidCallback onStartRoutine;

  @override
  State<FirstLaunchPage> createState() => _FirstLaunchPageState();
}

class _FirstLaunchPageState extends State<FirstLaunchPage> {
  static const _stepCount = 3;

  int _step = 0;

  void _next() => setState(() => _step = (_step + 1).clamp(0, _stepCount - 1));

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      body: CvBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 980;
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight:
                        (constraints.maxHeight - 64).clamp(0, double.infinity),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1020),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  width: 392,
                                  child: _BrandPanel(),
                                ),
                                const SizedBox(width: 24),
                                Expanded(child: _buildCard(palette)),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const _CompactBrand(),
                                const SizedBox(height: 20),
                                _buildCard(palette),
                              ],
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCard(CvPalette palette) {
    return CvGlass(
      padding: const EdgeInsets.all(28),
      radius: 26,
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Header(
            step: _step + 1,
            total: _stepCount,
            palette: palette,
            onSkip: widget.onSkip,
          ),
          const SizedBox(height: 12),
          CvProgressBar(value: (_step + 1) / _stepCount, height: 4),
          const SizedBox(height: 26),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: KeyedSubtree(
              key: ValueKey<int>(_step),
              child: _buildStep(palette),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(CvPalette palette) => switch (_step) {
        0 => _WelcomeStep(
            palette: palette,
            onStart: _next,
            onOpenSettings: widget.onOpenSettings,
          ),
        1 => _ReminderStyleStep(
            palette: palette,
            selected: widget.reminderStyle,
            onSelected: widget.onReminderStyleChanged,
            onContinue: _next,
          ),
        _ => _FirstRoutineStep(
            palette: palette,
            onStart: widget.onStartRoutine,
          ),
      };
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return CvGlass(
      padding: EdgeInsets.zero,
      radius: 26,
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          CvScenic(
            height: 288,
            showOrb: true,
            borderRadius: 0,
            variant: 0,
            topLeft: const CvTag(
              label: 'ClearView',
              icon: Icons.visibility_rounded,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const CvEyeMark(size: 40),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ClearView',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                              color: palette.ink)),
                      const SizedBox(height: 2),
                      Text('专注片刻 · 看见更远',
                          style: TextStyle(
                              fontSize: 12, color: palette.accent)),
                    ],
                  ),
                ]),
                const SizedBox(height: 18),
                Text('把短暂休息，放进每天的节奏里。',
                    style: TextStyle(
                        fontSize: 20,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: palette.ink)),
                const SizedBox(height: 8),
                Text(
                  '不评估视力，不记录屏幕内容，只是陪你停下来，让眼睛歇一会儿。',
                  style: TextStyle(
                      fontSize: 13.5, height: 1.6, color: palette.muted),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [
                    CvTag(label: '本地优先', icon: Icons.lock_outline_rounded),
                    CvTag(label: '随时可清除', icon: Icons.delete_outline_rounded),
                    CvTag(label: '无需账号', icon: Icons.person_off_outlined),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactBrand extends StatelessWidget {
  const _CompactBrand();

  @override
  Widget build(BuildContext context) {
    final palette = CvPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const CvEyeMark(size: 34),
        const SizedBox(width: 10),
        Text('ClearView',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.ink)),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.step,
    required this.total,
    required this.palette,
    required this.onSkip,
  });

  final int step;
  final int total;
  final CvPalette palette;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: palette.accent.withValues(alpha: 0.1),
              border: Border.all(
                color: palette.accent.withValues(alpha: 0.24),
              ),
            ),
            child: Text(
              '第 $step 步 · 共 $total 步',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.3,
                fontWeight: FontWeight.w500,
                color: palette.accent,
              ),
            ),
          ),
          const Spacer(),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: palette.muted,
              minimumSize: const Size(0, CvTokens.controlMinHeight),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: onSkip,
            child: const Text('跳过'),
          ),
        ],
      );
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({
    required this.palette,
    required this.onStart,
    required this.onOpenSettings,
  });

  final CvPalette palette;
  final VoidCallback onStart;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '欢迎使用 ClearView',
            style: TextStyle(
              fontSize: 30,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'ClearView 会在你用眼过久时提醒你，并带你完成一次短暂的休息。'
            '所有记录只保存在这台电脑上，随时可以清除。',
            style: TextStyle(
                fontSize: 14.5, height: 1.6, color: palette.muted),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: _HintChip(
                  icon: Icons.notifications_none_rounded,
                  label: '轻提醒',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HintChip(
                  icon: Icons.self_improvement_rounded,
                  label: '短休息',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HintChip(
                  icon: Icons.lock_outline_rounded,
                  label: '仅本机',
                  palette: palette,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          CvPrimaryButton(
            label: '开始第一次引导',
            icon: Icons.arrow_forward_rounded,
            minWidth: 220,
            onPressed: onStart,
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: palette.muted,
              minimumSize: const Size(0, CvTokens.controlMinHeight),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: onOpenSettings,
            icon: const Icon(Icons.tune_rounded, size: 17),
            label: const Text('先看看设置'),
          ),
        ],
      );
}

class _HintChip extends StatelessWidget {
  const _HintChip({
    required this.icon,
    required this.label,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final CvPalette palette;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: palette.glass.withValues(alpha: 0.45),
          border: Border.all(
            color: palette.glassBorder.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: palette.accent),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: palette.muted)),
          ],
        ),
      );
}

class _ReminderStyleStep extends StatelessWidget {
  const _ReminderStyleStep({
    required this.palette,
    required this.selected,
    required this.onSelected,
    required this.onContinue,
  });

  final CvPalette palette;
  final ReminderStyle selected;
  final ValueChanged<ReminderStyle> onSelected;
  final VoidCallback onContinue;

  static const _options = [
    (
      ReminderStyle.gentle,
      '柔和',
      '用温和的措辞提醒你，不打断当前的工作。',
      Icons.spa_outlined,
    ),
    (
      ReminderStyle.standard,
      '标准',
      '更直接地提醒你该休息了。',
      Icons.notifications_active_outlined,
    ),
    (
      ReminderStyle.silent,
      '仅记录',
      '不主动提醒，只记录你完成的引导。',
      Icons.history_toggle_off_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择提醒方式',
            style: TextStyle(
              fontSize: 30,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '只选一个就好，之后随时可以在设置里更改。',
            style: TextStyle(
                fontSize: 14.5, height: 1.5, color: palette.muted),
          ),
          const SizedBox(height: 20),
          for (final (style, title, description, icon) in _options) ...[
            _OptionRow(
              title: title,
              description: description,
              icon: icon,
              selected: style == selected,
              palette: palette,
              onTap: () => onSelected(style),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 14),
          CvPrimaryButton(
            label: '继续',
            icon: Icons.arrow_forward_rounded,
            minWidth: 150,
            onPressed: onContinue,
          ),
        ],
      );
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool selected;
  final CvPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '$title，$description',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: selected
                ? palette.accent.withValues(alpha: 0.11)
                : palette.glass.withValues(alpha: 0.5),
            border: Border.all(
              color: selected
                  ? palette.accent.withValues(alpha: 0.72)
                  : palette.glassBorder.withValues(alpha: 0.14),
              width: selected ? 1.4 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: palette.accent.withValues(alpha: 0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(
                  children: [
                    CvIconBadge(
                      icon: icon,
                      size: 36,
                      color: selected ? palette.accent : palette.muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            description,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // The check glyph carries the selection, so the state never
                    // depends on color alone.
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 21,
                      color: selected ? palette.accent : palette.faint,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _FirstRoutineStep extends StatelessWidget {
  const _FirstRoutineStep({required this.palette, required this.onStart});

  final CvPalette palette;
  final VoidCallback onStart;

  static IconData _iconFor(GuideStepType type) => switch (type) {
        GuideStepType.lookFar => Icons.landscape_outlined,
        GuideStepType.slowBlink => Icons.visibility_outlined,
        GuideStepType.closeEyes => Icons.bedtime_outlined,
        GuideStepType.posture => Icons.accessibility_new_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final routine = breakRoutine;
    final minutes = (routine.totalDuration.inSeconds / 60).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '先来一次${routine.name}',
          style: TextStyle(
            fontSize: 30,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '大约 $minutes 分钟。${routine.purpose}',
          style: TextStyle(
              fontSize: 14.5, height: 1.5, color: palette.muted),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CvTag(
              label: '约 $minutes 分钟',
              icon: Icons.schedule_rounded,
              color: palette.accent,
            ),
            CvTag(
              label: '${routine.steps.length} 个步骤',
              icon: Icons.format_list_numbered_rounded,
              color: palette.accentAlt,
            ),
            CvTag(
              label: '可随时结束',
              icon: Icons.stop_circle_outlined,
              color: palette.muted,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: palette.glass.withValues(alpha: 0.42),
            border: Border.all(
              color: palette.glassBorder.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < routine.steps.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                      bottom: i == routine.steps.length - 1 ? 0 : 10),
                  child: Row(
                    children: [
                      CvIconBadge(
                        icon: _iconFor(routine.steps[i].type),
                        size: 30,
                        color: i == 0 ? palette.accent : palette.accentAlt,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          routine.steps[i].title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      Text(
                        '${routine.steps[i].duration.inSeconds} 秒',
                        style: TextStyle(fontSize: 12, color: palette.faint),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.verified_outlined,
                size: 14, color: palette.faint.withValues(alpha: 0.9)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '内容来源：ClearView 通用护眼习惯指南 · 已审阅 v${routine.provenance.contentVersion}',
                style: TextStyle(
                    fontSize: 11, height: 1.5, color: palette.faint),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        CvPrimaryButton(
          label: '开始',
          icon: Icons.play_arrow_rounded,
          minWidth: 150,
          onPressed: onStart,
        ),
      ],
    );
  }
}
