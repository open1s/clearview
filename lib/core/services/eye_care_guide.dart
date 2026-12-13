import 'session_timer.dart';

enum GuideStepType { lookFar, slowBlink, closeEyes, eyeRoll }

class GuideStep {
  const GuideStep({
    required this.type,
    required this.title,
    required this.instruction,
    required this.duration,
  });

  final GuideStepType type;
  final String title;
  final String instruction;
  final Duration duration;
}

/// The default guided routine: look far, blink slowly, rest the eyes, roll
/// them. Durations are product choices, not clinical prescriptions.
const defaultEyeCareRoutine = [
  GuideStep(
    type: GuideStepType.lookFar,
    title: '远眺放松',
    instruction: '看向窗外或房间最远处的物体，让眼部肌肉松弛下来。',
    duration: Duration(seconds: 20),
  ),
  GuideStep(
    type: GuideStepType.slowBlink,
    title: '缓慢眨眼',
    instruction: '轻柔地缓慢眨眼 5 次，让泪膜均匀覆盖眼睛表面。',
    duration: Duration(seconds: 10),
  ),
  GuideStep(
    type: GuideStepType.closeEyes,
    title: '闭眼休息',
    instruction: '轻轻闭上眼睛，肩膀放松，做一次深呼吸。',
    duration: Duration(seconds: 15),
  ),
  GuideStep(
    type: GuideStepType.eyeRoll,
    title: '转动眼球',
    instruction: '缓慢转动眼球：上 → 右 → 下 → 左，画一个完整的圆。',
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
  bool _started = false;
  bool _completed = false;
  bool _disposed = false;

  int get stepIndex => _stepIndex;
  int get totalSteps => steps.length;
  GuideStep get currentStep => steps[_stepIndex];
  Duration get remaining => _remaining;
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
      _timer!.resume();
    }
    onChanged();
  }

  void pause() {
    _ensureUsable();
    _timer?.pause();
    onChanged();
  }

  /// Jumps to the next step immediately; skipping the last step completes
  /// the routine. Skipping while paused stays paused on the new step.
  void skipStep() {
    _ensureUsable();
    if (_completed) return;
    _advance();
  }

  void reset() {
    _ensureUsable();
    _timer?.dispose();
    _timer = null;
    _stepIndex = 0;
    _remaining = steps.first.duration;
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

  void _startStepTimer() {
    _timer?.dispose();
    _timer = SessionTimer(
      onTick: (remaining) {
        _remaining = remaining;
        onChanged();
      },
      onComplete: _advance,
    )..start(currentStep.duration);
  }

  void _advance() {
    if (_disposed) return;
    if (_stepIndex >= steps.length - 1) {
      _completed = true;
      _remaining = Duration.zero;
      _timer?.dispose();
      _timer = null;
      onChanged();
      return;
    }
    _stepIndex += 1;
    _remaining = currentStep.duration;
    if (isRunning) {
      _startStepTimer();
    } else {
      _timer?.dispose();
      _timer = null;
    }
    onChanged();
  }
}
