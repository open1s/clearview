import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/services/streak_calculator.dart';

/// Fixed "now" so day arithmetic is deterministic: 2026-03-15 12:00 local.
final DateTime now = DateTime(2026, 3, 15, 12);

UsageEvent completion(DateTime at, {int id = 1}) => UsageEvent(
      id: id,
      type: UsageEventType.breakCompleted,
      completedAt: at,
      durationSeconds: 60,
    );

UsageEvent signal(UsageEventType type, DateTime at, {int id = 99}) =>
    UsageEvent(id: id, type: type, completedAt: at, durationSeconds: 0);

void main() {
  group('summarize', () {
    test('empty history is all zeros', () {
      final summary = StreakCalculator.summarize(const [], now);
      expect(summary.currentStreak, 0);
      expect(summary.bestStreak, 0);
      expect(summary.completedToday, isFalse);
      expect(summary.activeDays, 0);
      expect(summary.isEmpty, isTrue);
    });

    test('guidance signals never count toward a streak', () {
      final summary = StreakCalculator.summarize([
        signal(UsageEventType.offered, now),
        signal(UsageEventType.accepted, now),
        signal(UsageEventType.deferred, now),
        signal(UsageEventType.skipped, now),
        signal(UsageEventType.interrupted, now),
      ], now);
      expect(summary.currentStreak, 0);
      expect(summary.bestStreak, 0);
      expect(summary.completedToday, isFalse);
      expect(summary.activeDays, 0);
    });

    test('a single completion today starts a streak of one', () {
      final summary = StreakCalculator.summarize([completion(now)], now);
      expect(summary.currentStreak, 1);
      expect(summary.bestStreak, 1);
      expect(summary.completedToday, isTrue);
      expect(summary.activeDays, 1);
    });

    test('multiple completions on the same day count as one day', () {
      final summary = StreakCalculator.summarize([
        completion(now, id: 1),
        completion(now.subtract(const Duration(hours: 3)), id: 2),
        UsageEvent(
          id: 3,
          type: UsageEventType.blinkTrainingCompleted,
          completedAt: now.subtract(const Duration(minutes: 30)),
          durationSeconds: 120,
        ),
      ], now);
      expect(summary.currentStreak, 1);
      expect(summary.activeDays, 1);
      expect(summary.completedToday, isTrue);
    });

    test('a streak stays alive through a day that has not happened yet', () {
      // Yesterday done, today still empty: the run is kept, not broken.
      final summary = StreakCalculator.summarize([
        completion(now.subtract(const Duration(days: 1))),
      ], now);
      expect(summary.currentStreak, 1);
      expect(summary.completedToday, isFalse);
      expect(summary.activeDays, 1);
    });

    test('consecutive days build the current streak', () {
      final summary = StreakCalculator.summarize([
        completion(now),
        completion(now.subtract(const Duration(days: 1))),
        completion(now.subtract(const Duration(days: 2))),
      ], now);
      expect(summary.currentStreak, 3);
      expect(summary.bestStreak, 3);
      expect(summary.completedToday, isTrue);
      expect(summary.activeDays, 3);
    });

    test('a gap resets the current streak but keeps the best', () {
      // Active today and two days ago, yesterday skipped.
      final summary = StreakCalculator.summarize([
        completion(now),
        completion(now.subtract(const Duration(days: 2))),
      ], now);
      expect(summary.currentStreak, 1);
      expect(summary.bestStreak, 1);
      expect(summary.completedToday, isTrue);
    });

    test('a broken streak reads zero while the best is remembered', () {
      // A run of three ending three days ago; nothing since.
      final summary = StreakCalculator.summarize([
        completion(now.subtract(const Duration(days: 5))),
        completion(now.subtract(const Duration(days: 4))),
        completion(now.subtract(const Duration(days: 3))),
      ], now);
      expect(summary.currentStreak, 0);
      expect(summary.bestStreak, 3);
      expect(summary.completedToday, isFalse);
      expect(summary.activeDays, 3);
    });

    test('best streak spans the longest of several runs', () {
      final summary = StreakCalculator.summarize([
        // Run of three: day -10, -9, -8.
        completion(now.subtract(const Duration(days: 10))),
        completion(now.subtract(const Duration(days: 9))),
        completion(now.subtract(const Duration(days: 8))),
        // Run of two: day -3, -2 (yesterday kept the run alive at the time).
        completion(now.subtract(const Duration(days: 3))),
        completion(now.subtract(const Duration(days: 2))),
      ], now);
      expect(summary.bestStreak, 3);
      // Latest active day is -2, two days before now, so the current run broke.
      expect(summary.currentStreak, 0);
    });

    test('a streak kept alive across midnight boundaries uses local days', () {
      // Completions late at night on consecutive local days.
      final summary = StreakCalculator.summarize([
        completion(DateTime(2026, 3, 15, 23, 50)),
        completion(DateTime(2026, 3, 14, 0, 10)),
        completion(DateTime(2026, 3, 13, 23, 59)),
      ], now);
      expect(summary.currentStreak, 3);
      expect(summary.completedToday, isTrue);
    });
  });

  group('nextMilestoneAfter', () {
    test('returns the next milestone above the streak', () {
      expect(StreakCalculator.nextMilestoneAfter(0), 3);
      expect(StreakCalculator.nextMilestoneAfter(2), 3);
      expect(StreakCalculator.nextMilestoneAfter(3), 7);
      expect(StreakCalculator.nextMilestoneAfter(6), 7);
      expect(StreakCalculator.nextMilestoneAfter(7), 14);
      expect(StreakCalculator.nextMilestoneAfter(30), 60);
    });

    test('returns null past the largest milestone', () {
      expect(StreakCalculator.nextMilestoneAfter(365), isNull);
      expect(StreakCalculator.nextMilestoneAfter(400), isNull);
    });
  });
}
