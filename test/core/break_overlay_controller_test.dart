import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/services/break_overlay_controller.dart';

class _FakeWindow implements OverlayWindow {
  bool fullscreen = false;
  bool onTop = false;
  int fullscreenCalls = 0;
  bool throws = false;

  @override
  bool get isFullscreen => fullscreen;
  @override
  set isFullscreen(bool value) {
    if (throws) throw StateError('window manager unavailable');
    fullscreenCalls++;
    fullscreen = value;
  }

  @override
  bool get alwaysOnTop => onTop;
  @override
  set alwaysOnTop(bool value) {
    if (throws) throw StateError('window manager unavailable');
    onTop = value;
  }
}

void main() {
  test('start enters fullscreen and end restores the previous state', () async {
    final window = _FakeWindow();
    final controller = BreakOverlayController(window: window);

    await controller.start();
    expect(controller.isActive, isTrue);
    expect(window.fullscreen, isTrue);
    expect(window.alwaysOnTop, isTrue);

    await controller.end();
    expect(controller.isActive, isFalse);
    expect(window.fullscreen, isFalse);
    expect(window.alwaysOnTop, isFalse);
  });

  test('end is a no-op when no overlay is active; start is idempotent', () async {
    final window = _FakeWindow();
    final controller = BreakOverlayController(window: window);

    await controller.end();
    expect(window.fullscreenCalls, 0);

    await controller.start();
    await controller.start();
    expect(window.fullscreenCalls, 1);

    await controller.end();
    await controller.end();
    expect(window.fullscreen, isFalse);
  });

  test('a windowing failure leaves the session usable and marks the overlay inactive', () async {
    final window = _FakeWindow()..throws = true;
    final controller = BreakOverlayController(window: window);

    await controller.start();
    expect(controller.isActive, isFalse);

    await controller.end();
    expect(controller.isActive, isFalse);
  });

  test('a window that was already fullscreen is left fullscreen after end', () async {
    final window = _FakeWindow()..fullscreen = true;
    final controller = BreakOverlayController(window: window);

    await controller.start();
    await controller.end();
    expect(window.fullscreen, isTrue);
    expect(window.alwaysOnTop, isFalse);
  });

  test('end restores an always-on-top window to its previous state', () async {
    final window = _FakeWindow()..onTop = true;
    final controller = BreakOverlayController(window: window);

    await controller.start();
    await controller.end();
    expect(window.alwaysOnTop, isTrue);
    expect(window.fullscreen, isFalse);
  });
}
