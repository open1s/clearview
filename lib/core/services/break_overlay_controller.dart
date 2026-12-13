import 'package:window_manager/window_manager.dart';

/// The window operations the break overlay needs, isolated so the controller
/// stays testable without a native window.
abstract interface class OverlayWindow {
  bool get isFullscreen;
  set isFullscreen(bool value);
  bool get alwaysOnTop;
  set alwaysOnTop(bool value);
}

class NativeOverlayWindow implements OverlayWindow {
  NativeOverlayWindow(this._window);

  final Window _window;

  @override
  bool get isFullscreen => _window.isFullScreen;
  @override
  set isFullscreen(bool value) => _window.isFullScreen = value;
  @override
  bool get alwaysOnTop => _window.isAlwaysOnTop;
  @override
  set alwaysOnTop(bool value) => _window.isAlwaysOnTop = value;
}

/// Turns the main window into a fullscreen break overlay for the duration of
/// a break session, and always restores the previous window state.
///
/// The overlay is opt-in (settings.breakOverlayEnabled). A session that ends
/// in any way — completion, pause, reset, or the owning widget's disposal —
/// must call end(); the controller is idempotent so double-calls are safe.
class BreakOverlayController {
  BreakOverlayController({OverlayWindow? window})
      : _window = window ??
            (() {
              final native = WindowManager.instance.getCurrent();
              return native == null ? null : NativeOverlayWindow(native);
            })();

  final OverlayWindow? _window;
  bool _active = false;
  bool _wasFullscreen = false;
  bool _wasAlwaysOnTop = false;

  bool get isActive => _active;

  Future<void> start() async {
    final window = _window;
    if (window == null || _active) return;
    try {
      _wasFullscreen = window.isFullscreen;
      _wasAlwaysOnTop = window.alwaysOnTop;
      window.alwaysOnTop = true;
      window.isFullscreen = true;
      _active = true;
    } catch (_) {
      // Overlay is an enhancement; a windowing failure must not break the
      // break session itself, but partially applied window state is restored.
      _active = false;
      try {
        window.alwaysOnTop = _wasAlwaysOnTop;
        window.isFullscreen = _wasFullscreen;
      } catch (_) {}
    }
  }

  Future<void> end() async {
    if (!_active) return;
    _active = false;
    final window = _window;
    if (window == null) return;
    try {
      window.alwaysOnTop = _wasAlwaysOnTop;
      window.isFullscreen = _wasFullscreen;
    } catch (_) {
      // Best-effort restore; the window manager keeps its own state.
    }
  }
}
