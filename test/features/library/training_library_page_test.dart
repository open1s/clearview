import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:clearview/core/content/routine_catalog.dart';
import 'package:clearview/features/library/training_library_page.dart';

void main() {
  GuideRoutine? startedRoutine;
  var scenariosOpened = 0;

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(1200, 1000),
  }) async {
    startedRoutine = null;
    scenariosOpened = 0;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TrainingLibraryPage(
              onOpenRoutine: (routine) => startedRoutine = routine,
              onOpenScenarios: () => scenariosOpened++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows heading, catalog cards with tier markers and review status',
      (tester) async {
    await pumpPage(tester);

    expect(find.text('训练库'), findsOneWidget);
    expect(find.text('远眺休息'), findsOneWidget);
    expect(find.text('眨眼训练'), findsOneWidget);
    expect(find.text('沉浸场景'), findsOneWidget);
    // Tier markers are text labels, not color-only state; the fourth 'T1'
    // is the tier filter chip.
    expect(find.text('T1'), findsNWidgets(4));
    expect(find.text('已通过内容与无障碍评审'), findsNWidgets(2));
    // No start action is exposed directly on the page.
    expect(find.text('开始训练'), findsNothing);
  });

  testWidgets('wide layout places course cards side by side', (tester) async {
    await pumpPage(tester);

    final first = tester.getRect(find.text('远眺休息'));
    final second = tester.getRect(find.text('眨眼训练'));
    expect(first.center.dy, second.center.dy);
    expect(first.center.dx, lessThan(second.center.dx));
  });

  testWidgets('detail view shows steps, safety notes and provenance before start',
      (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('查看课程').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('远眺放松'), findsOneWidget); // breakRoutine step 1
    expect(find.text('第 1 步 · 远眺放松 · 20 秒'), findsOneWidget);
    expect(find.text('安全说明'), findsOneWidget);
    expect(find.text('来源与评审'), findsOneWidget);
    expect(find.textContaining('ClearView 内部内容评审'), findsOneWidget);
    expect(find.textContaining('内容版本：v2'), findsOneWidget);
    expect(find.textContaining('不是临床处方'), findsOneWidget);

    await tester.tap(find.text('开始训练'));
    await tester.pumpAndSettle();

    expect(startedRoutine, same(breakRoutine));
    expect(find.text('开始训练'), findsNothing); // dialog closed
  });

  testWidgets('scenarios entry opens the scenarios surface', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('打开场景'));
    await tester.pump();

    expect(scenariosOpened, 1);
    expect(startedRoutine, isNull);
  });

  testWidgets('empty filter result offers a reset action', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('T3'));
    await tester.pump();

    expect(find.text('没有符合筛选条件的课程。'), findsOneWidget);
    expect(find.text('远眺休息'), findsNothing);

    await tester.tap(find.text('重置筛选'));
    await tester.pump();

    expect(find.text('远眺休息'), findsOneWidget);
    expect(find.text('没有符合筛选条件的课程。'), findsNothing);
  });

  testWidgets('locked tier note explains governance without a start action',
      (tester) async {
    await pumpPage(tester);

    expect(find.text('康复训练（T3）需要专业指定'), findsOneWidget);
    expect(find.textContaining('合格专业人员评估并指定'), findsOneWidget);
    // The note is informational only: no start button anywhere on the page.
    expect(find.text('开始'), findsNothing);
    expect(find.text('开始训练'), findsNothing);
  });
}
