import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/services/usage_time_tracker.dart';

void main() {
  late DateTime now;

  UsageTimeTracker build({void Function()? onResume}) => UsageTimeTracker(
        clock: () => now,
        onResumeFromGap: onResume,
      );

  setUp(() => now = DateTime(2025, 3, 4, 9));

  test('credits the time between samples while the user is active', () {
    final tracker = build();
    tracker.recordIdle(Duration.zero);
    now = now.add(const Duration(seconds: 5));
    tracker.recordIdle(const Duration(seconds: 2));
    now = now.add(const Duration(seconds: 5));
    tracker.recordIdle(const Duration(seconds: 1));

    expect(tracker.hasSignal, isTrue);
    expect(tracker.isAway, isFalse);
    expect(tracker.activeToday, const Duration(seconds: 10));
    expect(tracker.continuousUse, const Duration(seconds: 10));
  });

  test('an unknown idle reading never fabricates use time', () {
    final tracker = build();
    tracker.recordIdle(null);
    now = now.add(const Duration(seconds: 5));
    tracker.recordIdle(null);

    expect(tracker.hasSignal, isFalse);
    expect(tracker.activeToday, Duration.zero);
  });

  test('idle at or above the threshold is away time and resets the stretch',
      () {
    final tracker = build();
    tracker.recordIdle(Duration.zero);
    now = now.add(const Duration(seconds: 5));
    tracker.recordIdle(Duration.zero);
    var notified = 0;
    tracker.addListener(() => notified++);

    now = now.add(const Duration(seconds: 5));
    tracker.recordIdle(const Duration(minutes: 3));
    expect(tracker.isAway, isTrue);
    expect(tracker.continuousUse, Duration.zero);
    expect(tracker.activeToday, const Duration(seconds: 5));
    expect(notified, 1);

    // Back at the machine: counting resumes from zero continuous use.
    now = now.add(const Duration(seconds: 5));
    tracker.recordIdle(const Duration(seconds: 10));
    expect(tracker.isAway, isFalse);
    expect(tracker.continuousUse, const Duration(seconds: 5));
    expect(tracker.activeToday, const Duration(seconds: 10));
  });

  test('a sample gap is rest, not use, and asks the schedule to re-anchor', () {
    var resumes = 0;
    final tracker = build(onResume: () => resumes++);
    tracker.recordIdle(Duration.zero);
    now = now.add(const Duration(seconds: 5));
    tracker.recordIdle(Duration.zero);

    // Machine slept for 30 minutes.
    now = now.add(const Duration(minutes: 30));
    tracker.recordIdle(Duration.zero);

    expect(resumes, 1);
    expect(tracker.activeToday, const Duration(seconds: 5));
    expect(tracker.continuousUse, Duration.zero);
    expect(tracker.isAway, isFalse);
  });

  test('completing a break resets continuous use but keeps today total', () {
    final tracker = build();
    tracker.recordIdle(Duration.zero);
    for (var i = 0; i < 48; i++) {
      now = now.add(const Duration(seconds: 5));
      tracker.recordIdle(Duration.zero);
    }
    expect(tracker.continuousUse, const Duration(minutes: 4));

    tracker.noteBreakCompleted();
    expect(tracker.continuousUse, Duration.zero);
    expect(tracker.activeToday, const Duration(minutes: 4));
  });

  test('a new local day starts the total over', () {
    now = DateTime(2025, 3, 4, 23, 59, 55);
    final tracker = build();
    tracker.recordIdle(Duration.zero);
    expect(tracker.dayKey, '2025-03-04');

    now = DateTime(2025, 3, 5, 0, 0, 5);
    tracker.recordIdle(const Duration(seconds: 1));

    expect(tracker.dayKey, '2025-03-05');
    expect(tracker.activeToday, const Duration(seconds: 10));
  });

  test('notifies only when a displayed value changes', () {
    final tracker = build();
    var notified = 0;
    tracker.addListener(() => notified++);

    tracker.recordIdle(Duration.zero);
    expect(notified, 1); // signal became known

    for (var i = 0; i < 4; i++) {
      now = now.add(const Duration(seconds: 1));
      tracker.recordIdle(Duration.zero);
    }
    expect(notified, 1);

    // A minute of use crosses the displayed-minute boundary once.
    for (var i = 0; i < 12; i++) {
      now = now.add(const Duration(seconds: 5));
      tracker.recordIdle(Duration.zero);
    }
    expect(notified, 2);
  });

  test('restoreToday seeds the total only for the current day', () {
    final tracker = build();
    tracker.restoreToday(const Duration(minutes: 25));
    expect(tracker.activeToday, const Duration(minutes: 25));

    now = DateTime(2025, 3, 5, 9);
    tracker.restoreToday(const Duration(minutes: 40));
    expect(tracker.activeToday, const Duration(minutes: 25));
  });
}
