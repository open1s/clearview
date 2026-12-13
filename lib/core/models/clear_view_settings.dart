enum ReminderStyle { gentle, standard, silent }

class ClearViewSettings {
  const ClearViewSettings({
    this.blinkRatePerMinute = 8,
    this.breakIntervalMinutes = 10,
    this.blinkRemindersEnabled = true,
    this.gentleReminders = true,
    this.launchAtLogin = false,
    this.pauseDuringFullscreen = true,
    this.reminderStyle = ReminderStyle.gentle,
  })  : assert(blinkRatePerMinute >= 6 && blinkRatePerMinute <= 8),
        assert(breakIntervalMinutes >= 5 && breakIntervalMinutes <= 30);

  final int blinkRatePerMinute;
  final int breakIntervalMinutes;
  final bool blinkRemindersEnabled;
  final bool gentleReminders;
  final bool launchAtLogin;
  final bool pauseDuringFullscreen;
  final ReminderStyle reminderStyle;

  ClearViewSettings copyWith({
    int? blinkRatePerMinute,
    int? breakIntervalMinutes,
    bool? blinkRemindersEnabled,
    bool? gentleReminders,
    bool? launchAtLogin,
    bool? pauseDuringFullscreen,
    ReminderStyle? reminderStyle,
  }) =>
      ClearViewSettings(
        blinkRatePerMinute: blinkRatePerMinute ?? this.blinkRatePerMinute,
        breakIntervalMinutes: breakIntervalMinutes ?? this.breakIntervalMinutes,
        blinkRemindersEnabled: blinkRemindersEnabled ?? this.blinkRemindersEnabled,
        gentleReminders: gentleReminders ?? this.gentleReminders,
        launchAtLogin: launchAtLogin ?? this.launchAtLogin,
        pauseDuringFullscreen: pauseDuringFullscreen ?? this.pauseDuringFullscreen,
        reminderStyle: reminderStyle ?? this.reminderStyle,
      );
}
