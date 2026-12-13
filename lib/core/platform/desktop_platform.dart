/// Native desktop capabilities are isolated behind this boundary.
abstract interface class DesktopPlatform {
  Future<bool> get isSupported;

  /// Returns true when the OS accepted the notification for delivery.
  /// False means notifications are unavailable or were not delivered; callers
  /// must fall back to in-app presentation. A returned true never proves the
  /// user saw or acted on the notification.
  Future<bool> showNotification({required String title, required String body});

  Future<void> setLaunchAtLogin(bool enabled);

  Future<void> setTrayVisible(bool visible);

  Future<bool> isFullscreenAppActive();

  /// Time since the last user input, or null when the OS does not expose it.
  /// Null is a documented "unknown" state, never a zero-idle claim.
  Future<Duration?> systemIdleTime();
}

/// Explicit fallback: no OS integration is available in this build.
class UnsupportedDesktopPlatform implements DesktopPlatform {
  const UnsupportedDesktopPlatform();

  @override
  Future<bool> get isSupported async => false;
  @override
  Future<bool> showNotification({required String title, required String body}) async => false;
  @override
  Future<void> setLaunchAtLogin(bool enabled) async {}
  @override
  Future<void> setTrayVisible(bool visible) async {}
  @override
  Future<bool> isFullscreenAppActive() async => false;
  @override
  Future<Duration?> systemIdleTime() async => null;
}
