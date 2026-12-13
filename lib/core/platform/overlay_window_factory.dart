import 'package:nativeapi/nativeapi.dart';

import 'display_topology.dart';

/// One live overlay window on a display. Closing must remove any listeners
/// and release the native resources the overlay created.
abstract interface class OverlayWindowHandle {
  void close();

  void setBounds({
    required double x,
    required double y,
    required double width,
    required double height,
  });
}

/// Creates one break-overlay window per display. Returns null when the
/// overlay cannot be created on this platform; the session continues without
/// an overlay on that display.
abstract interface class OverlayWindowFactory {
  OverlayWindowHandle? createOverlay(
    DisplayInfo display, {
    required void Function() onSkip,
  });
}

/// [OverlayWindowFactory] backed by nativeapi windows and views.
///
/// The overlay must never steal focus (FR-10): it is non-activating and shown
/// with showInactive(). Any native failure at any step is cleaned up
/// best-effort and reported as null.
class NativeOverlayWindowFactory implements OverlayWindowFactory {
  const NativeOverlayWindowFactory();

  static const _backgroundColor = Color(r: 7, g: 11, b: 20, a: 255);
  static const _textColor = Color(r: 235, g: 240, b: 248, a: 255);

  @override
  OverlayWindowHandle? createOverlay(
    DisplayInfo display, {
    required void Function() onSkip,
  }) {
    Window? window;
    View? root;
    Label? label;
    Button? button;
    ListenerId? buttonListenerId;
    try {
      window = Window.create();
      if (window == null) return null;
      window.setFrameless(true);
      window.isAlwaysOnTop = true;
      window.isNonActivating = true;
      window.isResizable = false;
      window.isMinimizable = false;
      window.isMaximizable = false;
      window.isFullScreenable = false;
      window.hasShadow = false;
      window.backgroundColor = _backgroundColor;

      root = View.create();
      label = Label.create('休息一下 · 看向远处');
      button = Button.create('跳过休息');
      if (root == null || label == null || button == null) {
        _cleanup(
          window: window,
          root: root,
          label: label,
          button: button,
          buttonListenerId: buttonListenerId,
        );
        return null;
      }
      root.backgroundColor = _backgroundColor;
      root.layout = ViewLayout.column;
      root.alignment = ViewAlignment.center;
      root.spacing = 32;
      root.padding = const EdgeInsets(
        top: 48,
        right: 48,
        bottom: 48,
        left: 48,
      );

      label.textColor = _textColor;
      label.fontSize = 28;
      label.textAlignment = TextAlignment.center;

      root.addSubview(label);
      root.addSubview(button);

      // nativeapi windows expose their root view only through this getter;
      // the overlay content is attached as its subview.
      final contentView = window.contentView;
      if (contentView == null) {
        _cleanup(
          window: window,
          root: root,
          label: label,
          button: button,
          buttonListenerId: buttonListenerId,
        );
        return null;
      }
      contentView.addSubview(root);

      final buttonId = button.id;
      buttonListenerId = button.addListener((ViewEvent event) {
        if (event is ButtonClickedEvent && event.viewId == buttonId) {
          onSkip();
        }
      });

      window.bounds = Rectangle(
        x: display.x,
        y: display.y,
        width: display.width,
        height: display.height,
      );
      window.showInactive();

      return _NativeOverlayWindowHandle(
        window: window,
        root: root,
        label: label,
        button: button,
        buttonListenerId: buttonListenerId,
      );
    } catch (_) {
      _cleanup(
        window: window,
        root: root,
        label: label,
        button: button,
        buttonListenerId: buttonListenerId,
      );
      return null;
    }
  }

  void _cleanup({
    required Window? window,
    required View? root,
    required Label? label,
    required Button? button,
    required ListenerId? buttonListenerId,
  }) {
    if (button != null && buttonListenerId != null) {
      try {
        button.removeListener(buttonListenerId);
      } catch (_) {}
    }
    try {
      label?.dispose();
    } catch (_) {}
    try {
      button?.dispose();
    } catch (_) {}
    try {
      root?.dispose();
    } catch (_) {}
    try {
      window?.close();
    } catch (_) {}
  }
}

class _NativeOverlayWindowHandle implements OverlayWindowHandle {
  _NativeOverlayWindowHandle({
    required this.window,
    required this.root,
    required this.label,
    required this.button,
    required this.buttonListenerId,
  });

  final Window window;
  final View root;
  final Label label;
  final Button button;
  final ListenerId buttonListenerId;
  bool _closed = false;

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    try {
      button.removeListener(buttonListenerId);
    } catch (_) {}
    try {
      label.dispose();
    } catch (_) {}
    try {
      button.dispose();
    } catch (_) {}
    try {
      root.dispose();
    } catch (_) {}
    try {
      window.close();
    } catch (_) {}
  }

  @override
  void setBounds({
    required double x,
    required double y,
    required double width,
    required double height,
  }) {
    window.bounds = Rectangle(x: x, y: y, width: width, height: height);
  }
}
