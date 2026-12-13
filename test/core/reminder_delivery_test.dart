import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/guidance/guidance_engine.dart';
import 'package:clearview/core/models/clear_view_settings.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/platform/desktop_platform.dart';
import 'package:clearview/core/services/notification_service.dart';
import 'package:clearview/core/services/reminder_delivery.dart';

import '../fakes/recorded_event_store.dart';

class _FakePlatform implements DesktopPlatform {
  _FakePlatform({this.supported = true, this.delivers = true});

  final bool supported;
  final bool delivers;
  int showCalls = 0;
  String? lastBody;

  @override
  Future<bool> get isSupported async => supported;

  @override
  Future<bool> showNotification({required String title, required String body}) async {
    showCalls++;
    lastBody = body;
    return delivers;
  }

  @override
  Future<void> setLaunchAtLogin(bool enabled) async {}

  @override
  Future<void> setTrayVisible(bool visible) async {}

  @override
  Future<bool> isFullscreenAppActive() async => false;

  @override
  Future<Duration?> systemIdleTime() async => null;
}

ReminderDelivery _delivery({
  required NotificationService notifier,
  required GuidanceEngine engine,
  RecordedEventStore? store,
  DateTime Function()? clock,
  void Function(ReminderPrompt prompt)? onInAppPrompt,
  void Function()? onOpenJourney,
  void Function(Duration delay)? onDeferScheduled,
}) =>
    ReminderDelivery(
      notifier: notifier,
      engine: engine,
      eventStore: store,
      clock: clock,
      onInAppPrompt: onInAppPrompt,
      onOpenJourney: onOpenJourney,
      onDeferScheduled: onDeferScheduled,
    );

void main() {
  final start = DateTime(2025, 1, 1, 10, 0, 0);
  var now = start;
  DateTime fakeClock() => now;

  tearDown(() => now = start);

  test('granted path delivers through the OS and records one offered event',
      () async {
    final platform = _FakePlatform();
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    var inAppPrompts = 0;
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
      onInAppPrompt: (_) => inAppPrompts++,
    );

    final presented = await delivery.presentBreakReminder(
      settings: const ClearViewSettings(),
    );

    expect(presented, isTrue);
    expect(platform.showCalls, 1);
    expect(inAppPrompts, 0);
    expect(store.events.map((e) => e.type), [UsageEventType.offered]);
  });

  test('denied path falls back in-app and still records the offer honestly',
      () async {
    final platform = _FakePlatform(delivers: false);
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    ReminderPrompt? prompt;
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
      onInAppPrompt: (p) => prompt = p,
    );

    final presented = await delivery.presentBreakReminder(
      settings: const ClearViewSettings(),
    );

    expect(presented, isTrue);
    expect(platform.showCalls, 1);
    expect(prompt, isNotNull);
    expect(prompt!.message, isNotEmpty);
    expect(store.events.map((e) => e.type), [UsageEventType.offered]);
  });

  test('unavailable notifications never silently drop the prompt', () async {
    final platform = _FakePlatform(supported: false);
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    ReminderPrompt? prompt;
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
      onInAppPrompt: (p) => prompt = p,
    );

    final presented = await delivery.presentBreakReminder(
      settings: const ClearViewSettings(),
    );

    expect(presented, isTrue);
    expect(platform.showCalls, 0);
    expect(prompt, isNotNull);
    expect(store.events.map((e) => e.type), [UsageEventType.offered]);
  });

  test('an explicit none (recent break) never prompts and records nothing',
      () async {
    final platform = _FakePlatform();
    final store = RecordedEventStore(seed: [
      UsageEvent(
        id: 1,
        type: UsageEventType.breakCompleted,
        completedAt: start.subtract(const Duration(minutes: 3)),
        durationSeconds: 60,
      ),
    ]);
    final engine = GuidanceEngine(clock: fakeClock);
    var inAppPrompts = 0;
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
      onInAppPrompt: (_) => inAppPrompts++,
    );

    final presented = await delivery.presentBreakReminder(
      settings: const ClearViewSettings(),
    );

    expect(presented, isFalse);
    expect(platform.showCalls, 0);
    expect(inAppPrompts, 0);
    expect(store.events, hasLength(1)); // only the seeded completion
  });

  test('quiet hours suppress the prompt', () async {
    // Default quiet hours are 22:00–08:00; move the fake clock into them.
    now = DateTime(2025, 1, 1, 23, 0, 0);
    final platform = _FakePlatform();
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
    );

    final presented = await delivery.presentBreakReminder(
      settings: const ClearViewSettings(
        quietHours: QuietHoursPreference(enabled: true),
      ),
    );

    expect(presented, isFalse);
    expect(platform.showCalls, 0);
    expect(store.events, isEmpty);
  });

  test('the same situation is never re-offered while awaiting the user',
      () async {
    final platform = _FakePlatform();
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
    );

    expect(
        await delivery.presentBreakReminder(settings: const ClearViewSettings()),
        isTrue);
    expect(
        await delivery.presentBreakReminder(settings: const ClearViewSettings()),
        isFalse);

    expect(platform.showCalls, 1);
    expect(store.events.map((e) => e.type), [UsageEventType.offered]);
  });

  test('a repeat prompt waits for the engine cooldown, then may re-prompt',
      () async {
    final platform = _FakePlatform();
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
    );

    expect(
        await delivery.presentBreakReminder(settings: const ClearViewSettings()),
        isTrue);
    now = start.add(const Duration(minutes: 2));
    expect(
        await delivery.presentBreakReminder(settings: const ClearViewSettings()),
        isFalse);
    now = start.add(const Duration(minutes: 6));
    expect(
        await delivery.presentBreakReminder(settings: const ClearViewSettings()),
        isTrue);

    expect(platform.showCalls, 2);
    expect(store.events.map((e) => e.type), [UsageEventType.offered, UsageEventType.offered]);
  });

  test('deferral records a deferred event, never a completion, and re-anchors '
      'the scheduler', () async {
    final platform = _FakePlatform();
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    final deferredDelays = <Duration>[];
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
      onDeferScheduled: deferredDelays.add,
    );

    delivery.defer(minutes: 15);

    expect(deferredDelays, [const Duration(minutes: 15)]);
    expect(store.events.map((e) => e.type), [UsageEventType.deferred]);
    expect(store.events.single.type.isRoutineCompletion, isFalse);

    // While the deferral window lasts, no new prompt is presented.
    expect(
        await delivery.presentBreakReminder(settings: const ClearViewSettings()),
        isFalse);
    now = start.add(const Duration(minutes: 16));
    expect(
        await delivery.presentBreakReminder(settings: const ClearViewSettings()),
        isTrue);
  });

  test('the in-app prompt wires defer and return-to-journey actions', () async {
    final platform = _FakePlatform(delivers: false);
    final store = RecordedEventStore();
    final engine = GuidanceEngine(clock: fakeClock);
    var opened = 0;
    ReminderPrompt? prompt;
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      store: store,
      clock: fakeClock,
      onInAppPrompt: (p) => prompt = p,
      onOpenJourney: () => opened++,
      onDeferScheduled: (_) {},
    );

    await delivery.presentBreakReminder(settings: const ClearViewSettings());

    prompt!.onOpenJourney();
    expect(opened, 1);

    prompt!.onDefer(5);
    expect(store.events.map((e) => e.type),
        [UsageEventType.offered, UsageEventType.deferred]);
  });

  test('gentleReminders switches the notification copy', () async {
    final platform = _FakePlatform();
    final engine = GuidanceEngine(clock: fakeClock);
    final delivery = _delivery(
      notifier: NotificationService(platform: platform),
      engine: engine,
      clock: fakeClock,
    );

    await delivery.presentBreakReminder(
      settings: const ClearViewSettings(gentleReminders: false),
    );
    expect(platform.lastBody, '休息时间到了，请离开屏幕休息。');

    now = start.add(const Duration(minutes: 6));
    await delivery.presentBreakReminder(
      settings: const ClearViewSettings(),
    );
    expect(platform.lastBody, '已连续使用一段时间，安排一次 20 秒休息吧。');
  });
}
