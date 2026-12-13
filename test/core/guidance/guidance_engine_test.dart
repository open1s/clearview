import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/guidance/guidance_engine.dart';
import 'package:clearview/core/models/clear_view_settings.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/content/routine_catalog.dart';

void main() {
  final base = DateTime(2025, 1, 15, 10, 0);

  UsageEvent breakAt(DateTime time) => UsageEvent(
        id: 1,
        type: UsageEventType.breakCompleted,
        completedAt: time,
        durationSeconds: 60,
      );

  // Mutable clock the tests advance explicitly; no real time is read.
  DateTime now = base;
  DateTime tick(Duration d) => now = now.add(d);

  GuidanceEngine engine({QuietHours? quietHours}) => GuidanceEngine(
        clock: () => now,
        quietHours: quietHours ?? QuietHours.disabled,
      );

  group('eligibility', () {
    test('recent break inside the interval: explicit none', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 9)))],
      );
      expect(decision.hasRecommendation, isFalse);
      expect(decision.code, GuidanceReasonCode.recentBreak);
    });

    test('measured continuous use reaching the interval is due', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: const [],
        activeUse: const Duration(minutes: 12),
      );
      expect(decision.recommendation!.routine, same(breakRoutine));
      expect(decision.reason, '已连续使用约 12 分钟');
      expect(decision.code, GuidanceReasonCode.activeUseDue);
    });

    test('measured use below the interval: explicit none even if the last '
        'break was long ago (away time is rest)', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [breakAt(base.subtract(const Duration(hours: 3)))],
        activeUse: const Duration(minutes: 3),
      );
      expect(decision.hasRecommendation, isFalse);
      expect(decision.code, GuidanceReasonCode.recentBreak);
    });

    test('measured use with no recorded break yet keeps the schedule-based '
        'standing suggestion until the interval is reached', () {
      final below = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: const [],
        activeUse: const Duration(minutes: 4),
      );
      expect(below.code, GuidanceReasonCode.scheduleOnly);
      expect(below.reason, '按你的休息计划');

      final reached = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: const [],
        activeUse: const Duration(minutes: 10),
      );
      expect(reached.code, GuidanceReasonCode.activeUseDue);
    });

    test('break older than the interval: real elapsed minutes as reason', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 25)))],
      );
      expect(decision.recommendation!.routine, same(breakRoutine));
      expect(decision.reason, '距上次休息已约 25 分钟');
      expect(decision.code, GuidanceReasonCode.breakDue);
    });
  });

  group('missing signals', () {
    test('no recorded break yet: schedule-based reason, honestly labeled', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(),
        recentEvents: const [],
      );
      expect(decision.recommendation!.routine, same(breakRoutine));
      expect(decision.reason, '按你的休息计划');
      expect(decision.code, GuidanceReasonCode.scheduleOnly);
      expect(decision.situationKey, isNull);
    });

    test('training events alone do not count as a break', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [
          UsageEvent(
            id: 2,
            type: UsageEventType.blinkTrainingCompleted,
            completedAt: base.subtract(const Duration(minutes: 1)),
            durationSeconds: 120,
          ),
        ],
      );
      expect(decision.code, GuidanceReasonCode.scheduleOnly);
      expect(decision.reason, '按你的休息计划');
    });
  });

  group('prioritization and repeated events', () {
    test('a due break wins over the schedule-only fallback', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 30)))],
      );
      expect(decision.code, GuidanceReasonCode.breakDue);
      expect(decision.code, isNot(GuidanceReasonCode.scheduleOnly));
    });

    test('repeated break events: the latest one drives the reason', () {
      final decision = engine().evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [
          breakAt(base.subtract(const Duration(minutes: 90))),
          breakAt(base.subtract(const Duration(minutes: 25))),
          breakAt(base.subtract(const Duration(minutes: 80))),
        ],
      );
      expect(decision.reason, '距上次休息已约 25 分钟');
      expect(decision.situationKey, base.subtract(const Duration(minutes: 25)));
    });
  });

  group('quiet hours', () {
    test('suppresses a due recommendation', () {
      final quiet = QuietHours(startMinuteOfDay: 9 * 60, endMinuteOfDay: 11 * 60);
      final decision = engine(quietHours: quiet).evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 30)))],
      );
      expect(decision.hasRecommendation, isFalse);
      expect(decision.code, GuidanceReasonCode.quietHours);
    });

    test('overnight window wraps past midnight', () {
      final quiet = QuietHours(startMinuteOfDay: 22 * 60, endMinuteOfDay: 7 * 60);
      bool activeAt(int hour, int minute) =>
          quiet.isActive(DateTime(2025, 1, 15, hour, minute));
      expect(activeAt(23, 30), isTrue);
      expect(activeAt(6, 59), isTrue);
      expect(activeAt(7, 0), isFalse);
      expect(activeAt(21, 59), isFalse);
    });

    test('disabled quiet hours never block', () {
      expect(QuietHours.disabled.isActive(base), isFalse);
    });
  });

  group('cooldown and repeated offers', () {
    test('same situation after noteOffered: no new offer and no reprompt', () {
      final e = engine();
      final events = [breakAt(base.subtract(const Duration(minutes: 30)))];
      final first = e.evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: events,
      );
      expect(first.isNewOffer, isTrue);

      e.noteOffered(first.situationKey);
      final second = e.evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: events,
      );
      expect(second.hasRecommendation, isTrue);
      expect(second.isNewOffer, isFalse);
      expect(second.repromptDue, isFalse);
    });

    test('cooldown elapsed with no user action: reprompt becomes due', () {
      final e = engine();
      final events = [breakAt(base.subtract(const Duration(minutes: 30)))];
      final first = e.evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: events,
      );
      e.noteOffered(first.situationKey);

      tick(const Duration(minutes: 4));
      expect(
        e.evaluate(
          settings: const ClearViewSettings(breakIntervalMinutes: 10),
          recentEvents: events,
        ).repromptDue,
        isFalse,
      );

      tick(const Duration(minutes: 1));
      expect(
        e.evaluate(
          settings: const ClearViewSettings(breakIntervalMinutes: 10),
          recentEvents: events,
        ).repromptDue,
        isTrue,
      );
    });

    test('a newer break re-opens a new offer', () {
      final e = engine();
      final oldBreak = breakAt(base.subtract(const Duration(minutes: 30)));
      final first = e.evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [oldBreak],
      );
      e.noteOffered(first.situationKey);

      final newBreak = breakAt(base.subtract(const Duration(minutes: 1)));
      final second = e.evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [oldBreak, newBreak],
      );
      expect(second.hasRecommendation, isFalse); // inside the fresh interval
      tick(const Duration(minutes: 10));
      final third = e.evaluate(
        settings: const ClearViewSettings(breakIntervalMinutes: 10),
        recentEvents: [oldBreak, newBreak],
      );
      expect(third.isNewOffer, isTrue);
    });
  });

  group('deferral', () {
    test('deferred: explicit none until the window elapses', () {
      final e = engine();
      final events = [breakAt(base.subtract(const Duration(minutes: 30)))];
      final settings = const ClearViewSettings(breakIntervalMinutes: 10);

      e.noteDeferred(15);
      final during = e.evaluate(settings: settings, recentEvents: events);
      expect(during.hasRecommendation, isFalse);
      expect(during.code, GuidanceReasonCode.deferred);

      tick(const Duration(minutes: 15));
      final after = e.evaluate(settings: settings, recentEvents: events);
      expect(after.hasRecommendation, isTrue);
      expect(after.isNewOffer, isTrue);
    });
  });

  group('dismissal', () {
    test('keyed to the last break; a newer break re-opens prompting', () {
      final e = engine();
      final settings = const ClearViewSettings(breakIntervalMinutes: 10);
      final oldBreak = breakAt(base.subtract(const Duration(minutes: 30)));

      e.noteDismissed(lastBreak: oldBreak.completedAt);
      final dismissed = e.evaluate(settings: settings, recentEvents: [oldBreak]);
      expect(dismissed.hasRecommendation, isFalse);
      expect(dismissed.code, GuidanceReasonCode.dismissed);

      final newBreak = breakAt(base.subtract(const Duration(minutes: 11)));
      final reopened = e.evaluate(
        settings: settings,
        recentEvents: [oldBreak, newBreak],
      );
      expect(reopened.hasRecommendation, isTrue);
      expect(reopened.code, GuidanceReasonCode.breakDue);
    });

    test('without a recorded break it holds until one appears', () {
      final e = engine();
      final settings = const ClearViewSettings(breakIntervalMinutes: 10);

      e.noteDismissed();
      final dismissed = e.evaluate(settings: settings, recentEvents: const []);
      expect(dismissed.code, GuidanceReasonCode.dismissed);

      final reopened = e.evaluate(
        settings: settings,
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 30)))],
      );
      expect(reopened.hasRecommendation, isTrue);
    });

    test('accepting clears dismissal and deferral', () {
      final e = engine();
      final settings = const ClearViewSettings(breakIntervalMinutes: 10);
      final oldBreak = breakAt(base.subtract(const Duration(minutes: 30)));

      e.noteDismissed(lastBreak: oldBreak.completedAt);
      e.noteAccepted();
      final decision = e.evaluate(settings: settings, recentEvents: [oldBreak]);
      expect(decision.hasRecommendation, isTrue);
    });
  });

  group('deterministic reasons', () {
    test('same inputs and state produce identical decisions', () {
      GuidanceDecision evaluateWith(GuidanceEngine e) => e.evaluate(
            settings: const ClearViewSettings(breakIntervalMinutes: 10),
            recentEvents: [breakAt(base.subtract(const Duration(minutes: 25)))],
          );

      final a = evaluateWith(engine());
      final b = evaluateWith(engine());
      expect(a.code, b.code);
      expect(a.reason, b.reason);
      expect(a.isNewOffer, b.isNewOffer);
      expect(a.repromptDue, b.repromptDue);

      // The reason does not depend on offer state: after noteOffered the same
      // situation still explains itself identically.
      final e = engine();
      final first = evaluateWith(e);
      e.noteOffered(first.situationKey);
      final second = evaluateWith(e);
      expect(second.reason, first.reason);
      expect(second.isNewOffer, isFalse);
    });
  });
}
