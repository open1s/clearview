import 'dart:async';

import '../models/clear_view_settings.dart';

enum ReminderKind { blinkCue, breakReminder }

/// Decides when blink cues and break reminders should fire, based on user
/// preferences and actual application state. Delivery is delegated to
/// [onReminder]; this class owns only scheduling, suppression, and deferral.
///
/// Recalculation never fires immediately: every schedule change re-anchors the
/// next reminder to a full interval from now, so restarts, settings changes,
/// and sleep/resume cannot produce duplicate reminders for the same interval.
class ReminderScheduler {
  ReminderScheduler({
    required void Function(ReminderKind kind) onReminder,
    DateTime Function()? now,
  })  : _onReminder = onReminder,
        _now = now ?? DateTime.now;

  final void Function(ReminderKind kind) _onReminder;
  final DateTime Function() _now;

  Timer? _blinkTimer;
  Timer? _breakTimer;
  ClearViewSettings _settings = const ClearViewSettings();
  DateTime? _nextBlinkAt;
  DateTime? _nextBreakAt;
  bool _sessionActive = false;
  bool _fullscreenActive = false;
  bool _userAway = false;
  bool _disposed = false;

  ClearViewSettings get settings => _settings;
  bool get isSessionActive => _sessionActive;

  void updateSettings(ClearViewSettings settings) {
    if (_disposed) throw StateError('ReminderScheduler has been disposed.');
    _settings = settings;
    _rescheduleFromNow();
  }

  void setSessionActive(bool active) {
    if (_disposed) throw StateError('ReminderScheduler has been disposed.');
    if (_sessionActive == active) return;
    _sessionActive = active;
    _rescheduleFromNow();
  }

  void setFullscreenActive(bool active) {
    if (_disposed) throw StateError('ReminderScheduler has been disposed.');
    if (_fullscreenActive == active) return;
    _fullscreenActive = active;
    _rescheduleFromNow();
  }

  /// True while OS idle detection says the user is away from the machine;
  /// reminders are pointless then and re-anchor to a full interval on return.
  void setUserAway(bool away) {
    if (_disposed) throw StateError('ReminderScheduler has been disposed.');
    if (_userAway == away) return;
    _userAway = away;
    _rescheduleFromNow();
  }

  /// Postpones every pending reminder to at least [minimumDelay] from now.
  void defer(Duration minimumDelay) {
    if (_disposed) throw StateError('ReminderScheduler has been disposed.');
    if (minimumDelay <= Duration.zero) return;
    final floor = _now().add(minimumDelay);
    if (_nextBlinkAt != null && _nextBlinkAt!.isBefore(floor)) {
      _nextBlinkAt = floor;
    }
    if (_nextBreakAt != null && _nextBreakAt!.isBefore(floor)) {
      _nextBreakAt = floor;
    }
    _scheduleBoth();
  }

  /// Re-anchors pending reminders to a full interval from now. Used after a
  /// sleep/resume gap so a stale timer cannot fire the instant the machine
  /// wakes.
  void reanchor() {
    if (_disposed) throw StateError('ReminderScheduler has been disposed.');
    _rescheduleFromNow();
  }

  void dispose() {
    _disposed = true;
    _blinkTimer?.cancel();
    _breakTimer?.cancel();
    _blinkTimer = null;
    _breakTimer = null;
  }

  bool get _suppressed =>
      _sessionActive ||
      _userAway ||
      (_fullscreenActive && _settings.pauseDuringFullscreen);

  Duration get _blinkInterval => Duration(
      microseconds: Duration.microsecondsPerMinute ~/ _settings.blinkRatePerMinute);

  Duration get _breakInterval =>
      Duration(minutes: _settings.breakIntervalMinutes);

  void _rescheduleFromNow() {
    if (_disposed) return;
    if (_suppressed) {
      _blinkTimer?.cancel();
      _breakTimer?.cancel();
      _blinkTimer = null;
      _breakTimer = null;
      return;
    }
    final now = _now();
    _nextBlinkAt =
        _settings.blinkRemindersEnabled ? now.add(_blinkInterval) : null;
    _nextBreakAt = now.add(_breakInterval);
    _scheduleBoth();
  }

  void _scheduleBoth() {
    _blinkTimer?.cancel();
    _breakTimer?.cancel();
    _blinkTimer = null;
    _breakTimer = null;
    if (_nextBlinkAt != null) {
      _blinkTimer = _schedule(ReminderKind.blinkCue, _nextBlinkAt!);
    }
    if (_nextBreakAt != null) {
      _breakTimer = _schedule(ReminderKind.breakReminder, _nextBreakAt!);
    }
  }

  Timer _schedule(ReminderKind kind, DateTime at) =>
      Timer(at.difference(_now()), () => _fire(kind));

  void _fire(ReminderKind kind) {
    if (_disposed || _suppressed) return;
    final interval =
        kind == ReminderKind.blinkCue ? _blinkInterval : _breakInterval;
    final next = _now().add(interval);
    if (kind == ReminderKind.blinkCue) {
      _nextBlinkAt = next;
      _blinkTimer = _schedule(kind, next);
    } else {
      _nextBreakAt = next;
      _breakTimer = _schedule(kind, next);
    }
    _onReminder(kind);
  }
}
