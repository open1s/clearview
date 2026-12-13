import 'session_timer.dart';

enum GuideStepType { lookFar, slowBlink, closeEyes, posture }

class GuideStep {
  const GuideStep({
    required this.type,
    required this.title,
    required this.instruction,
    this.purpose = '',
    required this.duration,
  });

  final GuideStepType type;
  final String title;

  /// Why this step exists, in plain non-clinical language (ux-guide §4.2).
  final String purpose;
  final String instruction;
  final Duration duration;
}

/// The default guided routine: look far, blink slowly, rest the eyes, then
/// relax the shoulders. Durations are product choices, not clinical
/// prescriptions.
const defaultEyeCareRoutine = [
  GuideStep(
    type: GuideStepType.lookFar,
    title: '远眺放松',
    purpose: '让眼睛从近处切换到远处，放松一下。',
    instruction: '看向窗外或房间最远处的物体，保持放松。',
    duration: Duration(seconds: 20),
  ),
  GuideStep(
    type: GuideStepType.slowBlink,
    title: '缓慢眨眼',
    purpose: '让眼睛保持湿润舒适。',
    instruction: '轻柔地缓慢眨眼 5 次，不用力。',
    duration: Duration(seconds: 10),
  ),
  GuideStep(
    type: GuideStepType.closeEyes,
    title: '闭眼休息',
    purpose: '给眼睛一段完全的放松。',
    instruction: '轻轻闭上眼睛，肩膀放松，做一次深呼吸。',
    duration: Duration(seconds: 15),
  ),
  GuideStep(
    type: GuideStepType.posture,
    title: '放松肩颈',
    purpose: '让长时间保持的坐姿松弛下来。',
    instruction: '坐直，让肩膀自然下沉，保持舒适的姿势片刻。',
    duration: Duration(seconds: 15),
  ),
];

/// Drives the guided eye-care routine: steps advance automatically when their
/// countdown reaches zero, so the user is led through the whole sequence
/// instead of watching a bare timer.
///
/// The engine owns no rendering; the UI reads the getters and rebuilds on
/// [onChanged]. A null [_timer] means "paused before the current step ever
/// ran", so resume() restarts the current step from [_remaining].
class EyeCareGuide {
  EyeCareGuide({
    required this.onChanged,
    this.steps = defaultEyeCareRoutine,
  }) : _remaining = steps.first.duration;

  final List<GuideStep> steps;
  final void Function() onChanged;

  SessionTimer? _timer;
  int _stepIndex = 0;
  Duration _remaining;

  /// Running time banked from closed segments (pause, skip, step completion).
  Duration _banked = Duration.zero;

  /// The [remaining] value at which the open running segment began; the open
  /// segment's consumed time is [_segmentStart] - [_remaining].
  Duration _segmentStart = Duration.zero;
  bool _started = false;
  bool _completed = false;
  bool _disposed = false;

  int get stepIndex => _stepIndex;
  int get totalSteps => steps.length;
  GuideStep get currentStep => steps[_stepIndex];
  Duration get remaining => _remaining;

  /// Time actually spent in the routine: closed running segments plus the
  /// open segment's consumed time. Paused stretches count for nothing, and a
  /// skipped step counts only for the time actually spent in it.
  Duration get elapsed {
    final open = _segmentStart - _remaining;
    return _banked + (open.isNegative ? Duration.zero : open);
  }

  bool get hasStarted => _started;
  bool get isRunning => _timer?.isRunning ?? false;
  bool get isCompleted => _completed;

  /// 0..1 progress through the current step.
  double get stepProgress {
    final duration = currentStep.duration;
    if (duration <= Duration.zero) return 1;
    return 1 - _remaining.inMicroseconds / duration.inMicroseconds;
  }

  void start() {
    _ensureUsable();
    if (_completed) return;
    _started = true;
    if (_timer == null) {
      _startStepTimer();
    } else {
      _openSegment();
      _timer!.resume();
    }
    onChanged();
  }

  void pause() {
    _ensureUsable();
    _closeSegment();
    _timer?.pause();
    onChanged();
  }

  /// Jumps to the next step immediately; skipping the last step completes
  /// the routine. Skipping while paused stays paused on the new step.
  void skipStep() {
    _ensureUsable();
    if (_completed) return;
    _closeSegment();
    _advance(wasRunning: isRunning);
  }

  void reset() {
    _ensureUsable();
    _timer?.dispose();
    _timer = null;
    _stepIndex = 0;
    _remaining = steps.first.duration;
    _banked = Duration.zero;
    _segmentStart = _remaining;
    _started = false;
    _completed = false;
    onChanged();
  }

  void dispose() {
    _disposed = true;
    _timer?.dispose();
    _timer = null;
  }

  void _ensureUsable() {
    if (_disposed) throw StateError('EyeCareGuide has been disposed.');
  }

  void _openSegment() => _segmentStart = _remaining;

  void _closeSegment() {
    final consumed = _segmentStart - _remaining;
    if (consumed > Duration.zero) _banked += consumed;
    _segmentStart = _remaining;
  }

  void _startStepTimer() {
    _timer?.dispose();
    _openSegment();
    _timer = SessionTimer(
      onTick: (remaining) {
        _remaining = remaining;
        onChanged();
      },
      // SessionTimer clears its own timer before invoking onComplete, so
      // isRunning is already false here; wasRunning carries the fact that a
      // running step just finished and the next one must start immediately.
      onComplete: () => _advance(wasRunning: true),
    )..start(currentStep.duration);
  }

  void _advance({required bool wasRunning}) {
    if (_disposed) return;
    if (_stepIndex >= steps.length - 1) {
      _closeSegment();
      _completed = true;
      _remaining = Duration.zero;
      _segmentStart = Duration.zero;
      _timer?.dispose();
      _timer = null;
      onChanged();
      return;
    }
    _closeSegment();
    _stepIndex += 1;
    _remaining = currentStep.duration;
    _openSegment();
    if (wasRunning) {
      _startStepTimer();
    } else {
      _timer?.dispose();
      _timer = null;
    }
    onChanged();
  }
}
