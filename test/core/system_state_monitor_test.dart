import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/platform/desktop_platform.dart';
import 'package:clearview/core/services/system_state_monitor.dart';

class _FakePlatform implements DesktopPlatform {
  _FakePlatform({this.fullscreen = false, this.idle, this.idleThrows = false});

  bool fullscreen;
  Duration? idle;
  bool idleThrows;

  @override
  Future<bool> get isSupported async => true;

  @override
  Future<bool> isFullscreenAppActive() async => fullscreen;

  @override
  Future<Duration?> systemIdleTime() async {
    if (idleThrows) throw StateError('idle detection unavailable');
    return idle;
  }

  @override
  Future<bool> showNotification({required String title, required String body}) async => false;

  @override
  Future<void> setLaunchAtLogin(bool enabled) async {}

  @override
  Future<void> setTrayVisible(bool visible) async {}
}

void main() {
  test('reports fullscreen transitions only, not every poll', () {
    fakeAsync((async) {
      final platform = _FakePlatform();
      final fullscreenEvents = <bool>[];
      final awayEvents = <bool>[];
      final monitor = SystemStateMonitor(
        platform: platform,
        onFullscreenChanged: fullscreenEvents.add,
        onAwayChanged: awayEvents.add,
        pollInterval: const Duration(seconds: 5),
      )..start();

      async.elapse(const Duration(seconds: 5));
      expect(fullscreenEvents, isEmpty);

      platform.fullscreen = true;
      async.elapse(const Duration(seconds: 5));
      expect(fullscreenEvents, [true]);

      async.elapse(const Duration(seconds: 10));
      expect(fullscreenEvents, [true]);

      platform.fullscreen = false;
      async.elapse(const Duration(seconds: 5));
      expect(fullscreenEvents, [true, false]);

      monitor.dispose();
    });
  });

  test('reports away when idle crosses the threshold and back', () {
    fakeAsync((async) {
      final platform = _FakePlatform(idle: Duration.zero);
      final awayEvents = <bool>[];
      final monitor = SystemStateMonitor(
        platform: platform,
        onFullscreenChanged: (_) {},
        onAwayChanged: awayEvents.add,
        pollInterval: const Duration(seconds: 5),
        idleThreshold: const Duration(minutes: 2),
      )..start();

      async.elapse(const Duration(seconds: 5));
      expect(awayEvents, isEmpty);

      platform.idle = const Duration(minutes: 3);
      async.elapse(const Duration(seconds: 5));
      expect(awayEvents, [true]);

      platform.idle = const Duration(seconds: 10);
      async.elapse(const Duration(seconds: 5));
      expect(awayEvents, [true, false]);

      monitor.dispose();
    });
  });

  test('idle detection failure keeps the last known state and does not crash', () {
    fakeAsync((async) {
      final platform = _FakePlatform(idle: Duration.zero, idleThrows: true);
      final awayEvents = <bool>[];
      final monitor = SystemStateMonitor(
        platform: platform,
        onFullscreenChanged: (_) {},
        onAwayChanged: awayEvents.add,
        pollInterval: const Duration(seconds: 5),
      )..start();

      async.elapse(const Duration(seconds: 15));
      expect(awayEvents, isEmpty);

      monitor.dispose();
    });
  });

  test('an unsupported platform never reports fullscreen or away', () {
    fakeAsync((async) {
      final fullscreenEvents = <bool>[];
      final awayEvents = <bool>[];
      final monitor = SystemStateMonitor(
        platform: const UnsupportedDesktopPlatform(),
        onFullscreenChanged: fullscreenEvents.add,
        onAwayChanged: awayEvents.add,
        pollInterval: const Duration(seconds: 5),
      )..start();

      async.elapse(const Duration(seconds: 15));
      expect(fullscreenEvents, isEmpty);
      expect(awayEvents, isEmpty);

      monitor.dispose();
    });
  });

  test('forwards every idle sample, including unknown ones', () {
    fakeAsync((async) {
      final platform = _FakePlatform(idle: const Duration(seconds: 3));
      final samples = <Duration?>[];
      final monitor = SystemStateMonitor(
        platform: platform,
        onFullscreenChanged: (_) {},
        onAwayChanged: (_) {},
        onIdleSampled: samples.add,
        pollInterval: const Duration(seconds: 5),
      )..start();

      async.elapse(const Duration(seconds: 5));
      expect(samples, isNotEmpty);
      expect(samples.last, const Duration(seconds: 3));

      platform.idle = null;
      async.elapse(const Duration(seconds: 5));
      expect(samples.last, isNull);

      platform.idleThrows = true;
      async.elapse(const Duration(seconds: 5));
      expect(samples.last, isNull);

      monitor.dispose();
    });
  });

  test('stop halts polling; dispose rejects restart', () {
    fakeAsync((async) {
      final platform = _FakePlatform(fullscreen: true);
      final fullscreenEvents = <bool>[];
      final monitor = SystemStateMonitor(
        platform: platform,
        onFullscreenChanged: fullscreenEvents.add,
        onAwayChanged: (_) {},
        pollInterval: const Duration(seconds: 5),
      )..start();

      monitor.stop();
      async.elapse(const Duration(seconds: 15));
      expect(fullscreenEvents, isEmpty);

      monitor.dispose();
      expect(() => monitor.start(), throwsStateError);
    });
  });
}
