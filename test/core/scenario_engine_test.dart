import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/scenario/scenario_engine.dart';

void main() {
  const engine = ScenarioEngine();

  group('ScenarioEngine periods', () {
    test('maps the clock to the period the stage is lit by', () {
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 4, 59)), ScenarioPeriod.night);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 5, 0)), ScenarioPeriod.dawn);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 8, 59)), ScenarioPeriod.dawn);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 9, 0)), ScenarioPeriod.morning);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 11, 59)), ScenarioPeriod.morning);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 12, 0)), ScenarioPeriod.afternoon);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 17, 59)), ScenarioPeriod.afternoon);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 18, 0)), ScenarioPeriod.dusk);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 20, 59)), ScenarioPeriod.dusk);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 21, 0)), ScenarioPeriod.night);
      expect(ScenarioEngine.periodOf(DateTime(2025, 3, 7, 23, 59)), ScenarioPeriod.night);
    });

    test('eyebrow names the day, time and period', () {
      expect(
        ScenarioEngine.eyebrow(DateTime(2025, 3, 7, 15, 42)),
        '此刻 · 周五 · 15:42 · 午后',
      );
      expect(
        ScenarioEngine.eyebrow(DateTime(2025, 3, 9, 7, 5)),
        '此刻 · 周日 · 07:05 · 清晨',
      );
    });
  });

  group('ScenarioEngine due', () {
    test('every period speaks in present tense with three guide lines', () {
      for (final hour in [6, 10, 14, 19, 22]) {
        final scenario = engine.due(now: DateTime(2025, 3, 7, hour));
        expect(scenario.headline, isNotEmpty);
        expect(scenario.narrative, isNotEmpty);
        expect(scenario.masterLines, hasLength(3));
        expect(scenario.masterLines.every((line) => line.isNotEmpty), isTrue);
        expect(scenario.period, ScenarioEngine.periodOf(DateTime(2025, 3, 7, hour)));
      }
    });

    test('mentions measured continuous use only when it is at least a minute', () {
      final now = DateTime(2025, 3, 7, 14);
      final withUse = engine.due(now: now, continuousUse: const Duration(minutes: 12));
      expect(withUse.narrative, startsWith('你已经连续在屏幕前 12 分钟了。'));

      final short = engine.due(now: now, continuousUse: const Duration(seconds: 40));
      expect(short.narrative, isNot(contains('连续在屏幕前')));

      final unknown = engine.due(now: now);
      expect(unknown.narrative, isNot(contains('连续在屏幕前')));
    });

    test('each period has its own words rather than one generic line', () {
      final headlines = [
        for (final hour in [6, 10, 14, 19, 22])
          engine.due(now: DateTime(2025, 3, 7, hour)).headline,
      ];
      expect(headlines.toSet(), hasLength(headlines.length));
    });
  });

  group('ScenarioEngine resting', () {
    test('keeps the calm sentence and never invents urgency', () {
      for (final hour in [6, 10, 14, 19, 22]) {
        final scenario = engine.resting(now: DateTime(2025, 3, 7, hour));
        expect(scenario.headline, '现在没有需要提醒的事。');
        expect(scenario.narrative, isNotEmpty);
        expect(scenario.masterLines, hasLength(3));
      }
    });

    test('resting copy stays distinct from due copy', () {
      final now = DateTime(2025, 3, 7, 14);
      final resting = engine.resting(now: now);
      final due = engine.due(now: now);
      expect(resting.masterLines, isNot(equals(due.masterLines)));
      expect(resting.narrative, isNot(equals(due.narrative)));
    });
  });
}
