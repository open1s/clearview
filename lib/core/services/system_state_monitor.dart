import 'dart:async';

import '../platform/desktop_platform.dart';

/// Polls the minimum OS state needed for reminder decisions: whether another
/// fullscreen app is active, and whether the user has been away from the
/// machine. Reports transitions only, so consumers can suppress or re-anchor
/// schedules without duplicate events.
///
/// When the platform cannot report a signal, the monitor stays silent about
/// it (conservative fallback): no fullscreen and no away state is ever
/// claimed without an OS answer.
class SystemStateMonitor {
  SystemStateMonitor({
    required DesktopPlatform platform,
    required void Function(bool fullscreen) onFullscreenChanged,
    required void Function(bool away) onAwayChanged,
    this.onIdleSampled,
    this.pollInterval = const Duration(seconds: 5),
    this.idleThreshold = const Duration(minutes: 2),
  })  : _platform = platform,
        _onFullscreenChanged = onFullscreenChanged,
        _onAwayChanged = onAwayChanged;

  final DesktopPlatform _platform;
  final void Function(bool fullscreen) _onFullscreenChanged;
  final void Function(bool away) _onAwayChanged;

  /// Every idle poll, including `null` when the OS did not answer, so usage
  /// time can be accumulated from the same readings that drive away state.
  final void Function(Duration? idle)? onIdleSampled;
  final Duration pollInterval;
  final Duration idleThreshold;

  Timer? _timer;
  bool _fullscreen = false;
  bool _away = false;
  bool _disposed = false;

  bool get isFullscreen => _fullscreen;
  bool get isAway => _away;

  void start() {
    if (_disposed) throw StateError('SystemStateMonitor has been disposed.');
    if (_timer != null) return;
    _timer = Timer.periodic(pollInterval, (_) => _poll());
    unawaited(_poll());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _disposed = true;
    stop();
  }

  Future<void> _poll() async {
    if (_disposed || _timer == null) return;
    try {
      final fullscreen = await _platform.isFullscreenAppActive();
      if (_disposed || _timer == null) return;
      if (fullscreen != _fullscreen) {
        _fullscreen = fullscreen;
        _onFullscreenChanged(fullscreen);
      }
    } catch (_) {
      // Detection failure must not crash the app; keep the last known state.
    }
    try {
      final idle = await _platform.systemIdleTime();
      if (_disposed || _timer == null) return;
      onIdleSampled?.call(idle);
      if (idle == null) return;
      final away = idle >= idleThreshold;
      if (away != _away) {
        _away = away;
        _onAwayChanged(away);
      }
    } catch (_) {
      // Same conservative fallback for idle detection.
      if (!_disposed && _timer != null) onIdleSampled?.call(null);
    }
  }
}
