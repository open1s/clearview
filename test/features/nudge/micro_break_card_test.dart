import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:clearview/features/nudge/micro_break_card.dart';

void main() {
  Future<void> pumpCard(
    WidgetTester tester, {
    void Function(Duration elapsed)? onCompleted,
    void Function(int minutes)? onSnooze,
    VoidCallback? onClose,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: MicroBreakCard(
            onCompleted: onCompleted,
            onSnooze: onSnooze,
            onClose: onClose,
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('waits in its ready state and never starts by itself',
      (tester) async {
    await pumpCard(tester);
    expect(find.text('工作微休息 · 20-20-20'), findsOneWidget);
    expect(find.text('远眺 20 秒'), findsOneWidget);
    expect(find.text('把视线移到窗外或房间最远处，保持放松 20 秒。'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
    expect(find.text('开始'), findsOneWidget);
    expect(find.text('稍后'), findsOneWidget);
    expect(find.text('结束'), findsNothing);

    // Time passing in the ready state does not consume the step.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('20'), findsOneWidget);
  });

  testWidgets('counts down, pauses and resumes where it stopped', (tester) async {
    await pumpCard(tester);
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('19'), findsOneWidget);

    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(find.text('继续'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('19'), findsOneWidget);

    await tester.tap(find.text('继续'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('18'), findsOneWidget);
  });

  testWidgets('completion reports the time actually spent and closes itself',
      (tester) async {
    final completed = <Duration>[];
    var closed = 0;
    await pumpCard(
      tester,
      onCompleted: completed.add,
      onClose: () => closed++,
    );

    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    await tester.tap(find.text('暂停'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 30));
    await tester.tap(find.text('继续'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 13));

    expect(find.text('眼睛休息好了'), findsOneWidget);
    expect(completed, [const Duration(seconds: 20)]);
    expect(closed, 0);

    // The recap stays briefly, then asks its owner to dismiss the card.
    await tester.pump(const Duration(milliseconds: 1900));
    expect(closed, 1);
    expect(completed, hasLength(1));
  });

  testWidgets('postponing closes through the owner and never completes',
      (tester) async {
    final completed = <Duration>[];
    final snoozed = <int>[];
    await pumpCard(tester, onCompleted: completed.add, onSnooze: snoozed.add);

    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.text('稍后'));
    await tester.pump();

    expect(snoozed, [5]);
    expect(completed, isEmpty);
  });

  testWidgets('ending a running micro-break reports no completion',
      (tester) async {
    final completed = <Duration>[];
    var closed = 0;
    await pumpCard(
      tester,
      onCompleted: completed.add,
      onClose: () => closed++,
    );

    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await tester.tap(find.text('结束'));
    await tester.pump();

    expect(closed, 1);
    expect(completed, isEmpty);
  });
}
