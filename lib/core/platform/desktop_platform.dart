/// Native desktop capabilities are isolated behind this boundary.
abstract interface class DesktopPlatform {
  Future<bool> get isSupported;
  Future<void> showNotification({required String title, required String body});
  Future<void> setLaunchAtLogin(bool enabled);
  Future<void> setTrayVisible(bool visible);
  Future<bool> isFullscreenAppActive();
}

/// Explicit fallback: no OS integration is available in this build.
class UnsupportedDesktopPlatform implements DesktopPlatform {
  const UnsupportedDesktopPlatform();

  @override
  Future<bool> get isSupported async => false;
  @override
  Future<void> showNotification({required String title, required String body}) async {}
  @override
  Future<void> setLaunchAtLogin(bool enabled) async {}
  @override
  Future<void> setTrayVisible(bool visible) async {}
  @override
  Future<bool> isFullscreenAppActive() async => false;
}
