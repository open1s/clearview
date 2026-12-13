enum ReminderStyle { gentle, standard, silent }

class ClearViewSettings {
  const ClearViewSettings({
    this.blinkRatePerMinute = 8,
    this.breakIntervalMinutes = 10,
    this.blinkRemindersEnabled = true,
    this.gentleReminders = true,
    this.launchAtLogin = false,
    this.pauseDuringFullscreen = true,
    this.breakOverlayEnabled = false,
    this.autoGuideEnabled = true,
    this.closeToTray = true,
    this.reminderStyle = ReminderStyle.gentle,
  })  : assert(blinkRatePerMinute >= 6 && blinkRatePerMinute <= 8),
        assert(breakIntervalMinutes >= 5 && breakIntervalMinutes <= 30);

  final int blinkRatePerMinute;
  final int breakIntervalMinutes;
  final bool blinkRemindersEnabled;
  final bool gentleReminders;
  final bool launchAtLogin;
  final bool pauseDuringFullscreen;

  /// Opt-in fullscreen break overlay on the primary display. Default off so
  /// upgrades never change window behavior without explicit user intent.
  final bool breakOverlayEnabled;

  /// When a break reminder fires, switch to the guided eye-care flow and
  /// start it automatically instead of only showing a notification.
  final bool autoGuideEnabled;

  /// Close hides to tray instead of quitting. Default true preserves the
  /// pre-preference behavior; persisted false means the window close button
  /// really quits.
  final bool closeToTray;
  final ReminderStyle reminderStyle;

  factory ClearViewSettings.fromJson(Map<String, dynamic> json) {
    final styleName = json['reminderStyle'];
    final style = ReminderStyle.values.where((value) => value.name == styleName);
    return ClearViewSettings(
      blinkRatePerMinute: json['blinkRatePerMinute'] as int,
      breakIntervalMinutes: json['breakIntervalMinutes'] as int,
      blinkRemindersEnabled: json['blinkRemindersEnabled'] as bool,
      gentleReminders: json['gentleReminders'] as bool,
      launchAtLogin: json['launchAtLogin'] as bool,
      pauseDuringFullscreen: json['pauseDuringFullscreen'] as bool,
      breakOverlayEnabled: json['breakOverlayEnabled'] as bool? ?? false,
      autoGuideEnabled: json['autoGuideEnabled'] as bool? ?? true,
      closeToTray: json['closeToTray'] as bool? ?? true,
      reminderStyle: style.isEmpty ? ReminderStyle.gentle : style.first,
    );
  }

  Map<String, Object> toJson() => {
        'blinkRatePerMinute': blinkRatePerMinute,
        'breakIntervalMinutes': breakIntervalMinutes,
        'blinkRemindersEnabled': blinkRemindersEnabled,
        'gentleReminders': gentleReminders,
        'launchAtLogin': launchAtLogin,
        'pauseDuringFullscreen': pauseDuringFullscreen,
        'breakOverlayEnabled': breakOverlayEnabled,
        'autoGuideEnabled': autoGuideEnabled,
        'closeToTray': closeToTray,
        'reminderStyle': reminderStyle.name,
      };

  List<String> validate() {
    final errors = <String>[];
    if (blinkRatePerMinute < 6 || blinkRatePerMinute > 8) {
      errors.add('blinkRatePerMinute must be between 6 and 8.');
    }
    if (breakIntervalMinutes < 5 || breakIntervalMinutes > 30) {
      errors.add('breakIntervalMinutes must be between 5 and 30.');
    }
    return errors;
  }

  bool get isValid => validate().isEmpty;

  ClearViewSettings copyWith({
    int? blinkRatePerMinute,
    int? breakIntervalMinutes,
    bool? blinkRemindersEnabled,
    bool? gentleReminders,
    bool? launchAtLogin,
    bool? pauseDuringFullscreen,
    bool? breakOverlayEnabled,
    bool? autoGuideEnabled,
    bool? closeToTray,
    ReminderStyle? reminderStyle,
  }) =>
      ClearViewSettings(
        blinkRatePerMinute: blinkRatePerMinute ?? this.blinkRatePerMinute,
        breakIntervalMinutes: breakIntervalMinutes ?? this.breakIntervalMinutes,
        blinkRemindersEnabled: blinkRemindersEnabled ?? this.blinkRemindersEnabled,
        gentleReminders: gentleReminders ?? this.gentleReminders,
        launchAtLogin: launchAtLogin ?? this.launchAtLogin,
        pauseDuringFullscreen: pauseDuringFullscreen ?? this.pauseDuringFullscreen,
        breakOverlayEnabled: breakOverlayEnabled ?? this.breakOverlayEnabled,
        autoGuideEnabled: autoGuideEnabled ?? this.autoGuideEnabled,
        closeToTray: closeToTray ?? this.closeToTray,
        reminderStyle: reminderStyle ?? this.reminderStyle,
      );
}
