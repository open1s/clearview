import '../platform/desktop_platform.dart';

/// Delivers reminders through the OS when available, and reports whether the
/// notification was accepted so callers can fall back to in-app presentation.
class NotificationService {
  NotificationService({required this.platform});

  final DesktopPlatform platform;

  bool _supported = false;
  bool get isSupported => _supported;

  /// Returns true when the OS accepted the notification. Never throws:
  /// a platform failure degrades to "not delivered".
  Future<bool> notify({required String title, required String body}) async {
    try {
      if (!await platform.isSupported) {
        _supported = false;
        return false;
      }
      _supported = true;
      return await platform.showNotification(title: title, body: body);
    } catch (_) {
      return false;
    }
  }
}
