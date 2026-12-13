/// Scenario copy: one present-tense "moment" for the home stage, derived from
/// the clock and the guidance decision, so the app speaks to the user's
/// situation instead of listing features. Copy only — it never claims an
/// inferred eye state or a clinical measurement.
enum ScenarioPeriod { dawn, morning, afternoon, dusk, night }

class Scenario {
  const Scenario({
    required this.period,
    required this.headline,
    required this.narrative,
    required this.masterLines,
  });

  final ScenarioPeriod period;

  /// One line that names the moment the user is in.
  final String headline;

  /// Second-person narration that sets the scene for the next step.
  final String narrative;

  /// What the guide "says" in the stage; cycled one line at a time.
  final List<String> masterLines;
}

class ScenarioEngine {
  const ScenarioEngine();

  static ScenarioPeriod periodOf(DateTime now) {
    final hour = now.hour;
    if (hour >= 5 && hour < 9) return ScenarioPeriod.dawn;
    if (hour >= 9 && hour < 12) return ScenarioPeriod.morning;
    if (hour >= 12 && hour < 18) return ScenarioPeriod.afternoon;
    if (hour >= 18 && hour < 21) return ScenarioPeriod.dusk;
    return ScenarioPeriod.night;
  }

  static String periodLabel(ScenarioPeriod period) => switch (period) {
        ScenarioPeriod.dawn => '清晨',
        ScenarioPeriod.morning => '上午',
        ScenarioPeriod.afternoon => '午后',
        ScenarioPeriod.dusk => '黄昏',
        ScenarioPeriod.night => '夜里',
      };

  static String weekdayLabel(DateTime now) =>
      const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][now.weekday - 1];

  static String clockLabel(DateTime now) =>
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

  /// Stage eyebrow: `此刻 · 周五 · 15:42 · 午后`.
  static String eyebrow(DateTime now) =>
      '此刻 · ${weekdayLabel(now)} · ${clockLabel(now)} · ${periodLabel(periodOf(now))}';

  /// A break is due: the scene leans toward rest.
  Scenario due({required DateTime now, Duration? continuousUse}) {
    final period = periodOf(now);
    final (headline, narrative, master) = switch (period) {
      ScenarioPeriod.dawn => (
          '清晨的光刚好，先把视线放远',
          '一天刚开始，眼睛已经陪你在屏幕前忙了一阵。趁光线还柔和，抬头看看窗外最远的地方。',
          ['别急着关掉手上的事。', '抬头，看向清晨里最远的那一点。', '我陪你，一分钟就好。'],
        ),
      ScenarioPeriod.morning => (
          '上午过半，让视线离开屏幕一会儿',
          '视线在近处打了太久的转。窗外的光正亮，看向最远的那栋楼，让眼睛松下来。',
          ['先把目光从屏幕上抬起来。', '看向窗外最远的地方，停一停。', '我陪你，一分钟就好。'],
        ),
      ScenarioPeriod.afternoon => (
          '午后，眼睛也需要一次远行',
          '屏幕把你的视线拴在近处很久了。起身，或者只是抬头，让目光走到最远的地方。',
          ['先停一下，不用关掉手上的事。', '慢慢抬头，看向窗外最远的那一点。', '我陪你，一分钟就好。'],
        ),
      ScenarioPeriod.dusk => (
          '天色暗下来之前，先歇一歇眼睛',
          '窗外的光正在变暗，屏幕显得越来越亮。让视线离开屏幕一分钟，再回来也不迟。',
          ['把目光从屏幕上移开。', '看看窗外渐渐暗下来的天。', '一分钟，我陪着你。'],
        ),
      ScenarioPeriod.night => (
          '夜深了，屏幕还亮着',
          '夜色里，屏幕是眼前最亮的东西。把目光交给更远、更暗的地方，让眼睛缓一缓。',
          ['夜里的屏幕格外亮。', '看向房间里最暗、最远的地方。', '一分钟，我陪着你。'],
        ),
    };
    return Scenario(
      period: period,
      headline: headline,
      narrative: _withMeasuredUse(narrative, continuousUse),
      masterLines: master,
    );
  }

  /// Nothing is due: the scene stays calm and keeps the user in their work.
  Scenario resting({required DateTime now}) {
    final period = periodOf(now);
    final (narrative, master) = switch (period) {
      ScenarioPeriod.dawn => (
          '新的一天刚开始。继续你手上的事，到点我会再唤你。',
          ['现在不需要做什么。', '偶尔眨眨眼，让视线在房间里走一走。', '到点我会再唤你。'],
        ),
      ScenarioPeriod.morning => (
          '你正专注在手上的事。偶尔眨眨眼，让视线离开屏幕一小会儿。',
          ['现在不需要做什么。', '偶尔眨眨眼，让视线离开屏幕一小会儿。', '到点我会再唤你。'],
        ),
      ScenarioPeriod.afternoon => (
          '此刻不急。眼睛需要的时候，我会轻声提醒你。',
          ['现在不需要做什么。', '喝口水，顺手把视线挪到窗外一秒。', '到点我会再唤你。'],
        ),
      ScenarioPeriod.dusk => (
          '天色在变。继续你手上的事，到点我会再唤你。',
          ['现在不需要做什么。', '天色暗下来，把屏幕亮度也调低一点。', '到点我会再唤你。'],
        ),
      ScenarioPeriod.night => (
          '夜深了，记得给自己留一点离开屏幕的时间。',
          ['现在不需要做什么。', '夜深了，让视线多离开屏幕一会儿。', '到点我会再唤你。'],
        ),
    };
    return Scenario(
      period: period,
      headline: '现在没有需要提醒的事。',
      narrative: narrative,
      masterLines: master,
    );
  }

  static String _withMeasuredUse(String base, Duration? continuousUse) {
    if (continuousUse == null || continuousUse.inMinutes < 1) return base;
    return '你已经连续在屏幕前 ${continuousUse.inMinutes} 分钟了。$base';
  }
}
