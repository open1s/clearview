import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/services/eye_care_guide.dart';
import 'package:clearview/core/services/master_lesson.dart';

GuideStep _step(GuideStepType type, {required int seconds}) => GuideStep(
      type: type,
      title: '步骤',
      instruction: '跟着做',
      duration: Duration(seconds: seconds),
    );

/// Cue at [elapsed] into a step of [seconds] total, i.e. remaining = total - elapsed.
MasterCue _cueAt(GuideStepType type, {required int seconds, required double elapsed}) =>
    MasterLesson.cueFor(
      step: _step(type, seconds: seconds),
      remaining: Duration(milliseconds: (seconds * 1000 - elapsed * 1000).round()),
    );

void main() {
  group('MasterLesson.cueFor', () {
    test('look far opens with a demonstration, then holds the gaze without a repetition counter', () {
      final start = _cueAt(GuideStepType.lookFar, seconds: 20, elapsed: 0);
      expect(start.beat, MasterBeat.demonstrate);
      expect(start.cue, '望向远处');
      expect(start.repetitions, 0);
      expect(start.repetition, 0);
      expect(start.cycleProgress, 0);
      expect(start.eyelidOpenness, 1);

      final halfwayDemo = _cueAt(GuideStepType.lookFar, seconds: 20, elapsed: 1.5);
      expect(halfwayDemo.beat, MasterBeat.demonstrate);
      expect(halfwayDemo.cycleProgress, closeTo(0.5, 1e-6));

      final holding = _cueAt(GuideStepType.lookFar, seconds: 20, elapsed: 10);
      expect(holding.beat, MasterBeat.follow);
      expect(holding.repetitions, 0);
      expect(holding.repetition, 0);
      expect(holding.line, '跟上我的方向，眼睛放软，不用盯着某一个点。');
      expect(holding.inhale, greaterThan(0.8));

      final closing = _cueAt(GuideStepType.lookFar, seconds: 20, elapsed: 19.5);
      expect(closing.beat, MasterBeat.praise);
      expect(closing.line, '就是这样，让远处慢慢替你松开。');
    });

    test('slow blink turns the countdown into a repeating blink the user can mirror', () {
      // 20 s: 4 s demo, then 4 s cycles.
      final demo = _cueAt(GuideStepType.slowBlink, seconds: 20, elapsed: 1);
      expect(demo.beat, MasterBeat.demonstrate);
      expect(demo.cue, '合上');
      expect(demo.eyelidOpenness, closeTo(0.5, 1e-6));
      expect(demo.line, '看我的节奏：眼皮慢慢合上，再轻轻打开。');

      final firstOpen = _cueAt(GuideStepType.slowBlink, seconds: 20, elapsed: 4);
      expect(firstOpen.beat, MasterBeat.follow);
      expect(firstOpen.repetition, 1);
      expect(firstOpen.repetitions, 4);
      expect(firstOpen.cue, '合上');
      expect(firstOpen.eyelidOpenness, 1);

      final midBlink = _cueAt(GuideStepType.slowBlink, seconds: 20, elapsed: 6);
      expect(midBlink.repetition, 1);
      expect(midBlink.cue, '打开');
      expect(midBlink.eyelidOpenness, 0);
      expect(midBlink.line, '跟我一起，第 1 次——合上，打开。');

      final second = _cueAt(GuideStepType.slowBlink, seconds: 20, elapsed: 8);
      expect(second.repetition, 2);
      expect(second.cycleProgress, 0);
      expect(second.line, '跟我一起，第 2 次——合上，打开。');

      final lastOne = _cueAt(GuideStepType.slowBlink, seconds: 20, elapsed: 18);
      expect(lastOne.repetition, 4);
      expect(lastOne.beat, MasterBeat.praise);
      expect(lastOne.line, '节奏稳了，最后一下，慢一点。');
    });

    test('closed eyes teaches a breath: lid closes on the demonstration and the breath paces the user', () {
      // 15 s: 4 s demo, then one 11 s breath cycle.
      final demo = _cueAt(GuideStepType.closeEyes, seconds: 15, elapsed: 0);
      expect(demo.beat, MasterBeat.demonstrate);
      expect(demo.eyelidOpenness, 1);
      expect(demo.line, '像我这样，让眼皮轻轻合上，不使劲。');

      final closingLid = _cueAt(GuideStepType.closeEyes, seconds: 15, elapsed: 2.4);
      expect(closingLid.eyelidOpenness, 0);

      final inhaling = _cueAt(GuideStepType.closeEyes, seconds: 15, elapsed: 4);
      expect(inhaling.beat, MasterBeat.follow);
      expect(inhaling.repetition, 1);
      expect(inhaling.repetitions, 1);
      expect(inhaling.eyelidOpenness, 0);
      expect(inhaling.cue, '吸气');
      expect(inhaling.inhale, 0);
      expect(inhaling.line, '跟着我的呼吸：吸气……呼气……');

      final exhaling = _cueAt(GuideStepType.closeEyes, seconds: 15, elapsed: 8.4);
      expect(exhaling.cue, '呼气');
      expect(exhaling.inhale, closeTo(1.0, 1e-6));

      final settled = _cueAt(GuideStepType.closeEyes, seconds: 15, elapsed: 12);
      expect(settled.beat, MasterBeat.praise);
      expect(settled.line, '很好，就保持这样，什么都不用做。');
    });

    test('posture lifts on the inhale and sinks on the exhale', () {
      final rising = _cueAt(GuideStepType.posture, seconds: 15, elapsed: 6.2);
      expect(rising.cue, '吸气');
      expect(rising.inhale, closeTo(0.5, 1e-6));

      final sinking = _cueAt(GuideStepType.posture, seconds: 15, elapsed: 12.8);
      expect(sinking.cue, '呼气');
      expect(sinking.inhale, closeTo(1 - (0.8 - 0.4) / 0.6, 1e-6));

      final closing = _cueAt(GuideStepType.posture, seconds: 15, elapsed: 13);
      expect(closing.beat, MasterBeat.praise);
      expect(closing.line, '肩颈松开了，就停在这个位置。');
    });

    test('a short step still demonstrates briefly and leaves the rest to following', () {
      final demo = _cueAt(GuideStepType.slowBlink, seconds: 4, elapsed: 0.6);
      expect(demo.beat, MasterBeat.demonstrate);

      final following = _cueAt(GuideStepType.slowBlink, seconds: 4, elapsed: 1.2);
      expect(following.beat, MasterBeat.follow);
      expect(following.repetitions, 1);
      expect(following.repetition, 1);

      final end = _cueAt(GuideStepType.slowBlink, seconds: 4, elapsed: 4);
      expect(end.beat, MasterBeat.praise);
      expect(end.cycleProgress, 1);
    });

    test('remaining beyond the step length clamps to the very start', () {
      final cue = MasterLesson.cueFor(
        step: _step(GuideStepType.slowBlink, seconds: 10),
        remaining: const Duration(seconds: 99),
      );
      expect(cue.beat, MasterBeat.demonstrate);
      expect(cue.cycleProgress, 0);
    });

    test('a zero-length step settles calmly instead of dividing by zero', () {
      final cue = MasterLesson.cueFor(
        step: _step(GuideStepType.posture, seconds: 0),
        remaining: Duration.zero,
      );
      expect(cue.beat, MasterBeat.praise);
      expect(cue.cycleProgress, 1);
    });

    test('pause is expressed by a frozen remaining time, so the cue freezes with it', () {
      final step = _step(GuideStepType.closeEyes, seconds: 15);
      const frozen = Duration(seconds: 9);
      final first = MasterLesson.cueFor(step: step, remaining: frozen);
      final second = MasterLesson.cueFor(step: step, remaining: frozen);
      expect(first.beat, second.beat);
      expect(first.repetition, second.repetition);
      expect(first.cycleProgress, second.cycleProgress);
      expect(first.line, second.line);
    });

    test('the opening line names the step before the demonstration', () {
      final step = _step(GuideStepType.lookFar, seconds: 20);
      final line = MasterLesson.openingLine(step);
      expect(line, contains('步骤'));
      expect(line, contains('先看我一回'));
    });
  });
}
