import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/models/clear_view_settings.dart';

void main() {
  test('persisted settings without breakOverlayEnabled keep every other value', () {
    final legacy = {
      'blinkRatePerMinute': 7,
      'breakIntervalMinutes': 15,
      'blinkRemindersEnabled': false,
      'gentleReminders': false,
      'launchAtLogin': true,
      'pauseDuringFullscreen': false,
      'reminderStyle': 'standard',
    };

    final settings = ClearViewSettings.fromJson(legacy);

    expect(settings.blinkRatePerMinute, 7);
    expect(settings.breakIntervalMinutes, 15);
    expect(settings.blinkRemindersEnabled, isFalse);
    expect(settings.gentleReminders, isFalse);
    expect(settings.launchAtLogin, isTrue);
    expect(settings.pauseDuringFullscreen, isFalse);
    expect(settings.reminderStyle, ReminderStyle.standard);
    expect(settings.breakOverlayEnabled, isFalse);
    expect(settings.closeToTray, isTrue);
  });

  test('breakOverlayEnabled round-trips through toJson/fromJson', () {
    const settings = ClearViewSettings(breakOverlayEnabled: true);
    final restored = ClearViewSettings.fromJson(settings.toJson());

    expect(restored.breakOverlayEnabled, isTrue);
    expect(restored.isValid, isTrue);
  });

  test('closeToTray round-trips and defaults to true for legacy data', () {
    const settings = ClearViewSettings(closeToTray: false);
    final restored = ClearViewSettings.fromJson(settings.toJson());

    expect(restored.closeToTray, isFalse);

    final legacy = Map<String, dynamic>.from(settings.toJson())
      ..remove('closeToTray');
    expect(ClearViewSettings.fromJson(legacy).closeToTray, isTrue);
  });
}
