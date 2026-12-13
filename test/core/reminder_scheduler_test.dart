import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/models/clear_view_settings.dart';
import 'package:clearview/core/services/reminder_scheduler.dart';

void main() {
  // A fixed clock is sufficient: every anchor is "now + interval", so fake
  // timer time drives firing while the clock only defines interval lengths.
  DateTime now() => DateTime(2026, 12, 13, 9);

  ReminderScheduler openScheduler(
    List<ReminderKind> fired, {
    ClearViewSettings settings = const ClearViewSettings(
      blinkRatePerMinute: 8,
      breakIntervalMinutes: 5,
      blinkRemindersEnabled: false,
    ),
  }) =>
      ReminderScheduler(onReminder: fired.add, now: now)
        ..updateSettings(settings);

  test('fires blink cues at the configured cadence', () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired,
          settings: const ClearViewSettings(
              blinkRatePerMinute: 8, breakIntervalMinutes: 30));

      async.elapse(const Duration(seconds: 8));
      expect(fired, [ReminderKind.blinkCue]);

      async.elapse(const Duration(seconds: 8));
      expect(fired, [ReminderKind.blinkCue, ReminderKind.blinkCue]);

      scheduler.updateSettings(const ClearViewSettings(
          blinkRatePerMinute: 6, breakIntervalMinutes: 30));
      async.elapse(const Duration(seconds: 10));
      expect(fired, hasLength(3));

      scheduler.dispose();
    });
  });

  test('blink cues stop when blink reminders are disabled; break reminders continue',
      () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired);

      async.elapse(const Duration(minutes: 5) - const Duration(seconds: 1));
      expect(fired, isEmpty);

      async.elapse(const Duration(seconds: 1));
      expect(fired, [ReminderKind.breakReminder]);

      async.elapse(const Duration(minutes: 5));
      expect(fired, [ReminderKind.breakReminder, ReminderKind.breakReminder]);

      scheduler.dispose();
    });
  });

  test('an active session suppresses reminders and restarts a full interval after it ends',
      () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired);

      scheduler.setSessionActive(true);
      scheduler.setSessionActive(true);
      async.elapse(const Duration(minutes: 10));
      expect(fired, isEmpty);

      scheduler.setSessionActive(false);
      async.elapse(const Duration(seconds: 30));
      expect(fired, isEmpty);

      async.elapse(const Duration(minutes: 5) - const Duration(seconds: 30));
      expect(fired, [ReminderKind.breakReminder]);

      scheduler.dispose();
    });
  });

  test('fullscreen suppresses reminders only while pauseDuringFullscreen is set',
      () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired);

      scheduler.setFullscreenActive(true);
      async.elapse(const Duration(minutes: 6));
      expect(fired, isEmpty);

      scheduler.setFullscreenActive(false);
      async.elapse(const Duration(minutes: 5));
      expect(fired, [ReminderKind.breakReminder]);

      scheduler.updateSettings(const ClearViewSettings(
        blinkRatePerMinute: 8,
        breakIntervalMinutes: 5,
        blinkRemindersEnabled: false,
        pauseDuringFullscreen: false,
      ));
      scheduler.setFullscreenActive(true);
      async.elapse(const Duration(minutes: 5));
      expect(fired, hasLength(2));

      scheduler.dispose();
    });
  });

  test('defer postpones pending reminders without dropping them', () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired);

      scheduler.defer(const Duration(minutes: 10));
      async.elapse(const Duration(minutes: 5));
      expect(fired, isEmpty);

      async.elapse(const Duration(minutes: 5));
      expect(fired, [ReminderKind.breakReminder]);

      scheduler.dispose();
    });
  });

  test('updating settings never fires immediately and applies the new cadence',
      () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired,
          settings: const ClearViewSettings(
              blinkRatePerMinute: 8,
              breakIntervalMinutes: 30,
              blinkRemindersEnabled: false));
      async.elapse(const Duration(minutes: 1));
      expect(fired, isEmpty);

      scheduler.updateSettings(const ClearViewSettings(
          blinkRatePerMinute: 8,
          breakIntervalMinutes: 5,
          blinkRemindersEnabled: false));
      async.elapse(const Duration(seconds: 5));
      expect(fired, isEmpty);

      async.elapse(const Duration(minutes: 5) - const Duration(seconds: 5));
      expect(fired, [ReminderKind.breakReminder]);

      scheduler.dispose();
    });
  });

  test('reanchor pushes pending reminders a full interval from now', () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired);
      async.elapse(const Duration(minutes: 4));

      scheduler.reanchor();
      async.elapse(const Duration(minutes: 4, seconds: 59));
      expect(fired, isEmpty);

      async.elapse(const Duration(seconds: 1));
      expect(fired, [ReminderKind.breakReminder]);
      scheduler.dispose();
    });
  });

  test('dispose cancels pending reminders and rejects further use', () {
    fakeAsync((async) {
      final fired = <ReminderKind>[];
      final scheduler = openScheduler(fired);
      scheduler.dispose();

      async.elapse(const Duration(minutes: 10));
      expect(fired, isEmpty);
      expect(
        () => scheduler.updateSettings(const ClearViewSettings()),
        throwsStateError,
      );
      expect(
          () => scheduler.defer(const Duration(minutes: 1)), throwsStateError);
      expect(() => scheduler.setSessionActive(true), throwsStateError);
    });
  });
}
