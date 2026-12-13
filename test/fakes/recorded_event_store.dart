import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/app.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/platform/desktop_platform.dart';
import 'package:clearview/core/services/usage_event_store.dart';

/// In-memory stand-in for the sqlite store: sqflite_common_ffi hangs inside
/// the widget-test fake-async zone, so persistence itself is covered by the
/// core store tests.
class RecordedEventStore implements UsageEventStore {
  RecordedEventStore({List<UsageEvent> seed = const []}) : events = [...seed];

  final List<UsageEvent> events;
  int _nextId = 1;

  @override
  Future<void> record(UsageEventType type, Duration duration) async {
    events.add(UsageEvent(
      id: _nextId++,
      type: type,
      completedAt: DateTime.now(),
      durationSeconds: duration.inSeconds,
    ));
  }

  @override
  Future<List<UsageEvent>> listSince(DateTime start) async =>
      events.where((event) => !event.completedAt.isBefore(start)).toList(growable: false);

  @override
  Future<void> deleteAll() async => events.clear();

  @override
  Future<int> pruneBefore(DateTime cutoff) async {
    final before = events.length;
    events.removeWhere((event) => event.completedAt.isBefore(cutoff));
    return before - events.length;
  }

  @override
  Future<void> close() async {}
}

/// Desktop platform whose OS answers idle time; everything else is unsupported.
class IdleReportingPlatform implements DesktopPlatform {
  IdleReportingPlatform({this.idle = Duration.zero});

  Duration? idle;

  @override
  Future<bool> get isSupported async => true;

  @override
  Future<Duration?> systemIdleTime() async => idle;

  @override
  Future<bool> isFullscreenAppActive() async => false;

  @override
  Future<bool> showNotification({required String title, required String body}) async => false;

  @override
  Future<void> setLaunchAtLogin(bool enabled) async {}

  @override
  Future<void> setTrayVisible(bool visible) async {}
}

Future<void> pumpShell(
  WidgetTester tester, {
  UsageEventStore? eventStore,
  DesktopPlatform? platform,
}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ClearViewApp(
    usageEventStore: eventStore,
    platform: platform ?? const UnsupportedDesktopPlatform(),
  ));
}
