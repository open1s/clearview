enum ReminderStyle { gentle, standard, silent }

/// Quiet hours in minutes of day; a start after the end wraps past midnight.
/// Stored in settings so the preference persists; the guidance engine
/// consumes it.
class QuietHoursPreference {
  const QuietHoursPreference({
    this.enabled = false,
    this.startMinuteOfDay = 22 * 60,
    this.endMinuteOfDay = 8 * 60,
  });

  static const defaultPref = QuietHoursPreference();

  final bool enabled;
  final int startMinuteOfDay;
  final int endMinuteOfDay;

  QuietHoursPreference copyWith({bool? enabled, int? startMinuteOfDay, int? endMinuteOfDay}) =>
      QuietHoursPreference(
        enabled: enabled ?? this.enabled,
        startMinuteOfDay: startMinuteOfDay ?? this.startMinuteOfDay,
        endMinuteOfDay: endMinuteOfDay ?? this.endMinuteOfDay,
      );

  Map<String, Object> toJson() => {
        'enabled': enabled,
        'startMinuteOfDay': startMinuteOfDay,
        'endMinuteOfDay': endMinuteOfDay,
      };

  static QuietHoursPreference fromJson(Map<String, dynamic> json) =>
      QuietHoursPreference(
        enabled: json['enabled'] as bool? ?? false,
        startMinuteOfDay: json['startMinuteOfDay'] as int? ?? 22 * 60,
        endMinuteOfDay: json['endMinuteOfDay'] as int? ?? 8 * 60,
      );

  List<String> validate() {
    final errors = <String>[];
    bool validMinute(int m) => m >= 0 && m < 24 * 60;
    if (!validMinute(startMinuteOfDay)) {
      errors.add('quietHours startMinuteOfDay must be within 0..1439.');
    }
    if (!validMinute(endMinuteOfDay)) {
      errors.add('quietHours endMinuteOfDay must be within 0..1439.');
    }
    return errors;
  }
}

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
    this.quietHours = QuietHoursPreference.defaultPref,
  })  : assert(blinkRatePerMinute >= 6 && blinkRatePerMinute <= 8),
        assert(breakIntervalMinutes >= 5 && breakIntervalMinutes <= 30);

  final int blinkRatePerMinute;
  final int breakIntervalMinutes;
  final bool blinkRemindersEnabled;
  final bool gentleReminders;
  final bool launchAtLogin;
  final bool pauseDuringFullscreen;

  /// Opt-in break overlays: fullscreen on the primary display plus passive,
  /// non-focus-stealing guidance overlays on connected secondary displays
  /// (FR-10). Default off so upgrades never change window behavior without
  /// explicit user intent.
  final bool breakOverlayEnabled;

  /// When on, the journey home proactively recommends a guided routine
  /// (主动推荐引导). When off, prompting stops and routines start only from
  /// the routine library. Nothing ever starts automatically without the
  /// user's explicit action.
  final bool autoGuideEnabled;

  /// Close hides to tray instead of quitting. Default true preserves the
  /// pre-preference behavior; persisted false means the window close button
  /// really quits.
  final bool closeToTray;
  final ReminderStyle reminderStyle;

  /// FR-08: quiet hours suppress proactive prompting during the window.
  final QuietHoursPreference quietHours;

  factory ClearViewSettings.fromJson(Map<String, dynamic> json) {
    final styleName = json['reminderStyle'];
    final style = ReminderStyle.values.where((value) => value.name == styleName);
    final quietJson = json['quietHours'];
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
      quietHours: quietJson is Map<String, dynamic>
          ? QuietHoursPreference.fromJson(quietJson)
          : QuietHoursPreference.defaultPref,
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
        'quietHours': quietHours.toJson(),
      };

  List<String> validate() {
    final errors = <String>[];
    if (blinkRatePerMinute < 6 || blinkRatePerMinute > 8) {
      errors.add('blinkRatePerMinute must be between 6 and 8.');
    }
    if (breakIntervalMinutes < 5 || breakIntervalMinutes > 30) {
      errors.add('breakIntervalMinutes must be between 5 and 30.');
    }
    errors.addAll(quietHours.validate());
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
    QuietHoursPreference? quietHours,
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
        quietHours: quietHours ?? this.quietHours,
      );
}
