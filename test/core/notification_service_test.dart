import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/platform/desktop_platform.dart';
import 'package:clearview/core/services/notification_service.dart';

class _FakePlatform implements DesktopPlatform {
  _FakePlatform({this.supported = false, this.delivers = true, this.throws = false});

  final bool supported;
  final bool delivers;
  final bool throws;
  int showCalls = 0;

  @override
  Future<bool> get isSupported async => supported;

  @override
  Future<bool> showNotification({required String title, required String body}) async {
    showCalls++;
    if (throws) throw StateError('notification backend unavailable');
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

void main() {
  test('delivers through the platform when supported and accepted', () async {
    final platform = _FakePlatform(supported: true);
    final service = NotificationService(platform: platform);

    expect(await service.notify(title: 't', body: 'b'), isTrue);
    expect(platform.showCalls, 1);
    expect(service.isSupported, isTrue);
  });

  test('falls back when the platform is unsupported', () async {
    final platform = _FakePlatform(supported: false);
    final service = NotificationService(platform: platform);

    expect(await service.notify(title: 't', body: 'b'), isFalse);
    expect(platform.showCalls, 0);
    expect(service.isSupported, isFalse);
  });

  test('falls back when the OS rejects the notification', () async {
    final platform = _FakePlatform(supported: true, delivers: false);
    final service = NotificationService(platform: platform);

    expect(await service.notify(title: 't', body: 'b'), isFalse);
    expect(platform.showCalls, 1);
  });

  test('a platform failure degrades to not-delivered instead of throwing', () async {
    final platform = _FakePlatform(supported: true, throws: true);
    final service = NotificationService(platform: platform);

    expect(await service.notify(title: 't', body: 'b'), isFalse);
  });

  test('the unsupported fallback platform never claims delivery', () async {
    final service = NotificationService(platform: const UnsupportedDesktopPlatform());

    expect(await service.notify(title: 't', body: 'b'), isFalse);
    expect(service.isSupported, isFalse);
  });
}
