import 'package:flutter_test/flutter_test.dart';
import '../../fakes/recorded_event_store.dart';

void main() {
  group('Settings rail navigation', () {
    testWidgets('tapping a rail item scrolls the page to its section',
        (tester) async {
      await pumpShell(tester);
      await tester.pump();

      await tester.tap(find.text('设置').last);
      await tester.pump();

      // The rail only renders on wide layouts; the test view is 1440 wide.
      expect(find.text('设置导航'), findsOneWidget);

      // 数据与隐私 is the last rail entry; its subtitle is unique to the rail.
      final heading = find.text('数据与隐私').last;
      final topBefore = tester.getRect(heading).top;

      await tester.tap(find.text('仅保存在本机'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final topAfter = tester.getRect(heading).top;
      // The section scrolled up into view.
      expect(topAfter, lessThan(topBefore));
      expect(topAfter, greaterThan(0));
      expect(topAfter, lessThan(1000));
    });

    testWidgets('each rail entry targets a distinct section', (tester) async {
      await pumpShell(tester);
      await tester.pump();
      await tester.tap(find.text('设置').last);
      await tester.pump();

      // 主动引导 sits mid-content; tapping its rail entry brings it on screen.
      final heading = find.text('主动引导').last;
      await tester.tap(find.text('已开启主动推荐'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final rect = tester.getRect(heading);
      expect(rect.top, greaterThan(0));
      expect(rect.bottom, lessThanOrEqualTo(1000));
    });
  });
}
