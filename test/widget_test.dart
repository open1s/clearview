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
}
