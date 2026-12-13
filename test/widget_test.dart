import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/app.dart';

void main() {
  testWidgets('renders the ClearView dashboard', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const ClearViewApp());
    expect(find.textContaining('ClearView'), findsOneWidget);
    expect(find.text('本地事件存储未连接。当前不展示模拟统计数据。'), findsOneWidget);
    expect(find.text('本地事件趋势尚不可用。'), findsOneWidget);
  });
  testWidgets('break session can start, pause, resume and reset', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ClearViewApp());
    await tester.tap(find.text('开始休息'));
    await tester.pumpAndSettle();

    expect(find.text('00:20'), findsOneWidget);
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:19'), findsOneWidget);

    await tester.tap(find.text('暂停'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('00:19'), findsOneWidget);

    await tester.tap(find.text('继续'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:18'), findsOneWidget);

    await tester.tap(find.text('重置'));
    await tester.pump();
    expect(find.text('00:20'), findsOneWidget);
  });

  testWidgets('break session completes at zero', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ClearViewApp());
    await tester.tap(find.text('开始休息'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));

    expect(find.text('已完成'), findsOneWidget);
    expect(find.text('本次流程已结束，可以按自己的节奏返回工作。'), findsOneWidget);
  });

  testWidgets('blink training follows its three timed phases', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ClearViewApp());
    await tester.tap(find.text('眨眼练习'));
    await tester.pumpAndSettle();

    expect(find.text('02:00'), findsOneWidget);
    expect(find.text('阶段 1/3 · 自然眨眼'), findsOneWidget);
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('阶段 2/3 · 轻柔完整眨眼'), findsOneWidget);

    await tester.pump(const Duration(seconds: 60));
    expect(find.text('阶段 3/3 · 自然恢复'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('已完成'), findsOneWidget);
  });

}
