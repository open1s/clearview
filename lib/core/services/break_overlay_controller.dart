import 'package:window_manager/window_manager.dart';

/// Turns the main window into a fullscreen break overlay for the duration of
/// a break session, and always restores the previous window state.
///
/// The overlay is opt-in (settings.breakOverlayEnabled). A session that ends
/// in any way — completion, pause, reset, or the owning widget's disposal —
/// must call end(); the controller is idempotent so double-calls are safe.
class BreakOverlayController {
  BreakOverlayController({WindowManager? window})
      : _window = window ?? WindowManager.instance.getCurrent();

  final WindowManager? _window;
  bool _active = false;
  bool _wasFullscreen = false;

  bool get isActive => _active;

  Future<void> start() async {
    final window = _window;
    if (window == null || _active) return;
    try {
      _wasFullscreen = await window.isFullScreen();
      await window.setAlwaysOnTop(true);
      await window.setFullScreen(true);
      _active = true;
    } catch (_) {
      // Overlay is an enhancement; a windowing failure must not break the
      // break session itself.
      _active = false;
    }
  }

  Future<void> end() async {
    if (!_active) return;
    _active = false;
    final window = _window;
    if (window == null) return;
    try {
      if (!_wasFullscreen) {
        await window.setFullScreen(false);
        await window.setAlwaysOnTop(false);
      }
    } catch (_) {
      // Best-effort restore; the window manager keeps its own state.
    }
  }
}
