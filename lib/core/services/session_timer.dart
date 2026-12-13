import 'dart:async';

/// Countdown service independent from widget lifecycle and rendering.
class SessionTimer {
  SessionTimer({required this.onTick, required this.onComplete});

  final void Function(Duration remaining) onTick;
  final void Function() onComplete;
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _disposed = false;

  Duration get remaining => _remaining;
  bool get isRunning => _timer?.isActive ?? false;

  void start(Duration duration) {
    if (_disposed) throw StateError('SessionTimer has been disposed.');
    if (duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'Must be positive.');
    }
    _timer?.cancel();
    _remaining = duration;
    onTick(_remaining);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _remaining -= const Duration(seconds: 1);
      if (_remaining <= Duration.zero) {
        _remaining = Duration.zero;
        _timer?.cancel();
        _timer = null;
        onTick(_remaining);
        onComplete();
      } else {
        onTick(_remaining);
      }
    });
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
  }

  void resume() {
    if (_disposed) throw StateError('SessionTimer has been disposed.');
    if (_remaining > Duration.zero && !isRunning) start(_remaining);
  }

  void reset() {
    pause();
    _remaining = Duration.zero;
    onTick(_remaining);
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
  }
}
