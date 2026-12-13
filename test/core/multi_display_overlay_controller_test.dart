import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/platform/display_topology.dart';
import 'package:clearview/core/platform/overlay_window_factory.dart';
import 'package:clearview/core/services/multi_display_overlay_controller.dart';

class _FakeTopology implements DisplayTopologyService {
  _FakeTopology([List<DisplayInfo>? initial])
      : displays = initial ?? [];

  List<DisplayInfo> displays;
  final listeners = <void Function(DisplayTopologyEvent event)>[];
  bool disposed = false;

  int get listenerCount => listeners.length;

  void emit(DisplayTopologyEvent event) {
    for (final listener in List.of(listeners)) {
      listener(event);
    }
  }

  @override
  void addListener(void Function(DisplayTopologyEvent event) listener) {
    listeners.add(listener);
  }

  @override
  List<DisplayInfo> listDisplays() => List.of(displays);

  @override
  void dispose() {
    disposed = true;
    listeners.clear();
  }
}

class _FakeHandle implements OverlayWindowHandle {
  _FakeHandle({void Function()? onClose}) : _onClose = onClose;

  final void Function()? _onClose;
  int closeCount = 0;
  final boundsCalls = <({double x, double y, double width, double height})>[];

  @override
  void close() {
    closeCount++;
    _onClose?.call();
  }

  @override
  void setBounds({
    required double x,
    required double y,
    required double width,
    required double height,
  }) {
    boundsCalls.add(
      (x: x, y: y, width: width, height: height),
    );
  }
}

class _FakeFactory implements OverlayWindowFactory {
  final created = <DisplayInfo>[];
  final skipCallbacks = <int, void Function()>{};
  final handles = <int, _FakeHandle>{};
  final Set<int> nullForIds = {};
  final Set<int> throwsForIds = {};
  final Set<int> closeThrowsForIds = {};

  _FakeHandle handleFor(DisplayInfo display) => handles.putIfAbsent(
        display.id,
        () => _FakeHandle(
          onClose: closeThrowsForIds.contains(display.id)
              ? () => throw StateError('close failed')
              : null,
        ),
      );

  @override
  OverlayWindowHandle? createOverlay(
    DisplayInfo display, {
    required void Function() onSkip,
  }) {
    if (throwsForIds.contains(display.id)) {
      throw StateError('window creation failed');
    }
    if (nullForIds.contains(display.id)) return null;
    created.add(display);
    skipCallbacks[display.id] = onSkip;
    return handleFor(display);
  }
}

DisplayInfo _display(int id, {bool isPrimary = false}) => DisplayInfo(
      id: id,
      x: id * 100.0,
      y: 0,
      width: 1920,
      height: 1080,
      isPrimary: isPrimary,
    );

void main() {
  test('start creates one overlay per display and reports coverage', () async {
    final topology = _FakeTopology([_display(1, isPrimary: true), _display(2)]);
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );

    expect(controller.isActive, isFalse);
    await controller.start();

    expect(controller.isActive, isTrue);
    expect(controller.coveredDisplayIds, {1, 2});
    expect(factory.created.map((d) => d.id), {1, 2});
    expect(topology.listenerCount, 1);
  });

  test('start is idempotent while active', () async {
    final topology = _FakeTopology([_display(1), _display(2)]);
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );

    await controller.start();
    await controller.start();

    expect(factory.created.length, 2);
    expect(controller.coveredDisplayIds, {1, 2});
  });

  test('end closes every overlay and is idempotent', () async {
    final topology = _FakeTopology([_display(1), _display(2)]);
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );

    await controller.start();
    final handle1 = factory.handles[1]!;
    final handle2 = factory.handles[2]!;
    await controller.end();
    await controller.end();

    expect(handle1.closeCount, 1);
    expect(handle2.closeCount, 1);
    expect(controller.coveredDisplayIds, isEmpty);
    expect(controller.isActive, isFalse);
  });

  test('topology events while active spawn, close and reposition overlays',
      () async {
    final topology = _FakeTopology([_display(1)]);
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );
    await controller.start();

    topology.emit(DisplayAdded(_display(2)));
    expect(controller.coveredDisplayIds, {1, 2});
    expect(factory.handles[2], isNotNull);

    topology.emit(DisplayChanged(DisplayInfo(
      id: 2,
      x: 500,
      y: 300,
      width: 1280,
      height: 720,
      isPrimary: false,
    )));
    expect(factory.handles[2]!.boundsCalls.single,
        (x: 500, y: 300, width: 1280, height: 720));

    topology.emit(DisplayRemoved(_display(2)));
    expect(factory.handles[2]!.closeCount, 1);
    expect(controller.coveredDisplayIds, {1});

    await controller.end();
  });

  test('topology events while inactive are ignored', () async {
    final topology = _FakeTopology([_display(1)]);
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );

    topology.emit(DisplayAdded(_display(1)));
    topology.emit(DisplayChanged(_display(1)));
    topology.emit(DisplayRemoved(_display(1)));

    expect(factory.created, isEmpty);
    expect(controller.isActive, isFalse);

    await controller.start();
    await controller.end();
    factory.created.clear();

    topology.emit(DisplayAdded(_display(1)));
    topology.emit(DisplayRemoved(_display(1)));
    expect(factory.created, isEmpty);
  });

  test('a display the factory cannot cover does not block the others',
      () async {
    final topology = _FakeTopology([_display(1), _display(2), _display(3)]);
    final factory = _FakeFactory()..nullForIds.add(2);
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );

    await controller.start();

    expect(controller.coveredDisplayIds, {1, 3});
    expect(factory.created.map((d) => d.id), {1, 3});
    expect(controller.isActive, isTrue);
  });

  test('skip callbacks read the current onSkip at click time', () async {
    final topology = _FakeTopology([_display(1)]);
    final factory = _FakeFactory();
    var firstFired = 0;
    var secondFired = 0;
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
      onSkip: () => firstFired++,
    );

    await controller.start();
    factory.skipCallbacks[1]!();
    expect(firstFired, 1);
    expect(secondFired, 0);

    controller.onSkip = () => secondFired++;
    factory.skipCallbacks[1]!();
    expect(firstFired, 1);
    expect(secondFired, 1);
  });

  test('dispose ends the session and unregisters the topology listener',
      () async {
    final topology = _FakeTopology([_display(1)]);
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );

    await controller.start();
    expect(topology.listenerCount, 1);

    controller.dispose();

    expect(controller.isActive, isFalse);
    expect(controller.coveredDisplayIds, isEmpty);
    expect(factory.handles[1]!.closeCount, 1);
    expect(topology.disposed, isTrue);
    expect(topology.listenerCount, 0);
  });

  test('throwing factories and handles never crash start or end', () async {
    final topology = _FakeTopology([_display(1), _display(2)]);
    final factory = _FakeFactory()
      ..throwsForIds.add(1)
      ..closeThrowsForIds.add(2);
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
    );

    await controller.start();
    expect(controller.coveredDisplayIds, {2});
    expect(controller.isActive, isTrue);

    await controller.end();
    expect(controller.isActive, isFalse);
    expect(controller.coveredDisplayIds, isEmpty);
    expect(factory.handles[2]!.closeCount, 1);
  });

  group('shouldCover (FR-10 product wiring)', () {
    test('start covers only displays the predicate accepts', () async {
      final topology = _FakeTopology([_display(1, isPrimary: true), _display(2)]);
      final factory = _FakeFactory();
      final controller = MultiDisplayOverlayController(
        topology: topology,
        factory: factory,
        shouldCover: (display) => !display.isPrimary,
      );

      await controller.start();

      expect(controller.coveredDisplayIds, {2});
      expect(factory.created.map((d) => d.id), {2});
      await controller.end();
    });

    test('topology events respect the predicate and never orphan overlays',
        () async {
      final topology = _FakeTopology([_display(1)]);
      final factory = _FakeFactory();
      final controller = MultiDisplayOverlayController(
        topology: topology,
        factory: factory,
        shouldCover: (display) => !display.isPrimary,
      );
      await controller.start();

      // A new primary display is not covered.
      topology.emit(DisplayAdded(_display(2, isPrimary: true)));
      expect(controller.coveredDisplayIds, {1});

      // A new secondary display is covered.
      topology.emit(DisplayAdded(_display(3)));
      expect(controller.coveredDisplayIds, {1, 3});

      // A covered display that becomes primary loses its overlay.
      topology.emit(DisplayChanged(DisplayInfo(
        id: 3,
        x: 0,
        y: 0,
        width: 1920,
        height: 1080,
        isPrimary: true,
      )));
      expect(factory.handles[3]!.closeCount, 1);
      expect(controller.coveredDisplayIds, {1});

      await controller.end();
      expect(factory.handles[1]!.closeCount, 1);
    });
  });

  group('product wiring lifecycle (FR-10)', () {
    test('start/pause/stop/complete cycles re-register and never orphan',
        () async {
      final topology = _FakeTopology([_display(1, isPrimary: true), _display(2)]);
      final factory = _FakeFactory();
      final controller = MultiDisplayOverlayController(
        topology: topology,
        factory: factory,
        shouldCover: (display) => !display.isPrimary,
      );

      // Session starts: overlays on secondaries only.
      await controller.start();
      expect(controller.coveredDisplayIds, {2});

      // Pause ends the overlays; the topology listener is released.
      await controller.end();
      expect(factory.handles[2]!.closeCount, 1);
      expect(topology.disposed, isTrue);

      // A topology change between sessions creates nothing.
      factory.created.clear();
      topology.emit(DisplayAdded(_display(3)));
      expect(factory.created, isEmpty);

      // Resume re-registers and re-covers current secondaries.
      await controller.start();
      expect(controller.coveredDisplayIds, {2});
      expect(factory.handles[2]!.closeCount, 1); // not re-closed yet
      expect(topology.listenerCount, 1);

      // Display disconnect mid-session cleans up that overlay only.
      topology.emit(DisplayRemoved(_display(2)));
      expect(controller.coveredDisplayIds, isEmpty);
      expect(factory.handles[2]!.closeCount, 2);

      // Completion/app shutdown: dispose ends whatever remains.
      topology.emit(DisplayAdded(_display(4)));
      expect(controller.coveredDisplayIds, {4});
      controller.dispose();
      expect(factory.handles[4]!.closeCount, 1);
      expect(controller.isActive, isFalse);
      expect(topology.disposed, isTrue);
    });

    test('the overlay skip action reaches the current onSkip', () async {
      final topology = _FakeTopology([_display(2)]);
      final factory = _FakeFactory();
      var skips = 0;
      final controller = MultiDisplayOverlayController(
        topology: topology,
        factory: factory,
        shouldCover: (display) => !display.isPrimary,
      )..onSkip = () => skips++;

      await controller.start();
      factory.skipCallbacks[2]!();
      expect(skips, 1);
      await controller.end();
    });
  });
}
