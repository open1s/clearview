import 'package:flutter/foundation.dart';

/// Active computer-use time derived only from OS idle readings.
///
/// A poll whose idle time is below [awayThreshold] means someone is at the
/// machine: the time since the previous poll is credited as use. An idle time
/// at or above the threshold is away time — it is never credited, and it
/// counts as a rest for [continuousUse] because the eyes were off the screen.
/// A poll with no OS answer (`null`) credits nothing: "unknown" is never
/// turned into use time. No window titles, keystrokes, or app names are read.
class UsageTimeTracker extends ChangeNotifier {
  UsageTimeTracker({
    DateTime Function()? clock,
    this.awayThreshold = const Duration(minutes: 2),
    this.sampleGapLimit = const Duration(seconds: 30),
    this.onResumeFromGap,
  })  : _clock = clock ?? DateTime.now,
        _dayKey = dayKeyOf((clock ?? DateTime.now)()) {
    _displayKey = _computeDisplayKey();
  }

  final DateTime Function() _clock;

  /// Idle time at or above this means the person stepped away.
  final Duration awayThreshold;

  /// A gap between samples longer than this means the machine slept or the
  /// process was suspended: the gap is rest, never credited as use.
  final Duration sampleGapLimit;

  /// Fires after a sample gap so reminder schedules re-anchor instead of
  /// firing a stale timer the moment the machine wakes.
  final VoidCallback? onResumeFromGap;

  DateTime? _lastSampleAt;
  String _dayKey;
  Duration _activeToday = Duration.zero;
  Duration _continuousUse = Duration.zero;
  bool _away = false;
  bool _hasSignal = false;
  String _displayKey = '';

  /// Total active use on the current local day.
  Duration get activeToday => _activeToday;

  /// Unbroken active use since the last rest (away time, sample gap, or a
  /// completed break routine).
  Duration get continuousUse => _continuousUse;

  bool get isAway => _away;

  /// True once the OS reported an idle reading; false means usage monitoring
  /// is unavailable and the UI must not show numbers.
  bool get hasSignal => _hasSignal;

  /// Local day the totals belong to, formatted `yyyy-MM-dd`.
  String get dayKey => _dayKey;

  static String dayKeyOf(DateTime at) =>
      '${at.year.toString().padLeft(4, '0')}-'
      '${at.month.toString().padLeft(2, '0')}-'
      '${at.day.toString().padLeft(2, '0')}';

  /// Seeds today's total from storage before the first live sample. Ignored
  /// when the stored day no longer matches the clock.
  void restoreToday(Duration active) {
    if (active <= Duration.zero) return;
    if (_dayKey != dayKeyOf(_clock())) return;
    _activeToday = active;
    _displayKey = _computeDisplayKey();
  }

  /// Feeds one idle reading from the OS; [idle] is the time since the last
  /// user input, or null when the OS did not answer.
  void recordIdle(Duration? idle) {
    final now = _clock();
    final rolled = _rollDayIfNeeded(now);
    if (idle == null) {
      if (rolled) _notifyIfChanged();
      return;
    }

    final previous = _lastSampleAt;
    _lastSampleAt = now;
    _hasSignal = true;

    if (idle >= awayThreshold) {
      _away = true;
      _continuousUse = Duration.zero;
      _notifyIfChanged();
      return;
    }

    final delta = previous == null ? Duration.zero : now.difference(previous);
    if (delta > sampleGapLimit) {
      // Sleep or suspension: eyes rested, and the gap is not credited.
      _away = false;
      _continuousUse = Duration.zero;
      onResumeFromGap?.call();
      _notifyIfChanged();
      return;
    }

    if (delta > Duration.zero) {
      _activeToday += delta;
      _continuousUse += delta;
    }
    _away = false;
    _notifyIfChanged();
  }

  /// A completed break routine resets the continuous-use stretch.
  void noteBreakCompleted() {
    if (_continuousUse == Duration.zero) return;
    _continuousUse = Duration.zero;
    _notifyIfChanged();
  }

  bool _rollDayIfNeeded(DateTime now) {
    final key = dayKeyOf(now);
    if (key == _dayKey) return false;
    _dayKey = key;
    _activeToday = Duration.zero;
    return true;
  }

  String _computeDisplayKey() => '$_dayKey|$_away|$_hasSignal|'
      '${_activeToday.inMinutes}|${_continuousUse.inMinutes}';

  /// Notifies only when a displayed value changed, so the five-second poll
  /// does not rebuild listeners on every sample.
  void _notifyIfChanged() {
    final key = _computeDisplayKey();
    if (key == _displayKey) return;
    _displayKey = key;
    notifyListeners();
  }
}
