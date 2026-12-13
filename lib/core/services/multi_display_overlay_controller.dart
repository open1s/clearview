import 'dart:async';

import '../platform/display_topology.dart';
import '../platform/overlay_window_factory.dart';

/// FR-10: one break overlay per connected display, tracked across topology
/// changes, all removed when the session ends or the controller is disposed.
///
/// A windowing failure on any single display never ends the session; that
/// display simply stays uncovered.
class MultiDisplayOverlayController {
  MultiDisplayOverlayController({
    required DisplayTopologyService topology,
    required OverlayWindowFactory factory,
    this.onSkip,
    bool Function(DisplayInfo display)? shouldCover,
  })  : _topology = topology,
        _factory = factory,
        _shouldCover = shouldCover;

  final DisplayTopologyService _topology;
  final OverlayWindowFactory _factory;

  /// Optional filter for which displays get an overlay; called on start and
  /// on every topology event. The product wiring excludes the primary
  /// display, which already shows the in-app break UI.
  final bool Function(DisplayInfo display)? _shouldCover;

  /// Settable so the owning page can (re)wire the skip action without
  /// recreating the controller. Read at click time.
  void Function()? onSkip;

  final _overlays = <int, OverlayWindowHandle>{};
  bool _active = false;
  bool _listening = false;

  bool get isActive => _active;

  Set<int> get coveredDisplayIds => Set.unmodifiable(_overlays.keys);

  Future<void> start() async {
    if (_active) return;
    _active = true;
    _registerTopologyListener();
    for (final display in _topology.listDisplays()) {
      if (_covers(display)) _createOverlay(display);
    }
  }

  Future<void> end() async {
    if (!_active) return;
    _active = false;
    _unregisterTopologyListener();
    final handles = List.of(_overlays.values);
    _overlays.clear();
    for (final handle in handles) {
      try {
        handle.close();
      } catch (_) {}
    }
  }

  void dispose() {
    unawaited(end());
  }

  void _registerTopologyListener() {
    if (_listening) return;
    _listening = true;
    _topology.addListener(_onTopologyEvent);
  }

  void _unregisterTopologyListener() {
    if (!_listening) return;
    _listening = false;
    _topology.dispose();
  }

  void _onTopologyEvent(DisplayTopologyEvent event) {
    if (!_active) return;
    switch (event) {
      case DisplayAdded(:final display):
        if (_covers(display)) _createOverlay(display);
      case DisplayRemoved(:final display):
        _closeOverlay(display.id);
      case DisplayChanged(:final display):
        final handle = _overlays[display.id];
        if (handle == null) {
          if (_covers(display)) _createOverlay(display);
          return;
        }
        if (!_covers(display)) {
          // The display left the covered set (e.g. became primary); its
          // overlay must not orphan.
          _closeOverlay(display.id);
          return;
        }
        try {
          handle.setBounds(
            x: display.x,
            y: display.y,
            width: display.width,
            height: display.height,
          );
        } catch (_) {}
    }
  }

  bool _covers(DisplayInfo display) => _shouldCover?.call(display) ?? true;

  void _createOverlay(DisplayInfo display) {
    if (_overlays.containsKey(display.id)) return;
    try {
      final handle = _factory.createOverlay(
        display,
        onSkip: () => onSkip?.call(),
      );
      if (handle != null) {
        _overlays[display.id] = handle;
      }
    } catch (_) {}
  }

  void _closeOverlay(int displayId) {
    final handle = _overlays.remove(displayId);
    if (handle == null) return;
    try {
      handle.close();
    } catch (_) {}
  }
}
