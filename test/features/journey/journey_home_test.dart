import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/core/models/usage_event.dart';
import '../../fakes/recorded_event_store.dart';

void main() {
  group('JourneyHomePage states', () {
    testWidgets('recommendation state shows the card with reason and actions', (tester) async {
      await pumpShell(tester);
      await tester.pump();

      expect(find.text('远眺休息'), findsOneWidget);
      expect(find.text('按你的休息计划'), findsOneWidget);
      expect(find.text('开始'), findsOneWidget);
      expect(find.text('稍后提醒'), findsOneWidget);
      expect(find.text('今天不用'), findsOneWidget);
    });

    testWidgets('defer offers inline 5/15/30 minute choices and snoozes the card', (tester) async {
      await pumpShell(tester);
      await tester.pump();

      await tester.tap(find.text('稍后提醒'));
      await tester.pump();
      expect(find.text('5 分钟后'), findsOneWidget);
      expect(find.text('15 分钟后'), findsOneWidget);
      expect(find.text('30 分钟后'), findsOneWidget);

      await tester.tap(find.text('15 分钟后'));
      await tester.pump();
      // Snoozed: the calm state replaces the card, without invented urgency.
      expect(find.text('现在没有需要提醒的事。'), findsOneWidget);
      expect(find.text('开始'), findsNothing);
    });

    testWidgets('no-recommendation state is calm after a fresh break', (tester) async {
      final store = RecordedEventStore(seed: [
        UsageEvent(
          id: 1,
          type: UsageEventType.breakCompleted,
          completedAt: DateTime.now(),
          durationSeconds: 60,
        ),
      ]);
      await pumpShell(tester, eventStore: store);
      await tester.pump();

      expect(find.text('现在没有需要提醒的事。'), findsOneWidget);
      expect(find.text('浏览训练库'), findsOneWidget);
      expect(find.text('开始'), findsNothing);
    });

    testWidgets('active session shows the live routine strip', (tester) async {
      await pumpShell(tester);
      await tester.pump();
      await tester.tap(find.text('开始'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));

      await tester.tap(find.text('引导').first); // sidebar item
      await tester.pump();

      expect(find.text('远眺休息'), findsWidgets); // strip + offstage card
      expect(find.text('第 1 步 · 共 4 步'), findsWidgets);
      expect(find.text('回到引导'), findsOneWidget);
    });

    testWidgets('paused session shows the paused strip', (tester) async {
      await pumpShell(tester);
      await tester.pump();
      await tester.tap(find.text('开始'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));

      await tester.tap(find.text('暂停'));
      await tester.pump();
      await tester.tap(find.text('引导').first);
      await tester.pump();

      expect(find.text('已暂停 · 第 1 步 · 共 4 步'), findsOneWidget);
      expect(find.text('回到引导'), findsOneWidget);
    });

    testWidgets('interrupted session shows the neutral interrupted card', (tester) async {
      await pumpShell(tester);
      await tester.pump();
      await tester.tap(find.text('开始'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));

      await tester.tap(find.text('结束'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('结束').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('引导').first);
      await tester.pump();

      expect(find.text('上次引导被中断了'), findsOneWidget);
      expect(find.text('远眺休息没有完成，可以继续或重新开始。'), findsOneWidget);
      expect(find.text('重新开始'), findsOneWidget);
      expect(find.text('回到引导'), findsOneWidget);
    });

    testWidgets('secondary links keep statistics and settings one tap away', (tester) async {
      await pumpShell(tester);
      await tester.pump();

      await tester.tap(find.text('训练记录').last);
      await tester.pump();
      expect(find.text('这里只记录你在 ClearView 完成的训练；不评估视力，也不推测整体屏幕使用时间。'), findsOneWidget);
      expect(find.text('本地事件存储未连接，训练记录不可用。'), findsOneWidget);

      await tester.tap(find.text('设置').last);
      await tester.pump();
      expect(find.text('按自己的工作节奏调整提醒。'), findsOneWidget);
    });

    testWidgets('reset-to-defaults confirms before discarding preferences', (tester) async {
      await pumpShell(tester);
      await tester.pump();

      await tester.tap(find.text('设置').last);
      await tester.pump();
      // Change a preference so the reset has something to discard.
      await tester.tap(find.text('启用眨眼提示'));
      await tester.pump();
      expect(find.text('启用眨眼提示'), findsOneWidget);

      await tester.tap(find.text('恢复默认设置'));
      await tester.pump();
      expect(find.text('恢复默认设置？'), findsOneWidget);
      expect(find.text('这会把休息间隔、静音时段、提醒方式等全部偏好恢复为默认值。'), findsOneWidget);

      // Cancel keeps the changed preference.
      await tester.tap(find.text('取消'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('恢复默认设置？'), findsNothing);

      // Confirm resets it.
      await tester.tap(find.text('恢复默认设置'));
      await tester.pump();
      await tester.tap(find.text('恢复默认').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // After reset the blink-reminder switch is back on (default true); the
      // dialog is gone.
      expect(find.text('恢复默认设置？'), findsNothing);
    });

    testWidgets('usage figures appear only when the OS reports idle time',
        (tester) async {
      await pumpShell(tester, eventStore: RecordedEventStore());
      await tester.pump();
      expect(find.textContaining('今日已使用电脑'), findsNothing);
      expect(find.text('本地记录 · 未连接系统活动监测'), findsOneWidget);
    });

    testWidgets('active use is counted from idle readings and shown honestly',
        (tester) async {
      final platform = IdleReportingPlatform();
      await pumpShell(tester, eventStore: RecordedEventStore(), platform: platform);
      await tester.pump();
      // First poll: the OS answered, so monitoring is reported.
      expect(find.text('本地记录 · 使用时间监测中'), findsOneWidget);
      expect(find.textContaining('今日已使用电脑'), findsOneWidget);

      // Two active polls five seconds apart credit use time.
      await tester.pump(const Duration(seconds: 5));
      expect(find.textContaining('连续使用'), findsOneWidget);
    });

    testWidgets('statistics count only completions, never guidance signals', (tester) async {
      final store = RecordedEventStore(seed: [
        UsageEvent(
          id: 1,
          type: UsageEventType.breakCompleted,
          completedAt: DateTime.now(),
          durationSeconds: 60,
        ),
        // Signals that must not inflate the 完成引导 metric (FR-06).
        for (var i = 0; i < 3; i++)
          UsageEvent(
            id: 10 + i,
            type: UsageEventType.deferred,
            completedAt: DateTime.now(),
            durationSeconds: 0,
          ),
        UsageEvent(
          id: 20,
          type: UsageEventType.offered,
          completedAt: DateTime.now(),
          durationSeconds: 0,
        ),
      ]);
      await pumpShell(tester, eventStore: store);
      await tester.pump();

      await tester.tap(find.text('训练记录').last);
      await tester.pump();
      await tester.pump(); // let the FutureBuilder's query resolve
      expect(find.text('完成会话'), findsOneWidget);
      expect(find.text('1 分钟'), findsOneWidget); // 累计参与时长
      // The single completion shows as the summary metric and today's chart row.
      expect(find.text('1 次'), findsNWidgets(2));
      // FR-06: offered/deferred signals never inflate the completion counts.
      expect(find.text('5 次'), findsNothing);
      expect(find.text('远眺休息'), findsNWidgets(2)); // breakdown + recent list
    });
  });
}
