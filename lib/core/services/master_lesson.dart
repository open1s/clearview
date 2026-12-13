import 'dart:math' as math;

import 'eye_care_guide.dart';

/// The part of the teaching rhythm the master is in for the current step.
enum MasterBeat {
  /// The master performs one repetition first, so the user can watch it.
  demonstrate,

  /// The user mirrors the master's rhythm.
  follow,

  /// The closing repetition: the master slows the cue down and settles the step.
  praise,
}

/// How one [GuideStepType] is taught: one demonstration, then a repeating
/// movement cycle the user can follow.
///
/// The timings are product rhythm choices (a comfortable pace to mirror), not
/// clinical prescriptions. [inhaleShare] splits a cycle into the "open / lift"
/// half and the "close / sink" half.
class MasterTempo {
  const MasterTempo({
    required this.demo,
    required this.cycle,
    required this.inhaleShare,
    this.cyclic = true,
  });

  final Duration demo;
  final Duration cycle;
  final double inhaleShare;

  /// Whether the step repeats a cycle. A continuous hold (look far) has no
  /// repetition counter: its ring tracks the whole hold instead.
  final bool cyclic;

  static MasterTempo of(GuideStepType type) => switch (type) {
        GuideStepType.lookFar => const MasterTempo(
            demo: Duration(seconds: 3),
            cycle: Duration(seconds: 6),
            inhaleShare: 0.5,
            cyclic: false,
          ),
        GuideStepType.slowBlink => const MasterTempo(
            demo: Duration(seconds: 4),
            cycle: Duration(seconds: 4),
            inhaleShare: 0.5,
          ),
        GuideStepType.closeEyes => const MasterTempo(
            demo: Duration(seconds: 4),
            cycle: Duration(seconds: 10),
            inhaleShare: 0.4,
          ),
        GuideStepType.posture => const MasterTempo(
            demo: Duration(seconds: 4),
            cycle: Duration(seconds: 10),
            inhaleShare: 0.4,
          ),
      };
}

/// One frame of teaching, derived purely from where the step stands. The page
/// renders it; it never decides timing on its own.
class MasterCue {
  const MasterCue({
    required this.beat,
    required this.repetition,
    required this.repetitions,
    required this.cycleProgress,
    required this.cue,
    required this.line,
    required this.eyelidOpenness,
    required this.inhale,
  });

  final MasterBeat beat;

  /// 1-based index of the current repetition; 0 while demonstrating or when
  /// the step is a continuous hold.
  final int repetition;

  /// Total repetitions of the follow phase; 0 for a continuous hold.
  final int repetitions;

  /// 0..1 progress within the current repetition (or through the hold).
  final double cycleProgress;

  /// The short action word the user follows right now: 合上 / 打开 / 吸气 /
  /// 呼气 / 望向远处.
  final String cue;

  /// What the master says, as a caption.
  final String line;

  /// 1 = eyes open, 0 = softly closed, for the master figure.
  final double eyelidOpenness;

  /// 0..1 breath fullness driving the figure's shoulders and the breath orb.
  final double inhale;
}

/// The "master in the room" teaching script for the eye-care routines.
///
/// It is layered on top of [EyeCareGuide] rather than replacing it: the guide
/// keeps the real step clock, this only turns "time left in the step" into a
/// rhythm a person can watch and copy.
class MasterLesson {
  const MasterLesson._();

  /// Shown before the class starts.
  static const welcomeLine = '我会一步一步带你做。先看我示范，再跟着我的节奏来。';

  /// Shown on the completion recap.
  static const completionLine = '这一课你跟下来了。慢慢回到手头的事，记得常回来跟我练。';

  /// Opening line of the demonstration, naming the step so the user knows
  /// what is coming before the movement starts.
  static String openingLine(GuideStep step) => '这一步是「${step.title}」。${_line(step.type, MasterBeat.demonstrate, 0, 0)}';

  /// The cue for where a step currently stands.
  ///
  /// [remaining] is the guide's countdown for the current step; pausing the
  /// guide freezes it, which freezes the cue with it.
  static MasterCue cueFor({required GuideStep step, required Duration remaining}) {
    final tempo = MasterTempo.of(step.type);
    final totalMs = step.duration.inMilliseconds;
    if (totalMs <= 0) {
      return MasterCue(
        beat: MasterBeat.praise,
        repetition: 0,
        repetitions: 0,
        cycleProgress: 1,
        cue: _cueWord(step.type, 1, tempo.inhaleShare),
        line: _line(step.type, MasterBeat.praise, 0, 0),
        eyelidOpenness: _eyelid(step.type, MasterBeat.praise, 1),
        inhale: 0,
      );
    }

    final elapsedMs = (totalMs - remaining.inMilliseconds).clamp(0, totalMs);
    // A demonstration never takes more than a third of a short step; a step
    // that is cut short still leaves the user time to follow.
    final demoMs = math.min(tempo.demo.inMilliseconds, (totalMs * 0.3).floor());
    final followMs = totalMs - demoMs;

    final int repetitions;
    final double cycleMs;
    if (tempo.cyclic) {
      repetitions = math.max(1, (followMs / tempo.cycle.inMilliseconds).round());
      cycleMs = followMs / repetitions;
    } else {
      repetitions = 0;
      cycleMs = followMs.toDouble();
    }

    final MasterBeat beat;
    final int repetition;
    final double progress;
    if (elapsedMs < demoMs) {
      beat = MasterBeat.demonstrate;
      repetition = 0;
      progress = demoMs == 0 ? 0 : elapsedMs / demoMs;
    } else {
      final followElapsed = elapsedMs - demoMs;
      final index = repetitions == 0
          ? 0
          : math.min(repetitions - 1, (followElapsed / cycleMs).floor());
      final offset = followElapsed - index * cycleMs;
      progress = cycleMs == 0 ? 1 : (offset / cycleMs).clamp(0.0, 1.0);
      repetition = repetitions == 0 ? 0 : index + 1;
      final closing = repetitions == 0
          ? progress >= 0.8
          : repetition == repetitions && progress >= 0.5;
      beat = closing ? MasterBeat.praise : MasterBeat.follow;
    }

    return MasterCue(
      beat: beat,
      repetition: repetition,
      repetitions: repetitions,
      cycleProgress: progress,
      cue: _cueWord(step.type, progress, tempo.inhaleShare),
      line: _line(step.type, beat, repetition, repetitions),
      eyelidOpenness: _eyelid(step.type, beat, progress),
      inhale: _inhale(step.type, progress, tempo.inhaleShare),
    );
  }

  static String _cueWord(GuideStepType type, double progress, double inhaleShare) =>
      switch (type) {
        GuideStepType.lookFar => '望向远处',
        GuideStepType.slowBlink => progress < 0.5 ? '合上' : '打开',
        GuideStepType.closeEyes ||
        GuideStepType.posture =>
          progress < inhaleShare ? '吸气' : '呼气',
      };

  static String _line(
    GuideStepType type,
    MasterBeat beat,
    int repetition,
    int repetitions,
  ) =>
      switch (type) {
        GuideStepType.lookFar => switch (beat) {
            MasterBeat.demonstrate => '先看我一回：视线越过屏幕，落在最远的那一点。',
            MasterBeat.follow => '跟上我的方向，眼睛放软，不用盯着某一个点。',
            MasterBeat.praise => '就是这样，让远处慢慢替你松开。',
          },
        GuideStepType.slowBlink => switch (beat) {
            MasterBeat.demonstrate => '看我的节奏：眼皮慢慢合上，再轻轻打开。',
            MasterBeat.follow => repetitions > 1
                ? '跟我一起，第 $repetition 次——合上，打开。'
                : '现在跟我一起：合上，打开。',
            MasterBeat.praise => '节奏稳了，最后一下，慢一点。',
          },
        GuideStepType.closeEyes => switch (beat) {
            MasterBeat.demonstrate => '像我这样，让眼皮轻轻合上，不使劲。',
            MasterBeat.follow => '跟着我的呼吸：吸气……呼气……',
            MasterBeat.praise => '很好，就保持这样，什么都不用做。',
          },
        GuideStepType.posture => switch (beat) {
            MasterBeat.demonstrate => '看我：吸气时坐直，呼气时肩膀沉下去。',
            MasterBeat.follow => '跟我一起，把肩膀放下来，再低一点。',
            MasterBeat.praise => '肩颈松开了，就停在这个位置。',
          },
      };

  static double _eyelid(GuideStepType type, MasterBeat beat, double progress) =>
      switch (type) {
        // A full blink is one cycle: open at the ends, softly closed in the
        // middle, so watching the figure is watching the pace.
        GuideStepType.slowBlink => ((2 * progress) - 1).abs().clamp(0.0, 1.0),
        // The demonstration shows the eyelids closing, then they stay closed
        // for the user's turn.
        GuideStepType.closeEyes => beat == MasterBeat.demonstrate
            ? (1 - progress / 0.6).clamp(0.0, 1.0)
            : 0,
        GuideStepType.lookFar || GuideStepType.posture => 1,
      };

  static double _inhale(GuideStepType type, double progress, double inhaleShare) {
    if (type == GuideStepType.closeEyes || type == GuideStepType.posture) {
      final full = progress < inhaleShare
          ? progress / inhaleShare
          : 1 - (progress - inhaleShare) / (1 - inhaleShare);
      return full.clamp(0.0, 1.0);
    }
    // One gentle breath per cycle, starting empty.
    return 0.5 - 0.5 * math.cos(2 * math.pi * progress);
  }
}
