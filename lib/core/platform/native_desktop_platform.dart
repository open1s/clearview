import 'dart:io';

import 'package:flutter/services.dart';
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

  static const _usageChannel = MethodChannel('clearview/usage');

  /// Seconds since the last keyboard/mouse input, reported by the runner:
  /// CGEventSource on macOS, GetLastInputInfo on Windows. Any failure, or a
  /// missing runner channel, returns null (the documented "unknown" state)
  /// instead of claiming zero idle.
  @override
  Future<Duration?> systemIdleTime() async {
    try {
      final seconds = await _usageChannel.invokeMethod<num>('systemIdleTime');
      if (seconds == null || !seconds.isFinite || seconds < 0) return null;
      return Duration(milliseconds: (seconds * 1000).round());
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
