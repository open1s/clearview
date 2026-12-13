import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/app.dart';

void main() {
  testWidgets('renders the ClearView dashboard', (tester) async {
    await tester.view.setPhysicalSize(const Size(1440, 1000));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const ClearViewApp());
    expect(find.text('ClearView'), findsOneWidget);
    expect(find.text('今日屏幕使用'), findsOneWidget);
    expect(find.text('今日用眼趋势'), findsOneWidget);
  });
  testWidgets('break session can start, pause, resume and reset', (tester) async {
    await tester.view.setPhysicalSize(const Size(1440, 1000));
    await tester.view.setDevicePixelRatio(1);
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

}
