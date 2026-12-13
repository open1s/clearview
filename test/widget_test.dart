import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:clearview/core/content/routine_catalog.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/platform/desktop_runtime.dart';
import 'package:clearview/features/guide/routine_player_page.dart';
import 'package:clearview/features/nudge/micro_break_card.dart';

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

    expect(find.textContaining('已完成 4/4 步'), findsOneWidget);
    expect(find.text('训练已完成'), findsOneWidget);
    expect(inPlayer(find.text('返回训练首页')), findsOneWidget);
    // The shell wires the records hook, so the optional action is available.
    expect(find.text('查看训练记录'), findsOneWidget);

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
    expect(find.textContaining('已完成 1/4 步'), findsOneWidget);
    expect(find.textContaining('未完成步骤已记录'), findsOneWidget);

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
    expect(find.textContaining('已完成 1/4 步'), findsOneWidget);
    expect(find.textContaining('未完成步骤已记录'), findsOneWidget);

    expect(completions(store), hasLength(1));
    expect(completions(store).single.durationSeconds, 22);
    // The partially run step's 7 spent seconds land in its skipped event.
    expect(signals(store, UsageEventType.skipped).map((e) => e.durationSeconds),
        [7, 0, 0]);
  });

  testWidgets('blink training follows its three timed steps', (tester) async {
    await pumpShell(tester);
    await tester.pump();
    await tester.tap(find.text('训练库').first); // sidebar item
    await tester.pump();

    expect(find.text('跟随三个阶段的节奏，自然地眨眼与放松。'), findsOneWidget);
    // The library shows the detail summary first; starting goes through it.
    await tester.tap(find.text('眨眼训练'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('你将看到的步骤'), findsOneWidget);
    await tester.tap(find.text('开始训练'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(inPlayer(find.text('开始')));
    await tester.pump();
    expect(inPlayer(find.text('第 1 步 · 共 3 步')), findsOneWidget);

    await tester.pump(const Duration(seconds: 30));
    expect(inPlayer(find.text('第 2 步 · 共 3 步')), findsOneWidget);
    expect(find.text('缓慢地做完整眨眼，感受眼睑轻轻合上。'), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    expect(inPlayer(find.text('第 3 步 · 共 3 步')), findsOneWidget);

    await tester.pump(const Duration(seconds: 30));
    expect(find.textContaining('已完成 3/3 步'), findsOneWidget);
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

  testWidgets('space bar pauses and resumes the running session', (tester) async {
    await pumpShell(tester);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.text('已暂停'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(inPlayer(find.text('第 1 步 · 共 4 步')), findsOneWidget);
    expect(find.text('约 18 秒'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('约 19 秒'), findsOneWidget);
  });

  testWidgets('escape opens the paused state and never records a completion', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('已暂停'), findsOneWidget);
    expect(inPlayer(find.text('第 1 步 · 共 4 步')), findsOneWidget);
    expect(completions(store), isEmpty);
    // Only the journey home's offer/acceptance signals exist; the player
    // itself recorded nothing.
    expect(signals(store, UsageEventType.interrupted), isEmpty);
    expect(signals(store, UsageEventType.skipped), isEmpty);

    // Escape alone discards nothing: the session is still there to stop
    // explicitly, and stopping still asks for confirmation.
    await tester.tap(find.text('结束'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('结束这次引导？'), findsOneWidget);
  });

  testWidgets('the recap offers an optional subjective self-report with 跳过', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    final eventsAfterCompletion = store.events.length;

    expect(find.text('现在感觉如何？'), findsOneWidget);
    expect(find.textContaining('你的主观感受'), findsOneWidget);

    await tester.tap(find.text('轻松'));
    await tester.pump();
    expect(find.textContaining('谢谢你的反馈'), findsOneWidget);
    // The self-report is local UI state only: no event is recorded for it.
    expect(store.events.length, eventsAfterCompletion);
  });

  testWidgets('skipping the self-report hides it without recording anything', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    final eventsAfterCompletion = store.events.length;

    await tester.tap(find.text('跳过'));
    await tester.pump();
    expect(find.text('现在感觉如何？'), findsNothing);
    expect(store.events.length, eventsAfterCompletion);
  });

  testWidgets('the recap wires 返回训练首页 and the optional 查看训练记录 action', (tester) async {
    var viewRecordsCalls = 0;
    var exitCalls = 0;
    await tester.pumpWidget(MaterialApp(
      home: RoutinePlayerPage(
        routine: breakRoutine,
        onViewRecords: () => viewRecordsCalls++,
        onExit: () => exitCalls++,
      ),
    ));
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('训练已完成'), findsOneWidget);

    await tester.tap(find.text('查看训练记录'));
    await tester.pump();
    expect(viewRecordsCalls, 1);

    await tester.tap(find.text('返回训练首页'));
    await tester.pump();
    expect(exitCalls, 1);
    expect(find.text('开始'), findsOneWidget);
  });

  testWidgets('the 20-second micro-break overlays the current page and records '
      'the break when it finishes', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();

    await tester.tap(find.text('20 秒微休息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MicroBreakCard), findsOneWidget);
    // The journey page stayed put underneath: the break fits into work
    // instead of navigating away from it.
    expect(find.text('按你的休息计划'), findsOneWidget);

    Finder inCard(Finder child) =>
        find.descendant(of: find.byType(MicroBreakCard), matching: child);
    await tester.tap(inCard(find.text('开始')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(inCard(find.text('眼睛休息好了')), findsOneWidget);

    expect(completions(store), hasLength(1));
    expect(completions(store).single.type, UsageEventType.breakCompleted);
    expect(completions(store).single.durationSeconds, 20);

    // The recap lingers briefly, then the card dismisses itself.
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MicroBreakCard), findsNothing);
  });

  testWidgets('a finished micro-break refreshes the records page underneath',
      (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();

    await tester.tap(find.text('训练记录').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('还没有训练记录。'), findsOneWidget);

    // The tray menu opens the break over whatever page is showing.
    DesktopRuntime.instance.onStartMicroBreak!.call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MicroBreakCard), findsOneWidget);

    Finder inCard(Finder child) =>
        find.descendant(of: find.byType(MicroBreakCard), matching: child);
    await tester.tap(inCard(find.text('开始')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 21));
    // Let the store write land and the records page reload.
    await tester.pump();
    await tester.pump();

    expect(completions(store), hasLength(1));
    expect(find.text('还没有训练记录。'), findsNothing);
    expect(find.text('1 次'), findsWidgets);
  });

  testWidgets('postponing the micro-break defers without recording a completion',
      (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();
    await tester.tap(find.text('20 秒微休息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.descendant(
      of: find.byType(MicroBreakCard),
      matching: find.text('稍后'),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(MicroBreakCard), findsNothing);
    expect(completions(store), isEmpty);
    expect(signals(store, UsageEventType.deferred), hasLength(1));
  });

  testWidgets('a finished immersive scene records a real break', (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();

    await tester.tap(find.text('换个情景'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('进入场景'), findsOneWidget);

    await tester.tap(find.text('20 秒'));
    await tester.pump();
    await tester.tap(find.text('进入场景'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    await tester.pump();

    expect(find.text('完成'), findsOneWidget);
    expect(completions(store), hasLength(1));
    expect(completions(store).single.type, UsageEventType.breakCompleted);
    expect(completions(store).single.durationSeconds, 20);
  });

  testWidgets('pausing or resetting a scene never records a break',
      (tester) async {
    final store = RecordedEventStore();
    await pumpShell(tester, eventStore: store);
    await tester.pump();

    await tester.tap(find.text('换个情景'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('20 秒'));
    await tester.pump();
    await tester.tap(find.text('进入场景'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    await tester.tap(find.text('暂停'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.text('重置'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 30));

    expect(find.text('完成'), findsNothing);
    expect(completions(store), isEmpty);
  });
}
