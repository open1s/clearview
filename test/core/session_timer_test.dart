import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/services/session_timer.dart';

void main() {
  test('rejects non-positive durations', () {
    final timer = SessionTimer(onTick: (_) {}, onComplete: () {});
    expect(() => timer.start(Duration.zero), throwsArgumentError);
    timer.dispose();
  });

  test('reset cancels and clears the timer', () {
    final timer = SessionTimer(onTick: (_) {}, onComplete: () {});
    timer.start(const Duration(seconds: 20));
    timer.reset();
    expect(timer.remaining, Duration.zero);
    expect(timer.isRunning, isFalse);
    timer.dispose();
  });

  test('cannot start after disposal', () {
    final timer = SessionTimer(onTick: (_) {}, onComplete: () {});
    timer.dispose();
    expect(() => timer.start(const Duration(seconds: 1)), throwsStateError);
  });
}
