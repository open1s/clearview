import 'dart:async';

import '../guidance/guidance_engine.dart';
import '../models/clear_view_settings.dart';
import '../models/usage_event.dart';
import 'notification_service.dart';
import 'usage_event_store.dart';

/// One user-visible prompt handed to the shell for in-app presentation,
/// with the actions FR-04 requires: defer (never a completion) and a
/// return-to-journey navigation that never auto-starts a routine.
class ReminderPrompt {
  ReminderPrompt({
    required this.message,
    required this.onDefer,
    required this.onOpenJourney,
  });

  final String message;

  /// Defers this situation; records the deferred outcome and re-anchors the
  /// scheduler through the shell's wiring.
  final void Function(int minutes) onDefer;

  /// Returns the user to the current journey (journey home, or the active
  /// routine's page) without starting anything.
  final void Function() onOpenJourney;
}

/// FR-04: turns a due break reminder into at most one honest prompt.
///
/// Scheduling ([ReminderScheduler]) and policy ([GuidanceEngine]) stay
/// separate; this layer only decides whether the reminder should surface,
/// presents it through the OS notification with an in-app fallback when
/// notifications are denied or unavailable, and records the offered/deferred
/// outcomes (FR-06: never a completion).
///
/// Duplicate prevention reuses the engine's situation model: a situation
/// already offered and still awaiting the user is never re-offered, and a
/// repeat prompt waits for the engine's prompt cooldown. The scheduler's
/// re-anchor-on-recalculation rule covers sleep/resume and restarts, so a
/// resumed app re-anchors to a full interval instead of re-firing at once.
class ReminderDelivery {
  ReminderDelivery({
    required NotificationService notifier,
    required GuidanceEngine engine,
    UsageEventStore? eventStore,
    DateTime Function()? clock,
    void Function(ReminderPrompt prompt)? onInAppPrompt,
    void Function()? onOpenJourney,
    void Function(Duration minimumDelay)? onDeferScheduled,
  })  : _notifier = notifier,
        _engine = engine,
        _eventStore = eventStore,
        _clock = clock ?? DateTime.now,
        _onInAppPrompt = onInAppPrompt,
        _onOpenJourney = onOpenJourney,
        _onDeferScheduled = onDeferScheduled;

  final NotificationService _notifier;
  final GuidanceEngine _engine;
  final UsageEventStore? _eventStore;
  final DateTime Function() _clock;
  final void Function(ReminderPrompt prompt)? _onInAppPrompt;
  final void Function()? _onOpenJourney;
  final void Function(Duration minimumDelay)? _onDeferScheduled;

  /// Presents a due break reminder unless policy selects an explicit none or
  /// the situation was already offered. Returns true when a prompt was
  /// actually presented (OS notification or in-app fallback).
  Future<bool> presentBreakReminder({required ClearViewSettings settings}) async {
    // FR-08: the decision always reflects the user's current preferences.
    _engine.applySettings(settings);
    final decision = _engine.evaluate(
      settings: settings,
      recentEvents: await _recentEvents(),
    );
    final recommendation = decision.recommendation;
    if (recommendation == null) return false;
    if (!decision.isNewOffer && !decision.repromptDue) return false;

    // FR-08: gentleReminders picks calm, non-alarmist copy; the standard
    // variant is more direct but still non-urgent.
    final message = settings.gentleReminders
        ? '已连续使用一段时间，安排一次 20 秒休息吧。'
        : '休息时间到了，请离开屏幕休息。';
    final delivered = await _notifier.notify(title: 'ClearView', body: message);

    // The offer was made either way; record it once for this situation.
    _engine.noteOffered(decision.situationKey);
    _record(UsageEventType.offered);

    if (!delivered) {
      // Permission denied or service unavailable: fall back in-app, never
      // silently drop the prompt (FR-04).
      _onInAppPrompt?.call(ReminderPrompt(
        message: message,
        onDefer: (minutes) => defer(minutes: minutes),
        onOpenJourney: _onOpenJourney ?? () {},
      ));
    }
    return true;
  }

  /// FR-06: a deferral is a deferred signal event, never a completion.
  void defer({int minutes = 5}) {
    _engine.noteDeferred(minutes);
    _onDeferScheduled?.call(Duration(minutes: minutes));
    _record(UsageEventType.deferred);
  }

  Future<List<UsageEvent>> _recentEvents() async {
    final store = _eventStore;
    if (store == null) return const [];
    try {
      return await store.listSince(_clock().subtract(const Duration(hours: 24)));
    } catch (_) {
      return const [];
    }
  }

  void _record(UsageEventType type) {
    final store = _eventStore;
    if (store == null) return;
    // Guidance signals carry no routine time; the store allows zero duration
    // for them (FR-06).
    unawaited(store.record(type, Duration.zero).catchError((Object _) {}));
  }
}
