import 'dart:io';

import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:nativeapi/nativeapi.dart' show NotificationManager;

import 'desktop_platform.dart';
import 'desktop_runtime.dart';

/// Real desktop integration backed by nativeapi.
///
/// Each capability degrades independently: an unavailable subsystem reports
/// "not supported" or no-ops instead of failing the whole platform. Only
/// construct this on a native desktop OS (Windows/macOS/Linux).
class NativeDesktopPlatform implements DesktopPlatform {
  const NativeDesktopPlatform();

  /// Stable tag so the OS replaces the previous reminder instead of stacking
  /// duplicates after sleep/resume or schedule recalculation (FR-07).
  static const _notificationTag = 'clearview-reminder';

  @override
  Future<bool> get isSupported async => true;

  @override
  Future<bool> showNotification({
    required String title,
    required String body,
  }) async {
    final manager = NotificationManager.instance;
    if (!manager.isSupported()) return false;
    if (!manager.initialize()) return false;
    return manager.show(title, body, _notificationTag, '');
  }

  @override
  Future<void> setLaunchAtLogin(bool enabled) async {
    if (!LaunchAtLogin.isSupported()) return;
    final launch = LaunchAtLogin.create();
    if (launch == null) {
      throw StateError('launch-at-login registration is unavailable');
    }
    try {
      if (enabled) {
        if (!launch.setProgram(Platform.resolvedExecutable, const [])) {
          throw StateError('failed to register the launch-at-login program');
        }
        if (!launch.enable()) {
          throw StateError('failed to enable launch at login');
        }
      } else if (!launch.disable()) {
        throw StateError('failed to disable launch at login');
      }
    } finally {
      launch.dispose();
    }
  }

  @override
  Future<void> setTrayVisible(bool visible) =>
      DesktopRuntime.instance.setTrayVisible(visible);

  // nativeapi exposes fullscreen events only for our own windows, not for the
  // frontmost third-party app, so fullscreen suppression stays off (FR-08).
  @override
  Future<bool> isFullscreenAppActive() async => false;

  // No idle-time API in nativeapi; null is the documented "unknown" state.
  @override
  Future<Duration?> systemIdleTime() async => null;
}
