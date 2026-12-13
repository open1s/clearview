import '../content/routine_catalog.dart';
import '../models/clear_view_settings.dart';
import '../models/usage_event.dart';

/// Why the engine reached its decision; stable codes for tests and logs.
enum GuidanceReasonCode {
  /// A break is due: real elapsed time since the last recorded break.
  breakDue,

  /// A break is due: OS-measured continuous computer use reached the interval.
  activeUseDue,

  /// No break signal exists yet, so the reason is honestly schedule-based.
  scheduleOnly,

  /// Explicit none: the last break is still inside the configured interval.
  recentBreak,

  /// Explicit none: inside the configured quiet hours.
  quietHours,

  /// Explicit none: the user deferred and the window has not elapsed.
  deferred,

  /// Explicit none: the user dismissed this situation; a newer break re-opens it.
  dismissed,

  /// Explicit none: the user turned proactive guidance off (FR-08).
  autoGuideDisabled,
}

/// One recommendation with its honest, plain-language why-now reason.
class GuidanceRecommendation {
  const GuidanceRecommendation({required this.routine, required this.reason});

  final GuideRoutine routine;

  /// Never fabricated: schedule-only situations say 按你的休息计划 (FR-01).
  final String reason;
}

/// The single decision the engine exposes: one recommendation or an explicit
/// none, always with a deterministic reason (FR-02).
class GuidanceDecision {
  const GuidanceDecision({
    this.recommendation,
    required this.code,
    required this.reason,
    this.situationKey,
    this.isNewOffer = false,
    this.repromptDue = false,
  });

  final GuidanceRecommendation? recommendation;
  final GuidanceReasonCode code;
  final String reason;

  /// The last-break instant this decision was based on; the caller passes it
  /// back to [GuidanceEngine.noteOffered] so offers are keyed to situations.
  final DateTime? situationKey;

  /// True when this situation has not been offered yet; a surface records an
  /// `offered` event only for new offers (FR-06).
  final bool isNewOffer;

  /// True when the prompt cooldown since the last offer has elapsed with no
  /// user action; notification delivery may prompt again (FR-04).
  final bool repromptDue;

  bool get hasRecommendation => recommendation != null;
}

/// Quiet hours in minutes of day; a start after the end wraps past midnight.
class QuietHours {
  const QuietHours({
    required this.startMinuteOfDay,
    required this.endMinuteOfDay,
  });

  static const disabled =
      QuietHours(startMinuteOfDay: 0, endMinuteOfDay: 0);

  final int startMinuteOfDay;
  final int endMinuteOfDay;

  bool get isEnabled => startMinuteOfDay != endMinuteOfDay;

  bool isActive(DateTime now) {
    if (!isEnabled) return false;
    final minute = now.hour * 60 + now.minute;
    if (startMinuteOfDay < endMinuteOfDay) {
      return minute >= startMinuteOfDay && minute < endMinuteOfDay;
    }
    return minute >= startMinuteOfDay || minute < endMinuteOfDay;
  }
}

/// FR-02 guidance orchestration engine v1: evaluates preferences, recent
/// events, quiet hours, cooldowns and deferral into ONE decision. Policy
/// only — UI and OS notification delivery consume the decision and never
/// re-derive it. The engine reasons only over explicit settings and recorded
/// ClearView events; it never infers eye fatigue, gaze, or physiological
/// state.
class GuidanceEngine {
  GuidanceEngine({
    DateTime Function()? clock,
    this.quietHours = QuietHours.disabled,
    this.promptCooldown = const Duration(minutes: 5),
  }) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// FR-08: proactive prompting is gated on the user's explicit preference;
  /// when disabled the engine always selects an explicit none.
  bool autoGuideEnabled = true;

  QuietHours quietHours;
  final Duration promptCooldown;

  DateTime? _deferredUntil;

  /// The last-break instant at dismiss time; a NEWER break re-opens prompting.
  DateTime? _dismissedForLastBreak;
  bool _dismissedWithoutBreak = false;
  DateTime? _lastOfferedAt;
  DateTime? _lastOfferedKey;
  bool _awaitingUserAction = false;

  /// The most recent recorded break, or null when none exists.
  static DateTime? lastBreakOf(List<UsageEvent> events) {
    DateTime? lastBreak;
    for (final event in events) {
      if (event.type != UsageEventType.breakCompleted) continue;
      if (lastBreak == null || event.completedAt.isAfter(lastBreak)) {
        lastBreak = event.completedAt;
      }
    }
    return lastBreak;
  }

  /// Pure with respect to events and settings: state changes only through the
  /// note* methods, so the same inputs and state always yield the same
  /// decision (deterministic reasons for FR-02 testing).
  ///
  /// [activeUse] is OS-measured continuous computer use when the platform can
  /// report it. When present it replaces wall-clock time since the last
  /// recorded break as the due signal: away time is rest, so it never counts
  /// toward the interval. Null keeps the schedule-based reasoning.
  GuidanceDecision evaluate({
    required ClearViewSettings settings,
    required List<UsageEvent> recentEvents,
    Duration? activeUse,
  }) {
    final now = _clock();
    if (!autoGuideEnabled) {
      return const GuidanceDecision(
        code: GuidanceReasonCode.autoGuideDisabled,
        reason: '主动引导已关闭；你可以随时从训练库开始。',
      );
    }
    if (quietHours.isActive(now)) {
      return const GuidanceDecision(
        code: GuidanceReasonCode.quietHours,
        reason: '现在是静音时段，不会打扰你。',
      );
    }
    if (_deferredUntil != null && now.isBefore(_deferredUntil!)) {
      return const GuidanceDecision(
        code: GuidanceReasonCode.deferred,
        reason: '你选择了稍后提醒，时间到之前不再打扰。',
      );
    }

    final lastBreak = lastBreakOf(recentEvents);
    if (_dismissedWithoutBreak && lastBreak == null) {
      return const GuidanceDecision(
        code: GuidanceReasonCode.dismissed,
        reason: '你选择了今天不用；有新的休息记录后会再建议。',
      );
    }
    if (_dismissedForLastBreak != null &&
        lastBreak != null &&
        !lastBreak.isAfter(_dismissedForLastBreak!)) {
      return const GuidanceDecision(
        code: GuidanceReasonCode.dismissed,
        reason: '你选择了今天不用；有新的休息记录后会再建议。',
      );
    }

    if (activeUse != null) {
      final interval = Duration(minutes: settings.breakIntervalMinutes);
      if (activeUse >= interval) {
        return _withOfferState(
          now,
          lastBreak,
          GuidanceRecommendation(
            routine: breakRoutine,
            reason: '已连续使用约 ${activeUse.inMinutes} 分钟',
          ),
          GuidanceReasonCode.activeUseDue,
        );
      }
      if (lastBreak == null) {
        return _withOfferState(
          now,
          lastBreak,
          const GuidanceRecommendation(routine: breakRoutine, reason: '按你的休息计划'),
          GuidanceReasonCode.scheduleOnly,
        );
      }
      return GuidanceDecision(
        code: GuidanceReasonCode.recentBreak,
        reason: '连续使用还没到休息间隔。',
        situationKey: lastBreak,
      );
    }

    if (lastBreak == null) {
      return _withOfferState(
        now,
        lastBreak,
        const GuidanceRecommendation(routine: breakRoutine, reason: '按你的休息计划'),
        GuidanceReasonCode.scheduleOnly,
      );
    }
    final since = now.difference(lastBreak);
    if (since < Duration(minutes: settings.breakIntervalMinutes)) {
      return GuidanceDecision(
        code: GuidanceReasonCode.recentBreak,
        reason: '刚休息过不久，暂时不需要新的提醒。',
        situationKey: lastBreak,
      );
    }
    return _withOfferState(
      now,
      lastBreak,
      GuidanceRecommendation(
        routine: breakRoutine,
        reason: '距上次休息已约 ${since.inMinutes} 分钟',
      ),
      GuidanceReasonCode.breakDue,
    );
  }

  /// A due break takes priority over the schedule-only fallback, and the
  /// offer state (new offer vs. cooldown repeat) rides on whichever
  /// recommendation won.
  GuidanceDecision _withOfferState(
    DateTime now,
    DateTime? lastBreak,
    GuidanceRecommendation recommendation,
    GuidanceReasonCode code,
  ) {
    final situationChanged = lastBreak != _lastOfferedKey;
    final isNewOffer = !_awaitingUserAction || situationChanged;
    final repromptDue = _lastOfferedAt != null &&
        now.difference(_lastOfferedAt!) >= promptCooldown;
    return GuidanceDecision(
      recommendation: recommendation,
      code: code,
      reason: recommendation.reason,
      situationKey: lastBreak,
      isNewOffer: isNewOffer,
      repromptDue: repromptDue,
    );
  }

  /// Syncs the preference-driven policy inputs from settings. Every surface
  /// that evaluates the engine calls this first so the decision always
  /// reflects the user's current preferences (FR-02, FR-08).
  void applySettings(ClearViewSettings settings) {
    autoGuideEnabled = settings.autoGuideEnabled;
    quietHours = settings.quietHours.enabled
        ? QuietHours(
            startMinuteOfDay: settings.quietHours.startMinuteOfDay,
            endMinuteOfDay: settings.quietHours.endMinuteOfDay,
          )
        : QuietHours.disabled;
  }

  /// Records that the current situation was offered; [situationKey] comes
  /// from the decision that was shown.
  void noteOffered(DateTime? situationKey) {
    _lastOfferedAt = _clock();
    _lastOfferedKey = situationKey;
    _awaitingUserAction = true;
  }

  void noteDeferred(int minutes) {
    _deferredUntil = _clock().add(Duration(minutes: minutes));
    _awaitingUserAction = false;
  }

  /// Dismissal is keyed to the situation: with no recorded break it holds
  /// until one appears; otherwise only a newer break re-opens prompting.
  void noteDismissed({DateTime? lastBreak}) {
    if (lastBreak == null) {
      _dismissedWithoutBreak = true;
    } else {
      _dismissedForLastBreak = lastBreak;
    }
    _awaitingUserAction = false;
  }

  void noteAccepted() {
    _dismissedWithoutBreak = false;
    _dismissedForLastBreak = null;
    _deferredUntil = null;
    _awaitingUserAction = false;
  }
}
