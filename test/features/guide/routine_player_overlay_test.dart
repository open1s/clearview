import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clearview/core/content/routine_catalog.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/platform/display_topology.dart';
import 'package:clearview/core/platform/overlay_window_factory.dart';
import 'package:clearview/core/services/multi_display_overlay_controller.dart';
import 'package:clearview/features/guide/routine_player_page.dart';

import '../../fakes/recorded_event_store.dart';

class _FakeTopology implements DisplayTopologyService {
  _FakeTopology(this.displays);

  List<DisplayInfo> displays;
  final listeners = <void Function(DisplayTopologyEvent event)>[];

  @override
  void addListener(void Function(DisplayTopologyEvent event) listener) =>
      listeners.add(listener);

  @override
  List<DisplayInfo> listDisplays() => List.of(displays);

  @override
  void dispose() => listeners.clear();
}

class _FakeHandle implements OverlayWindowHandle {
  int closeCount = 0;

  @override
  void close() => closeCount++;

  @override
  void setBounds({
    required double x,
    required double y,
    required double width,
    required double height,
  }) {}
}

class _FakeFactory implements OverlayWindowFactory {
  final created = <int>[];
  final handles = <int, _FakeHandle>{};
  final skipCallbacks = <int, void Function()>{};

  @override
  OverlayWindowHandle? createOverlay(
    DisplayInfo display, {
    required void Function() onSkip,
  }) {
    created.add(display.id);
    skipCallbacks[display.id] = onSkip;
    return handles.putIfAbsent(display.id, _FakeHandle.new);
  }
}

DisplayInfo _display(int id, {bool isPrimary = false}) => DisplayInfo(
      id: id,
      x: 0,
      y: 0,
      width: 1920,
      height: 1080,
      isPrimary: isPrimary,
    );

void main() {
  testWidgets('the player starts and ends the multi-display overlay with the '
      'session, and the overlay skip records an interruption', (tester) async {
    final store = RecordedEventStore();
    final topology = _FakeTopology([
      _display(1, isPrimary: true),
      _display(2),
    ]);
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: topology,
      factory: factory,
      shouldCover: (display) => !display.isPrimary,
    );

    await tester.pumpWidget(MaterialApp(
      home: RoutinePlayerPage(
        routine: breakRoutine,
        eventStore: store,
        multiDisplayOverlay: controller,
      ),
    ));
    await tester.pump();

    // Ready state: no session, no overlays.
    expect(factory.created, isEmpty);
    // The shell wires the overlay's skip to the player; mirror that here.
    controller.onSkip = tester
        .state<RoutinePlayerPageState>(find.byType(RoutinePlayerPage))
        .skipFromOverlay;

    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(controller.isActive, isTrue);
    expect(controller.coveredDisplayIds, {2});

    // Pause ends the overlays; resume restarts them.
    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(controller.isActive, isFalse);
    expect(factory.handles[2]!.closeCount, 1);

    await tester.tap(find.text('继续'));
    await tester.pump();
    expect(controller.isActive, isTrue);

    // The overlay's skip button ends the session: interruption, no completion.
    factory.skipCallbacks[2]!();
    await tester.pump();
    expect(controller.isActive, isFalse);
    expect(factory.handles[2]!.closeCount, 2);
    expect(store.events.map((e) => e.type), [UsageEventType.interrupted]);
    expect(store.events.where((e) => e.type.isRoutineCompletion), isEmpty);
  });

  testWidgets('completing the routine ends the multi-display overlay',
      (tester) async {
    final store = RecordedEventStore();
    final factory = _FakeFactory();
    final controller = MultiDisplayOverlayController(
      topology: _FakeTopology([_display(2)]),
      factory: factory,
    );

    await tester.pumpWidget(MaterialApp(
      home: RoutinePlayerPage(
        routine: breakRoutine,
        eventStore: store,
        multiDisplayOverlay: controller,
      ),
    ));
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(controller.isActive, isTrue);

    await tester.pump(const Duration(seconds: 60));
    expect(find.textContaining('已完成 4/4 步'), findsOneWidget);
    expect(controller.isActive, isFalse);
    expect(factory.handles[2]!.closeCount, 1);
    expect(store.events.map((e) => e.type), [UsageEventType.breakCompleted]);
  });

  testWidgets('swapping the overlay controller mid-session moves the overlays',
      (tester) async {
    final first = MultiDisplayOverlayController(
      topology: _FakeTopology([_display(2)]),
      factory: _FakeFactory(),
    );
    final secondTopology = _FakeTopology([_display(2)]);
    final secondFactory = _FakeFactory();
    final second = MultiDisplayOverlayController(
      topology: secondTopology,
      factory: secondFactory,
    );

    Widget build(MultiDisplayOverlayController overlay) => MaterialApp(
          home: RoutinePlayerPage(
            routine: breakRoutine,
            eventStore: RecordedEventStore(),
            multiDisplayOverlay: overlay,
          ),
        );

    await tester.pumpWidget(build(first));
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(first.isActive, isTrue);

    await tester.pumpWidget(build(second));
    await tester.pump();

    expect(first.isActive, isFalse);
    expect(second.isActive, isTrue);
    expect(second.coveredDisplayIds, {2});
    expect(secondTopology.listeners, hasLength(1));
  });
}
