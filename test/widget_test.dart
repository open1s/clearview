import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/features/guide/routine_player_page.dart';

import 'fakes/recorded_event_store.dart';

void main() {
  // Player pages stay mounted in the shell's IndexedStack, so offstage
  // journey content can duplicate player strings; player assertions are
  // scoped to the player page.
  Finder inPlayer(Finder child) =>
      find.descendant(of: find.byType(RoutinePlayerPage), matching: child);

  // The journey home records offered/accepted signal events before the player
  // records anything; completion assertions filter to the completion types.
  List<UsageEvent> completions(RecordedEventStore store) =>
      store.events.where((e) => e.type.isRoutineCompletion).toList();

  List<UsageEvent> signals(RecordedEventStore store, UsageEventType type) =>
      store.events.where((e) => e.type == type).toList();

  testWidgets('journey home recommends a break with an honest reason', (tester) async {
    await pumpShell(tester);
    await tester.pump();

    expect(find.text('远眺休息'), findsOneWidget);
    expect(find.text('按你的休息计划'), findsOneWidget);
    expect(find.text('开始'), findsOneWidget);
    expect(find.text('稍后提醒'), findsOneWidget);
    expect(find.text('今天不用'), findsOneWidget);
  });

  testWidgets('break routine guides step by step with pause, resume and skip', (tester) async {
    await pumpShell(tester);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();

    expect(inPlayer(find.text('第 1 步 · 共 4 步')), findsOneWidget);
    expect(find.text('看向窗外或房间最远处的物体，保持放松。'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('约 19 秒'), findsOneWidget);

    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(find.text('已暂停'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(inPlayer(find.text('第 1 步 · 共 4 步')), findsOneWidget);
    expect(find.text('约 18 秒'), findsNothing);

    await tester.tap(find.text('继续'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('约 18 秒'), findsOneWidget);

    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    expect(inPlayer(find.text('第 2 步 · 共 4 步')), findsOneWidget);
    expect(find.text('轻柔地缓慢眨眼 5 次，不用力。'), findsOneWidget);
  });

  testWidgets('break routine completes, shows the recap and records the event', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));

    expect(find.text('完成了 4 步中的 4 步。'), findsOneWidget);
    expect(inPlayer(find.text('完成')), findsOneWidget);

    expect(completions(store), hasLength(1));
    expect(completions(store).single.type, UsageEventType.breakCompleted);
    expect(completions(store).single.durationSeconds, 60);
    // FR-06: the offer and the acceptance are distinct signal events.
    expect(signals(store, UsageEventType.offered), hasLength(1));
    expect(signals(store, UsageEventType.accepted), hasLength(1));
  });

  testWidgets('skipped steps count only for time actually spent in the recorded event', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    expect(inPlayer(find.text('第 4 步 · 共 4 步')), findsOneWidget);

    await tester.pump(const Duration(seconds: 15));
    expect(find.text('完成了 1 步，也很好。'), findsOneWidget);

    expect(completions(store), hasLength(1));
    expect(completions(store).single.durationSeconds, 15);
    // Each skipped step is its own signal event with the time spent in it.
    expect(signals(store, UsageEventType.skipped), hasLength(3));
  });

  testWidgets('a partially run step banks its spent time in the recorded event', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();

    await tester.pump(const Duration(seconds: 7));
    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    expect(inPlayer(find.text('第 4 步 · 共 4 步')), findsOneWidget);

    await tester.pump(const Duration(seconds: 15));
    expect(find.text('完成了 1 步，也很好。'), findsOneWidget);

    expect(completions(store), hasLength(1));
    expect(completions(store).single.durationSeconds, 22);
    // The partially run step's 7 spent seconds land in its skipped event.
    expect(signals(store, UsageEventType.skipped).map((e) => e.durationSeconds),
        [7, 0, 0]);
  });

  testWidgets('blink training follows its three timed steps', (tester) async {
    await pumpShell(tester);
    await tester.pump();
    await tester.tap(find.text('引导库').first); // sidebar item
    await tester.pump();

    expect(find.text('跟随三个阶段的节奏，自然地眨眼与放松。'), findsOneWidget);
    await tester.tap(find.text('眨眼训练'));
    await tester.pump();
    await tester.tap(inPlayer(find.text('开始')));
    await tester.pump();
    expect(inPlayer(find.text('第 1 步 · 共 3 步')), findsOneWidget);

    await tester.pump(const Duration(seconds: 30));
    expect(inPlayer(find.text('第 2 步 · 共 3 步')), findsOneWidget);
    expect(find.text('缓慢地做完整眨眼，感受眼睑轻轻合上。'), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    expect(inPlayer(find.text('第 3 步 · 共 3 步')), findsOneWidget);

    await tester.pump(const Duration(seconds: 30));
    expect(find.text('完成了 3 步中的 3 步。'), findsOneWidget);
  });

  testWidgets('stopping mid-routine confirms first and never records completion', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    await tester.tap(find.text('结束'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('结束这次引导？'), findsOneWidget);

    await tester.tap(find.text('结束').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('引导已结束。'), findsOneWidget);

    // FR-06: the stop is an interruption, never a completion.
    expect(completions(store), isEmpty);
    expect(signals(store, UsageEventType.interrupted), hasLength(1));
    expect(signals(store, UsageEventType.interrupted).single.durationSeconds, 5);
  });
}
