import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:clearview/app.dart';
import 'package:clearview/core/content/routine_catalog.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/platform/desktop_platform.dart';
import 'package:clearview/core/services/master_lesson.dart';
import 'package:clearview/features/master/master_class_page.dart';

import '../../fakes/recorded_event_store.dart';

void main() {
  Future<RecordedEventStore> pumpClass(
    WidgetTester tester, {
    RecordedEventStore? store,
    VoidCallback? onExit,
  }) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final events = store ?? RecordedEventStore();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MasterClassPage(
          routine: breakRoutine,
          eventStore: events,
          onExit: onExit,
        ),
      ),
    ));
    await tester.pump();
    return events;
  }

  testWidgets('ready screen introduces the master and the class outline', (tester) async {
    await pumpClass(tester);

    expect(find.text('大师临境带练'), findsOneWidget);
    expect(find.text(MasterLesson.welcomeLine), findsOneWidget);
    expect(find.text('开始带练'), findsOneWidget);
    expect(find.text('大师准备中'), findsOneWidget);
    expect(find.text('1 · 远眺放松'), findsOneWidget);
    expect(find.text('2 · 缓慢眨眼'), findsOneWidget);
    expect(find.text('3 · 闭眼休息'), findsOneWidget);
    expect(find.text('4 · 放松肩颈'), findsOneWidget);
    expect(
      find.text(MasterLesson.openingLine(breakRoutine.steps.first)),
      findsOneWidget,
    );
  });

  testWidgets('the master demonstrates first, then counts the user through repetitions',
      (tester) async {
    await pumpClass(tester);
    await tester.tap(find.text('开始带练'));
    await tester.pump();

    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);
    expect(find.text('示范中'), findsOneWidget);
    expect(find.text('望向远处'), findsOneWidget);
    expect(find.text('保持住'), findsOneWidget);

    // 3 s of demonstration: the master still shows the movement.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('示范中'), findsOneWidget);

    // Past 3 s the user's turn starts.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('跟我练'), findsOneWidget);
    expect(find.text('跟上我的方向，眼睛放软，不用盯着某一个点。'), findsOneWidget);

    // Second step: slow blinks, one cue per half cycle.
    await tester.tap(find.text('跳过此步'));
    await tester.pump();
    expect(find.text('第 2 步 · 共 4 步'), findsOneWidget);
    expect(find.text('示范中'), findsOneWidget);
    expect(find.text('合上'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('跟我练'), findsOneWidget);
    expect(find.text('第 1 / 2 次'), findsOneWidget);
    expect(find.text('跟我一起，第 1 次——合上，打开。'), findsOneWidget);
    expect(find.text('合上'), findsOneWidget);

    // The step clock ticks once a second; the first blink (3.5 s) opens at 5 s.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('打开'), findsOneWidget);
    expect(find.text('第 1 / 2 次'), findsOneWidget);

    // 7 s: the second blink begins.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('第 2 / 2 次'), findsOneWidget);
    expect(find.text('跟我一起，第 2 次——合上，打开。'), findsOneWidget);
    expect(find.text('合上'), findsOneWidget);

    // 9 s: the last blink closes out and the master eases into the hold.
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('收一收'), findsOneWidget);
    expect(find.text('节奏稳了，最后一下，慢一点。'), findsOneWidget);
  });

  testWidgets('pause freezes the master and resume continues the same count', (tester) async {
    await pumpClass(tester);
    await tester.tap(find.text('开始带练'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    expect(find.text('约 16 秒'), findsOneWidget);

    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('已暂停，按「继续」我们再接着练。'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('约 16 秒'), findsOneWidget);
    expect(find.text('已暂停'), findsOneWidget);

    await tester.tap(find.text('继续'));
    await tester.pump();
    expect(find.text('已暂停'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('约 15 秒'), findsOneWidget);
    // The class never restarts from the top on resume.
    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);
  });

  testWidgets('finishing the class records one completion and offers the recap', (tester) async {
    var exited = 0;
    final store = await pumpClass(tester, onExit: () => exited++);
    await tester.tap(find.text('开始带练'));
    await tester.pump();

    // 20 + 10 + 15 + 15 seconds.
    await tester.pump(const Duration(seconds: 60));
    await tester.pump();

    expect(find.text('这一课完成了'), findsOneWidget);
    expect(find.text('跟完 4/4 步 · 本次用时 1 分钟'), findsOneWidget);
    expect(find.text(MasterLesson.completionLine), findsOneWidget);
    // No 查看训练记录 hook was provided, so the button stays hidden.
    expect(find.text('查看训练记录'), findsNothing);

    final completions = store.events.where((e) => e.type.isRoutineCompletion).toList();
    expect(completions, hasLength(1));
    expect(completions.single.type, UsageEventType.breakCompleted);
    expect(completions.single.durationSeconds, 60);

    await tester.tap(find.text('再跟练一遍'));
    await tester.pump();
    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);
    expect(find.text('示范中'), findsOneWidget);

    // Run it out again, then leave through 完成.
    await tester.pump(const Duration(seconds: 60));
    await tester.pump();
    await tester.tap(find.text('完成'));
    await tester.pump();
    expect(exited, 1);
    expect(find.text('开始带练'), findsOneWidget);
  });

  testWidgets('stopping asks once and records an interruption, never a completion', (tester) async {
    final store = await pumpClass(tester);
    await tester.tap(find.text('开始带练'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    await tester.tap(find.text('结束'));
    await tester.pump();
    expect(find.text('结束这次带练？'), findsOneWidget);

    // Cancelling keeps the class running where it was.
    await tester.tap(find.text('取消'));
    await tester.pump();
    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);

    await tester.tap(find.text('结束'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '结束'));
    await tester.pump();
    await tester.pump();

    expect(find.text('这一课先停在这里。'), findsOneWidget);
    expect(store.events.where((e) => e.type.isRoutineCompletion), isEmpty);
    final interrupted = store.events.where((e) => e.type == UsageEventType.interrupted).toList();
    expect(interrupted, hasLength(1));
    expect(interrupted.single.durationSeconds, 5);

    await tester.tap(find.text('重新开始'));
    await tester.pump();
    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);
    expect(find.text('示范中'), findsOneWidget);
  });

  testWidgets('the class lays out without overflow in a compact window', (tester) async {
    tester.view.physicalSize = const Size(960, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MasterClassPage(
          routine: breakRoutine,
          eventStore: RecordedEventStore(),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('开始带练'));
    await tester.tap(find.text('开始带练'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);
  });

  testWidgets('shell navigation reaches the master class', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ClearViewApp(
      usageEventStore: RecordedEventStore(),
      platform: const UnsupportedDesktopPlatform(),
    ));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('大师带练').first);
    await tester.pump();
    await tester.pump();

    expect(find.text('大师临境带练'), findsOneWidget);
    await tester.tap(find.text('开始带练'));
    await tester.pump();
    await tester.pump();
    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);
    expect(find.text('示范中'), findsOneWidget);
  });
}
