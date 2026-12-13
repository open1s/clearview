import 'dart:async';

import 'package:nativeapi/nativeapi.dart';

/// A snapshot of one connected display, copied out of nativeapi's borrowed
/// handles so it stays valid after the callback or enumeration returns.
class DisplayInfo {
  final int id;
  final double x;
  final double y;
  final double width;
  final double height;
  final bool isPrimary;

  const DisplayInfo({
    required this.id,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.isPrimary,
  });

  @override
  String toString() =>
      'DisplayInfo(id: $id, x: $x, y: $y, width: $width, height: $height, '
      'isPrimary: $isPrimary)';
}

sealed class DisplayTopologyEvent {
  final DisplayInfo display;

  const DisplayTopologyEvent(this.display);
}

class DisplayAdded extends DisplayTopologyEvent {
  const DisplayAdded(super.display);
}

class DisplayRemoved extends DisplayTopologyEvent {
  const DisplayRemoved(super.display);
}

class DisplayChanged extends DisplayTopologyEvent {
  const DisplayChanged(super.display);
}

/// The display enumeration and topology-change surface the multi-display
/// break overlay needs, isolated from nativeapi so the controller stays
/// testable without a native display manager.
abstract interface class DisplayTopologyService {
  List<DisplayInfo> listDisplays();

  void addListener(void Function(DisplayTopologyEvent event) listener);

  void dispose();
}

/// [DisplayTopologyService] backed by nativeapi's [DisplayManager].
///
/// Every native call degrades independently: a failure yields an empty
/// enumeration or dropped events instead of breaking the break session.
class NativeDisplayTopology implements DisplayTopologyService {
  ListenerId? _nativeListenerId;
  final _listeners = <void Function(DisplayTopologyEvent event)>[];

  @override
  List<DisplayInfo> listDisplays() {
    final List<Display> displays;
    try {
      displays = DisplayManager.instance.getAll();
    } catch (_) {
      return const [];
    }
    if (displays.isEmpty) return const [];
    try {
      final primaryId = _primaryId(displays);
      return [
        for (final display in displays) _copyDisplay(display, primaryId),
      ];
    } catch (_) {
      return const [];
    } finally {
      for (final display in displays) {
        try {
          display.dispose();
        } catch (_) {}
      }
    }
  }

  int _primaryId(List<Display> displays) {
    try {
      final primary = DisplayManager.instance.getPrimary();
      if (primary != null) {
        final id = primary.id;
        primary.dispose();
        return id;
      }
    } catch (_) {}
    return displays.first.id;
  }

  DisplayInfo _copyDisplay(Display display, int primaryId) {
    final position = display.position;
    final size = display.size;
    return DisplayInfo(
      id: display.id,
      x: position.x,
      y: position.y,
      width: size.width,
      height: size.height,
      isPrimary: display.id == primaryId,
    );
  }

  @override
  void addListener(void Function(DisplayTopologyEvent event) listener) {
    _listeners.add(listener);
    _ensureNativeListener();
  }

  void _ensureNativeListener() {
    if (_nativeListenerId != null) return;
    try {
      _nativeListenerId = DisplayManager.instance.addListener(_onNativeEvent);
    } catch (_) {
      _nativeListenerId = null;
    }
  }

  // The event's Display is a borrowed handle valid only during this callback,
  // so the data is copied into a DisplayInfo before fanning out.
  Future<void> _onNativeEvent(DisplayEvent event) async {
    final info = _copyBorrowedDisplay(event.display);
    if (info == null) return;
    final DisplayTopologyEvent translated = switch (event) {
      DisplayAddedEvent() => DisplayAdded(info),
      DisplayRemovedEvent() => DisplayRemoved(info),
      DisplayChangedEvent() => DisplayChanged(info),
    };
    for (final listener in List.of(_listeners)) {
      try {
        listener(translated);
      } catch (_) {}
    }
  }

  DisplayInfo? _copyBorrowedDisplay(Display display) {
    try {
      return _copyDisplay(display, display.id);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    final listenerId = _nativeListenerId;
    _nativeListenerId = null;
    _listeners.clear();
    if (listenerId == null) return;
    try {
      DisplayManager.instance.removeListener(listenerId);
    } catch (_) {}
  }
}
