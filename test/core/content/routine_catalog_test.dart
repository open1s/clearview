import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/content/routine_catalog.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/services/eye_care_guide.dart';

void main() {
  group('routine schema validation (FR-05)', () {
    test('every shipped routine is valid and production-ready', () {
      expect(shippedRoutines, isNotEmpty);
      for (final routine in shippedRoutines) {
        expect(routine.validate(), isEmpty,
            reason: '${routine.name} must pass schema validation');
        expect(routine.provenance.isProductionReady, isTrue,
            reason: '${routine.name} cannot ship without provenance + review');
      }
    });

    test('missing provenance fields fail validation', () {
      const routine = GuideRoutine(
        name: '未评审例程',
        purpose: '测试用',
        steps: [
          GuideStep(
            type: GuideStepType.lookFar,
            title: '远眺',
            instruction: '看向远处。',
            duration: Duration(seconds: 10),
          ),
        ],
        eventType: UsageEventType.breakCompleted,
        provenance: RoutineProvenance(
          source: '',
          contentVersion: 0,
          reviewStatus: ContentReviewStatus.draft,
        ),
      );
      final errors = routine.validate();
      expect(errors, contains('source must not be empty.'));
      expect(errors, contains('contentVersion must be at least 1.'));
      expect(routine.isValid, isFalse);
    });

    test('approved status without review dates fails validation', () {
      const routine = GuideRoutine(
        name: '缺日期例程',
        purpose: '测试用',
        steps: [
          GuideStep(
            type: GuideStepType.lookFar,
            title: '远眺',
            instruction: '看向远处。',
            duration: Duration(seconds: 10),
          ),
        ],
        eventType: UsageEventType.breakCompleted,
        provenance: RoutineProvenance(
          source: '内部评审',
          contentVersion: 1,
          reviewStatus: ContentReviewStatus.approved,
        ),
      );
      expect(routine.validate(), contains('approved routines need a contentReviewedAt date.'));
      expect(routine.validate(), contains('approved routines need an accessibilityReviewedAt date.'));
      expect(routine.provenance.isProductionReady, isFalse);
    });

    test('empty or malformed steps fail validation', () {
      const empty = GuideRoutine(
        name: '空例程',
        purpose: '测试用',
        steps: [],
        eventType: UsageEventType.breakCompleted,
        provenance: RoutineProvenance(
          source: '内部评审',
          contentVersion: 1,
          reviewStatus: ContentReviewStatus.draft,
        ),
      );
      expect(empty.validate(), contains('routine must have at least one step.'));

      const malformed = GuideRoutine(
        name: '坏步骤例程',
        purpose: '测试用',
        steps: [
          GuideStep(
            type: GuideStepType.lookFar,
            title: ' ',
            instruction: '',
            duration: Duration.zero,
          ),
        ],
        eventType: UsageEventType.breakCompleted,
        provenance: RoutineProvenance(
          source: '内部评审',
          contentVersion: 1,
          reviewStatus: ContentReviewStatus.draft,
        ),
      );
      final errors = malformed.validate();
      expect(errors, contains('step 1 needs a title and an instruction.'));
      expect(errors, contains('step 1 duration must be positive.'));
    });

    test('the micro-break is a single reviewed 20-second look-far step', () {
      expect(microBreakRoutine.validate(), isEmpty);
      expect(microBreakRoutine.provenance.isProductionReady, isTrue);
      expect(microBreakRoutine.steps, hasLength(1));
      expect(microBreakRoutine.steps.single.type, GuideStepType.lookFar);
      expect(microBreakRoutine.totalDuration, const Duration(seconds: 20));
      expect(microBreakRoutine.eventType, UsageEventType.breakCompleted);
    });

    test('review dates parse from ISO strings', () {
      expect(breakRoutine.provenance.contentReviewedAt, DateTime(2025, 1, 20));
      expect(
          breakRoutine.provenance.accessibilityReviewedAt, DateTime(2025, 1, 20));
    });
  });
}
