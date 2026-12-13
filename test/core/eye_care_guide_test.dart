import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/services/eye_care_guide.dart';

void main() {
  test('steps advance automatically through the whole routine', () {
    fakeAsync((async) {
      var changes = 0;
      final guide = EyeCareGuide(onChanged: () => changes++);
      guide.start();

      expect(guide.currentStep.title, '远眺放松');
      expect(guide.remaining, const Duration(seconds: 20));
      expect(guide.isRunning, isTrue);

      async.elapse(const Duration(seconds: 20));
      expect(guide.currentStep.title, '缓慢眨眼');
      expect(guide.remaining, const Duration(seconds: 10));

      async.elapse(const Duration(seconds: 10));
      expect(guide.currentStep.title, '闭眼休息');

      async.elapse(const Duration(seconds: 15));
      expect(guide.currentStep.title, '放松肩颈');

      async.elapse(const Duration(seconds: 15));
      expect(guide.isCompleted, isTrue);
      expect(guide.isRunning, isFalse);
      expect(changes, greaterThan(0));
    });
  });

  test('pause freezes the step; resume continues it', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      async.elapse(const Duration(seconds: 5));
      guide.pause();
      expect(guide.remaining, const Duration(seconds: 15));

      async.elapse(const Duration(seconds: 30));
      expect(guide.remaining, const Duration(seconds: 15));
      expect(guide.currentStep.title, '远眺放松');

      guide.start();
      async.elapse(const Duration(seconds: 15));
      expect(guide.currentStep.title, '缓慢眨眼');
    });
  });

  test('skipStep jumps ahead and skipping the last step completes', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      guide.skipStep();
      expect(guide.currentStep.title, '缓慢眨眼');
      expect(guide.remaining, const Duration(seconds: 10));
      expect(guide.isRunning, isTrue);

      guide.skipStep();
      guide.skipStep();
      expect(guide.currentStep.title, '放松肩颈');
      guide.skipStep();
      expect(guide.isCompleted, isTrue);
    });
  });

  test('skipStep while paused advances but stays paused', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      guide.pause();
      guide.skipStep();

      expect(guide.currentStep.title, '缓慢眨眼');
      expect(guide.remaining, const Duration(seconds: 10));
      expect(guide.isRunning, isFalse);

      async.elapse(const Duration(seconds: 10));
      expect(guide.remaining, const Duration(seconds: 10));

      guide.start();
      async.elapse(const Duration(seconds: 10));
      expect(guide.currentStep.title, '闭眼休息');
    });
  });

  test('reset returns to the first step and allows a fresh run', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      async.elapse(const Duration(seconds: 25));
      expect(guide.currentStep.title, '缓慢眨眼');

      guide.reset();
      expect(guide.currentStep.title, '远眺放松');
      expect(guide.remaining, const Duration(seconds: 20));
      expect(guide.hasStarted, isFalse);
      expect(guide.isRunning, isFalse);

      guide.start();
      async.elapse(const Duration(seconds: 1));
      expect(guide.remaining, const Duration(seconds: 19));
    });
  });

  test('start after completion does nothing until reset', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      async.elapse(const Duration(seconds: 60));
      expect(guide.isCompleted, isTrue);

      guide.start();
      expect(guide.isCompleted, isTrue);
      expect(guide.isRunning, isFalse);

      guide.reset();
      guide.start();
      expect(guide.isRunning, isTrue);
      expect(guide.currentStep.title, '远眺放松');
    });
  });

  test('stepProgress moves from zero to one within a step', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      expect(guide.stepProgress, 0);
      async.elapse(const Duration(seconds: 10));
      expect(guide.stepProgress, closeTo(0.5, 0.01));
    });
  });

  test('elapsed banks a partially run step when it is skipped', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      async.elapse(const Duration(seconds: 7));
      expect(guide.elapsed, const Duration(seconds: 7));

      guide.skipStep();
      expect(guide.elapsed, const Duration(seconds: 7));

      async.elapse(const Duration(seconds: 5));
      guide.skipStep();
      expect(guide.elapsed, const Duration(seconds: 12));

      guide.skipStep();
      expect(guide.elapsed, const Duration(seconds: 12));

      async.elapse(const Duration(seconds: 15));
      expect(guide.isCompleted, isTrue);
      expect(guide.elapsed, const Duration(seconds: 27));
    });
  });

  test('elapsed excludes paused time', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      async.elapse(const Duration(seconds: 5));
      guide.pause();
      async.elapse(const Duration(seconds: 30));
      expect(guide.elapsed, const Duration(seconds: 5));

      guide.start();
      async.elapse(const Duration(seconds: 15));
      expect(guide.elapsed, const Duration(seconds: 20));
      expect(guide.currentStep.title, '缓慢眨眼');
    });
  });

  test('dispose stops the timer and further calls throw', () {
    fakeAsync((async) {
      final guide = EyeCareGuide(onChanged: () {});
      guide.start();
      guide.dispose();
      async.elapse(const Duration(seconds: 30));
      expect(guide.isRunning, isFalse);
      expect(() => guide.start(), throwsStateError);
    });
  });
}
