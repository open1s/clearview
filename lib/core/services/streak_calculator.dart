import '../models/usage_event.dart';

/// One snapshot of the user's eye-care consistency, derived only from
/// routine-completion events. Like the rest of the records surface it makes
/// no claim about vision or eye health — it only counts days the user actually
/// finished a routine.
class StreakSummary {
  const StreakSummary({
    required this.currentStreak,
    required this.bestStreak,
    required this.completedToday,
    required this.activeDays,
  });

  /// Consecutive days with at least one completion, ending at the most recent
  /// active day. A streak stays alive through a day that has not happened yet
  /// (today empty but yesterday done keeps the run), and resets to 0 once two
  /// or more days pass with no completion.
  final int currentStreak;

  /// The longest run of consecutive active days across the whole history.
  final int bestStreak;

  /// True when today already has at least one completion.
  final bool completedToday;

  /// Number of distinct days that have at least one completion.
  final int activeDays;

  bool get isEmpty => activeDays == 0;
}

/// Pure streak maths over [UsageEvent] completions.
///
/// A "day" is a local calendar day (year/month/day). Consecutive-day checks use
/// a UTC day index so a daylight-saving transition can never make two adjacent
/// calendar days look 23 or 25 hours apart. Guidance signals (offered,
/// deferred, skipped, interrupted) never count toward a streak.
class StreakCalculator {
  const StreakCalculator._();

  /// Milestone streak lengths used for the "keep going" nudge.
  static const List<int> milestones = [3, 7, 14, 21, 30, 60, 100, 365];

  /// The smallest milestone strictly greater than [streak]; null when the
  /// streak has already passed the largest milestone.
  static int? nextMilestoneAfter(int streak) {
    for (final milestone in milestones) {
      if (milestone > streak) return milestone;
    }
    return null;
  }

  static StreakSummary summarize(Iterable<UsageEvent> events, DateTime now) {
    final dayIndices = <int>{};
    for (final event in events) {
      if (!event.type.isRoutineCompletion) continue;
      dayIndices.add(_dayIndex(event.completedAt));
    }
    if (dayIndices.isEmpty) {
      return const StreakSummary(
        currentStreak: 0,
        bestStreak: 0,
        completedToday: false,
        activeDays: 0,
      );
    }

    final indices = dayIndices.toList()..sort();

    // Best streak: longest run of consecutive day indices.
    var best = 1;
    var run = 1;
    for (var i = 1; i < indices.length; i++) {
      run = indices[i] - indices[i - 1] == 1 ? run + 1 : 1;
      if (run > best) best = run;
    }

    // Current streak: the run ending at the most recent active day, kept alive
    // only while that day is today or yesterday.
    final todayIndex = _dayIndex(now);
    final latestIndex = indices.last;
    var current = 0;
    if (todayIndex - latestIndex <= 1) {
      current = 1;
      var cursor = latestIndex - 1;
      while (dayIndices.contains(cursor)) {
        current++;
        cursor--;
      }
    }

    return StreakSummary(
      currentStreak: current,
      bestStreak: best,
      completedToday: dayIndices.contains(todayIndex),
      activeDays: indices.length,
    );
  }

  /// DST-safe day index: UTC midnight has no daylight-saving transitions, so
  /// adjacent calendar days are always exactly one index apart.
  static int _dayIndex(DateTime local) =>
      DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}
