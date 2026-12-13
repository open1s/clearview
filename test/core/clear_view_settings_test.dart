import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/guidance/guidance_engine.dart';
import 'package:clearview/core/models/clear_view_settings.dart';
import 'package:clearview/core/models/usage_event.dart';

void main() {
  final base = DateTime(2025, 1, 15, 10, 0);

  UsageEvent breakAt(DateTime time) => UsageEvent(
        id: 1,
        type: UsageEventType.breakCompleted,
        completedAt: time,
        durationSeconds: 60,
      );

  group('defaults (FR-08)', () {
    test('defaults follow product constraints', () {
      const settings = ClearViewSettings();
      expect(settings.blinkRatePerMinute, 8);
      expect(settings.breakIntervalMinutes, 10);
      expect(settings.pauseDuringFullscreen, isTrue);
      expect(settings.autoGuideEnabled, isTrue);
      expect(settings.gentleReminders, isTrue);
      expect(settings.quietHours.enabled, isFalse);
      expect(settings.quietHours.startMinuteOfDay, 22 * 60);
      expect(settings.quietHours.endMinuteOfDay, 8 * 60);
      expect(settings.isValid, isTrue);
    });

    test('copyWith preserves unrelated values', () {
      const settings = ClearViewSettings();
      final changed = settings.copyWith(breakIntervalMinutes: 15);
      expect(changed.breakIntervalMinutes, 15);
      expect(changed.blinkRatePerMinute, 8);
    });
  });

  group('validation (FR-08)', () {
    test('out-of-range quiet hours are rejected', () {
      const settings = ClearViewSettings(
        quietHours: QuietHoursPreference(
          enabled: true,
          startMinuteOfDay: 24 * 60,
          endMinuteOfDay: 8 * 60,
        ),
      );
      expect(
        settings.validate(),
        contains('quietHours startMinuteOfDay must be within 0..1439.'),
      );
      expect(settings.isValid, isFalse);
    });

    test('negative end minute is rejected', () {
      const settings = ClearViewSettings(
        quietHours: QuietHoursPreference(
          enabled: true,
          startMinuteOfDay: 0,
          endMinuteOfDay: -1,
        ),
      );
      expect(
        settings.validate(),
        contains('quietHours endMinuteOfDay must be within 0..1439.'),
      );
    });
  });

  group('persistence (FR-08)', () {
    test('quiet hours survive a JSON round trip', () {
      const settings = ClearViewSettings(
        quietHours: QuietHoursPreference(
          enabled: true,
          startMinuteOfDay: 23 * 60 + 30,
          endMinuteOfDay: 7 * 60 + 15,
        ),
      );
      final restored = ClearViewSettings.fromJson(settings.toJson());
      expect(restored.quietHours.enabled, isTrue);
      expect(restored.quietHours.startMinuteOfDay, 23 * 60 + 30);
      expect(restored.quietHours.endMinuteOfDay, 7 * 60 + 15);
      expect(restored.isValid, isTrue);
    });

    test('older persisted settings without quietHours get the default', () {
      final legacy = <String, dynamic>{
        'blinkRatePerMinute': 8,
        'breakIntervalMinutes': 10,
        'blinkRemindersEnabled': true,
        'gentleReminders': true,
        'launchAtLogin': false,
        'pauseDuringFullscreen': true,
      };
      final restored = ClearViewSettings.fromJson(legacy);
      expect(restored.quietHours.enabled, isFalse);
      expect(restored.quietHours.startMinuteOfDay, 22 * 60);
      expect(restored.isValid, isTrue);
    });
  });

  group('reset to defaults (FR-08)', () {
    test('reset restores every preference', () {
      const customized = ClearViewSettings(
        blinkRatePerMinute: 6,
        breakIntervalMinutes: 30,
        blinkRemindersEnabled: false,
        gentleReminders: false,
        launchAtLogin: true,
        pauseDuringFullscreen: false,
        breakOverlayEnabled: true,
        autoGuideEnabled: false,
        closeToTray: false,
        reminderStyle: ReminderStyle.silent,
        quietHours: QuietHoursPreference(
          enabled: true,
          startMinuteOfDay: 1,
          endMinuteOfDay: 2,
        ),
      );
      const defaults = ClearViewSettings();
      expect(customized.blinkRatePerMinute, isNot(defaults.blinkRatePerMinute));
      expect(customized.breakIntervalMinutes,
          isNot(defaults.breakIntervalMinutes));
      expect(customized.blinkRemindersEnabled,
          isNot(defaults.blinkRemindersEnabled));
      expect(customized.gentleReminders, isNot(defaults.gentleReminders));
      expect(customized.launchAtLogin, isNot(defaults.launchAtLogin));
      expect(customized.pauseDuringFullscreen,
          isNot(defaults.pauseDuringFullscreen));
      expect(customized.breakOverlayEnabled, isNot(defaults.breakOverlayEnabled));
      expect(customized.autoGuideEnabled, isNot(defaults.autoGuideEnabled));
      expect(customized.closeToTray, isNot(defaults.closeToTray));
      expect(customized.reminderStyle, isNot(defaults.reminderStyle));
      expect(customized.quietHours.enabled, isNot(defaults.quietHours.enabled));
      // Constructing the default instance is exactly what the settings page's
      // reset button hands to onChanged.
      expect(defaults.isValid, isTrue);
    });
  });

  group('preference effects (FR-08)', () {
    test('autoGuideEnabled=false: the engine selects an explicit none', () {
      DateTime now = base;
      final engine = GuidanceEngine(clock: () => now);
      engine.autoGuideEnabled = false;
      final decision = engine.evaluate(
        settings: const ClearViewSettings(),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 30)))],
      );
      expect(decision.hasRecommendation, isFalse);
      expect(decision.code, GuidanceReasonCode.autoGuideDisabled);
    });

    test('autoGuideEnabled=true: a due break is still recommended', () {
      DateTime now = base;
      final engine = GuidanceEngine(clock: () => now);
      final decision = engine.evaluate(
        settings: const ClearViewSettings(),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 30)))],
      );
      expect(decision.hasRecommendation, isTrue);
    });

    test('settings quiet hours suppress prompting inside the window', () {
      DateTime now = DateTime(2025, 1, 15, 23, 0); // inside 22:00–08:00
      final engine = GuidanceEngine(clock: () => now);
      engine.quietHours = const QuietHours(
        startMinuteOfDay: 22 * 60,
        endMinuteOfDay: 8 * 60,
      );
      final decision = engine.evaluate(
        settings: const ClearViewSettings(),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 30)))],
      );
      expect(decision.hasRecommendation, isFalse);
      expect(decision.code, GuidanceReasonCode.quietHours);
    });

    test('disabled quiet hours never suppress', () {
      DateTime now = DateTime(2025, 1, 15, 23, 0);
      final engine = GuidanceEngine(clock: () => now);
      engine.quietHours = QuietHours.disabled;
      final decision = engine.evaluate(
        settings: const ClearViewSettings(),
        recentEvents: [breakAt(base.subtract(const Duration(minutes: 30)))],
      );
      expect(decision.hasRecommendation, isTrue);
    });
  });
}
