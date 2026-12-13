import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/features/scenario/scenario_mode_page.dart';

void main() {
  testWidgets('renders immersive scene choices and duration presets', (tester) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ScenarioModePage())));
    expect(find.text('深海静流'), findsNWidgets(2));
    expect(find.text('林间微风'), findsOneWidget);
    expect(find.text('星空漫游'), findsOneWidget);
    expect(find.text('20 秒'), findsOneWidget);
    expect(find.text('1 分钟'), findsOneWidget);
    expect(find.text('3 分钟'), findsOneWidget);
    expect(find.text('进入场景'), findsOneWidget);
  });

  testWidgets('scenario can change scene and run a real countdown', (tester) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ScenarioModePage())));
    await tester.tap(find.text('星空漫游'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('COSMIC PAUSE'), findsOneWidget);

    await tester.tap(find.text('20 秒'));
    await tester.pump();
    await tester.tap(find.text('进入场景'));
    await tester.pump();
    expect(find.text('00:20'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:19'), findsOneWidget);
    await tester.tap(find.text('暂停'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('00:19'), findsOneWidget);

    await tester.tap(find.text('继续体验'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 19));
    expect(find.text('完成'), findsOneWidget);
    await tester.tap(find.text('再次体验'));
    await tester.pump();
    expect(find.text('00:20'), findsOneWidget);
  });
}
