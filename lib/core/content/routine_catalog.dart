import '../models/usage_event.dart';
import '../services/eye_care_guide.dart';

/// Where a routine's content came from and where it stands in review
/// (FR-05). A routine without complete provenance can never be marked
/// production-ready.
enum ContentReviewStatus { draft, inReview, approved }

class RoutineProvenance {
  const RoutineProvenance({
    required this.source,
    required this.contentVersion,
    required this.reviewStatus,
    this.contentReviewedAtIso,
    this.accessibilityReviewedAtIso,
  });

  /// Human-readable origin of the content, e.g. the internal review that
  /// approved it. Not a clinical citation.
  final String source;

  /// Bumped whenever the step content changes so maintainers can tell
  /// revisions apart.
  final int contentVersion;
  final ContentReviewStatus reviewStatus;

  /// ISO-8601 review dates so const catalog definitions stay const.
  final String? contentReviewedAtIso;
  final String? accessibilityReviewedAtIso;

  DateTime? get contentReviewedAt => _parseDate(contentReviewedAtIso);
  DateTime? get accessibilityReviewedAt => _parseDate(accessibilityReviewedAtIso);

  bool get isProductionReady =>
      reviewStatus == ContentReviewStatus.approved &&
      contentReviewedAt != null &&
      accessibilityReviewedAt != null;

  static DateTime? _parseDate(String? iso) =>
      iso == null ? null : DateTime.parse(iso);

  /// Automated schema validation (FR-05): provenance and review metadata are
  /// mandatory; dates are required once a review has passed.
  List<String> validate() {
    final errors = <String>[];
    if (source.trim().isEmpty) {
      errors.add('source must not be empty.');
    }
    if (contentVersion < 1) {
      errors.add('contentVersion must be at least 1.');
    }
    if (reviewStatus == ContentReviewStatus.approved) {
      if (contentReviewedAt == null) {
        errors.add('approved routines need a contentReviewedAt date.');
      }
      if (accessibilityReviewedAt == null) {
        errors.add('approved routines need an accessibilityReviewedAt date.');
      }
    }
    return errors;
  }
}

/// A curated guided routine: content separate from the execution state
/// machine (FR-05). Durations are product defaults, not clinical
/// prescriptions.
class GuideRoutine {
  const GuideRoutine({
    required this.name,
    required this.purpose,
    required this.steps,
    required this.eventType,
    required this.provenance,
    this.note,
  });

  final String name;
  final String purpose;
  final List<GuideStep> steps;
  final UsageEventType eventType;
  final RoutineProvenance provenance;

  /// Optional safety/honesty note shown as meta text (ux-guide §7).
  final String? note;

  Duration get totalDuration =>
      steps.fold(Duration.zero, (total, step) => total + step.duration);

  /// Full schema validation: provenance metadata plus per-step sanity
  /// (non-empty text, positive durations, no empty routine).
  List<String> validate() {
    final errors = [...provenance.validate()];
    if (steps.isEmpty) {
      errors.add('routine must have at least one step.');
    }
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      if (step.title.trim().isEmpty || step.instruction.trim().isEmpty) {
        errors.add('step ${i + 1} needs a title and an instruction.');
      }
      if (step.duration <= Duration.zero) {
        errors.add('step ${i + 1} duration must be positive.');
      }
    }
    return errors;
  }

  bool get isValid => validate().isEmpty;
}

const _breakProvenance = RoutineProvenance(
  source: 'ClearView 内部内容评审（2025-01），低风险通用休息习惯',
  contentVersion: 2,
  reviewStatus: ContentReviewStatus.approved,
  contentReviewedAtIso: '2025-01-20',
  accessibilityReviewedAtIso: '2025-01-20',
);

const _trainingProvenance = RoutineProvenance(
  source: 'ClearView 内部内容评审（2025-01），低风险通用眨眼习惯',
  contentVersion: 2,
  reviewStatus: ContentReviewStatus.approved,
  contentReviewedAtIso: '2025-01-20',
  accessibilityReviewedAtIso: '2025-01-20',
);

const breakRoutine = GuideRoutine(
  name: '远眺休息',
  purpose: '离开屏幕片刻，让眼睛看看远处。',
  steps: defaultEyeCareRoutine,
  eventType: UsageEventType.breakCompleted,
  provenance: _breakProvenance,
);

const blinkTrainingRoutine = GuideRoutine(
  name: '眨眼训练',
  purpose: '跟随三个阶段的节奏，自然地眨眼与放松。',
  steps: [
    GuideStep(
      type: GuideStepType.slowBlink,
      title: '自然眨眼',
      purpose: '先让眨眼回到自然的节奏。',
      instruction: '轻柔地自然眨眼，不用力、不加速。',
      duration: Duration(seconds: 30),
    ),
    GuideStep(
      type: GuideStepType.slowBlink,
      title: '轻柔完整眨眼',
      purpose: '让上下眼睑完整闭合，眼睛更舒适。',
      instruction: '缓慢地做完整眨眼，感受眼睑轻轻合上。',
      duration: Duration(seconds: 60),
    ),
    GuideStep(
      type: GuideStepType.closeEyes,
      title: '自然恢复',
      purpose: '最后让眼睛安静地休息片刻。',
      instruction: '轻轻闭上眼睛，肩膀放松，保持呼吸平稳。',
      duration: Duration(seconds: 30),
    ),
  ],
  eventType: UsageEventType.blinkTrainingCompleted,
  provenance: _trainingProvenance,
  note: '全程约 2 分钟；保持自然、轻柔，不要用力挤眼。',
);

const _microProvenance = RoutineProvenance(
  source: 'ClearView 内部内容评审（2025-01），20-20-20 通用用眼习惯',
  contentVersion: 1,
  reviewStatus: ContentReviewStatus.approved,
  contentReviewedAtIso: '2025-01-20',
  accessibilityReviewedAtIso: '2025-01-20',
);

/// The 20-20-20 micro-break: one 20-second look-far step small enough to run
/// inside a work pause. It is presented as the floating micro-break card
/// while the user keeps their place, records the same [UsageEventType.breakCompleted]
/// signal as the full break routine, and is intentionally not part of
/// [shippedRoutines]: the training library lists full guided routines only.
const microBreakRoutine = GuideRoutine(
  name: '20 秒远眺',
  purpose: '不离开手头的工作，看向 20 英尺（约 6 米）之外的远处 20 秒。',
  steps: [
    GuideStep(
      type: GuideStepType.lookFar,
      title: '远眺 20 秒',
      purpose: '20-20-20：每近距离用眼 20 分钟，看远处 20 秒。',
      instruction: '把视线移到窗外或房间最远处，保持放松 20 秒。',
      duration: Duration(seconds: 20),
    ),
  ],
  eventType: UsageEventType.breakCompleted,
  provenance: _microProvenance,
);

/// Every routine the product may present. Adding a routine here without
/// complete provenance fails the catalog validation test.
const shippedRoutines = [breakRoutine, blinkTrainingRoutine];
