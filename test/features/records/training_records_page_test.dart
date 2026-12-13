import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/services/usage_event_store.dart';
import 'package:clearview/features/records/training_records_page.dart';
import '../../fakes/recorded_event_store.dart';

/// Fixed clock so period windows and day buckets are deterministic.
final DateTime _fixedNow = DateTime(2026, 12, 14, 12);
DateTime _testClock() => _fixedNow;

UsageEvent _event(
  UsageEventType type,
  DateTime completedAt, {
  int durationSeconds = 0,
  int id = 1,
}) =>
    UsageEvent(
      id: id,
      type: type,
      completedAt: completedAt,
      durationSeconds: durationSeconds,
    );

class _FailingStore implements UsageEventStore {
  @override
  Future<void> record(UsageEventType type, Duration duration) async {}

  @override
  Future<List<UsageEvent>> listSince(DateTime start) async =>
      throw Exception('storage unavailable');

  @override
  Future<void> deleteAll() async {}

  @override
  Future<int> pruneBefore(DateTime cutoff) async => 0;

  @override
  Future<void> close() async {}
}

void main() {
  var browsed = 0;

  Future<void> pumpPage(
    WidgetTester tester, {
    UsageEventStore? store,
  }) async {
    browsed = 0;
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TrainingRecordsPage(
              eventStore: store,
              clock: _testClock,
              onBrowseLibrary: () => browsed++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('empty history explains records appear after a session and offers browse',
      (tester) async {
    await pumpPage(tester, store: RecordedEventStore());

    expect(find.text('还没有训练记录。'), findsOneWidget);
    expect(find.text('完成一次训练后，记录会出现在这里。'), findsOneWidget);

    await tester.tap(find.text('浏览课程'));
    await tester.pump();

    expect(browsed, 1);
  });

  testWidgets('unconnected store states the limitation instead of faking success',
      (tester) async {
    await pumpPage(tester);

    expect(find.text('本地事件存储未连接，训练记录不可用。'), findsOneWidget);
    expect(find.text('完成会话'), findsNothing);
  });

  testWidgets('summary, chart and list derive only from completion events',
      (tester) async {
    final store = RecordedEventStore(seed: [
      _event(UsageEventType.breakCompleted, _fixedNow,
          durationSeconds: 60, id: 1),
      _event(UsageEventType.blinkTrainingCompleted,
          _fixedNow.subtract(const Duration(days: 1)),
          durationSeconds: 120, id: 2),
      // Guidance signals must never inflate the summary (FR-06).
      _event(UsageEventType.offered, _fixedNow, id: 3),
      _event(UsageEventType.deferred, _fixedNow, id: 4),
      _event(UsageEventType.skipped, _fixedNow, id: 5),
      _event(UsageEventType.interrupted, _fixedNow, id: 6),
    ]);
    await pumpPage(tester, store: store);

    expect(find.text('完成会话'), findsOneWidget);
    expect(find.text('2 次'), findsOneWidget); // summary only
    expect(find.text('累计参与时长'), findsOneWidget);
    expect(find.text('3 分钟'), findsOneWidget);
    expect(find.text('使用方案'), findsOneWidget);
    expect(find.text('2 种'), findsOneWidget);

    // Chart has visible day labels and per-day counts.
    expect(find.text('每日完成记录'), findsNothing); // range is part of the title
    expect(find.textContaining('每日完成记录（'), findsOneWidget);
    expect(find.text('12/14'), findsOneWidget);
    expect(find.text('12/13'), findsOneWidget);

    // Protocol breakdown separates completed from interrupted.
    expect(find.textContaining('已完成 1 次'), findsNWidgets(2));
    expect(find.text('中断或提前结束'), findsOneWidget);
    expect(find.text('1 次（未完成，不计入完成记录）'), findsOneWidget);

    // Recent list shows only the two completions with their outcome.
    expect(find.textContaining('· 已完成'), findsNWidgets(2));
    expect(find.text('远眺休息'), findsWidgets);
    expect(find.text('眨眼训练'), findsWidgets);
  });

  testWidgets('period selector updates summary, chart and list consistently',
      (tester) async {
    final store = RecordedEventStore(seed: [
      _event(UsageEventType.breakCompleted, _fixedNow,
          durationSeconds: 60, id: 1),
      _event(UsageEventType.blinkTrainingCompleted,
          _fixedNow.subtract(const Duration(days: 10)),
          durationSeconds: 120, id: 2),
    ]);
    await pumpPage(tester, store: store);

    // Default 近 7 天: only today's session is in scope.
    expect(find.text('1 种'), findsOneWidget);
    expect(find.text('2 种'), findsNothing);

    await tester.tap(find.text('全部'));
    await tester.pump();

    expect(find.text('2 种'), findsOneWidget);
    expect(find.text('1 种'), findsNothing);
  });

  testWidgets('revisiting the page reloads sessions finished while mounted',
      (tester) async {
    final store = RecordedEventStore(seed: [
      _event(UsageEventType.breakCompleted, _fixedNow,
          durationSeconds: 60, id: 1),
    ]);
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final revision = ValueNotifier<int>(0);
    addTearDown(revision.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ValueListenableBuilder<int>(
              valueListenable: revision,
              builder: (context, value, _) => TrainingRecordsPage(
                eventStore: store,
                clock: _testClock,
                revision: value,
                onBrowseLibrary: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('· 已完成'), findsOneWidget);

    store.events.add(_event(UsageEventType.breakCompleted, _fixedNow,
        durationSeconds: 20, id: 2));
    revision.value++;
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('· 已完成'), findsNWidgets(2));
  });

  testWidgets('streak panel counts consecutive completion days and nudges the next milestone',
      (tester) async {
    final store = RecordedEventStore(seed: [
      _event(UsageEventType.breakCompleted, _fixedNow,
          durationSeconds: 60, id: 1),
      _event(UsageEventType.breakCompleted,
          _fixedNow.subtract(const Duration(days: 1)),
          durationSeconds: 60, id: 2),
      _event(UsageEventType.breakCompleted,
          _fixedNow.subtract(const Duration(days: 2)),
          durationSeconds: 60, id: 3),
      // A guidance signal three days back must not extend the streak.
      _event(UsageEventType.offered,
          _fixedNow.subtract(const Duration(days: 3)), id: 4),
    ]);
    await pumpPage(tester, store: store);

    expect(find.text('连续护眼'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('最佳 3 天'), findsOneWidget);
    expect(find.text('今天已经休息过了，继续保持这个节奏。'), findsOneWidget);
    // Next milestone after 3 is 7, so 4 more days.
    expect(find.text('7 天'), findsOneWidget);
    expect(find.text('再来 4 天'), findsOneWidget);
  });

  testWidgets('streak panel keeps the run alive when today is not done yet',
      (tester) async {
    // Yesterday and the day before are done; today is still empty.
    final store = RecordedEventStore(seed: [
      _event(UsageEventType.breakCompleted,
          _fixedNow.subtract(const Duration(days: 1)),
          durationSeconds: 60, id: 1),
      _event(UsageEventType.breakCompleted,
          _fixedNow.subtract(const Duration(days: 2)),
          durationSeconds: 60, id: 2),
    ]);
    await pumpPage(tester, store: store);

    expect(find.text('连续护眼'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('今天还没休息，完成一次就能续上连续记录。'), findsOneWidget);
    // Milestone after 2 is 3, so 1 more day.
    expect(find.text('3 天'), findsOneWidget);
    expect(find.text('再来 1 天'), findsOneWidget);
  });

  testWidgets('storage error state does not fake success', (tester) async {
    await pumpPage(tester, store: _FailingStore());

    expect(find.text('读取训练记录失败。'), findsOneWidget);
    expect(find.text('完成会话'), findsNothing);
    expect(find.text('还没有训练记录。'), findsNothing);

    // Retry stays available; it will fail again but the state stays honest.
    expect(find.text('重试'), findsOneWidget);
  });
}
