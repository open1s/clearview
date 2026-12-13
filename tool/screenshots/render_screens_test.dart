// Renders real Flutter frames of the main surfaces to PNG files.
// Run with:
//   fvm flutter test --update-goldens tool/screenshots/render_screens_test.dart
// Output lands in screenshots/ at the repository root.
//
// Kept outside test/ because the captured surfaces contain time-relative
// content (greeting, "x minutes ago"), so byte-exact goldens are not stable
// enough to gate the regular suite.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:clearview/app.dart';
import 'package:clearview/core/models/usage_event.dart';
import 'package:clearview/core/services/onboarding_repository.dart';
import 'package:clearview/features/nudge/micro_break_card.dart';

import '../../test/fakes/recorded_event_store.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.view(bytes.buffer);
  final loader = FontLoader(family)..addFont(Future.value(data));
  await loader.load();
}

Future<void> _pumpSized(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(app);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 600));
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('../../screenshots/$name.png'),
  );
}

void main() {
  setUpAll(() async {
    for (final family in ['Ahem', 'Roboto', '.SF UI Text', '.SF UI Display']) {
      await _loadFont(family, '/System/Library/Fonts/Hiragino Sans GB.ttc');
    }
    await _loadFont(
      'MaterialIcons',
      '/Users/gaosg/fvm/versions/3.50.3/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  List<UsageEvent> seededEvents() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 10);
    return [
      for (var day = 0; day < 14; day++)
        for (var n = 0; n < (day % 4 == 0 ? 2 : 1); n++)
          UsageEvent(
            id: day * 10 + n + 1,
            type: n.isEven
                ? UsageEventType.breakCompleted
                : UsageEventType.blinkTrainingCompleted,
            completedAt: today.subtract(Duration(days: day, hours: n)),
            durationSeconds: 60 + day * 5,
          ),
    ];
  }

  testWidgets('01 journey light', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await _shot(tester, '01_journey_light');
  });

  testWidgets('02 library light', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('训练库').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '02_library_light');
  });

  testWidgets('03 library detail', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('训练库').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('眨眼训练'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '03_library_detail');
  });

  testWidgets('04 player active', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await _shot(tester, '04_player_active');
  });

  testWidgets('05 records empty', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore()),
    );
    await tester.tap(find.text('训练记录').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '05_records_empty');
  });

  testWidgets('06 records populated', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('训练记录').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '06_records_populated');
  });

  testWidgets('07 settings', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('设置').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '07_settings');
  });

  testWidgets('08 scenarios', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('训练库').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final scenarioEntry = find.textContaining('沉浸场景');
    if (scenarioEntry.evaluate().isNotEmpty) {
      await tester.tap(scenarioEntry.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await _shot(tester, '08_scenarios');
  });

  testWidgets('09 onboarding', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(
        usageEventStore: RecordedEventStore(seed: seededEvents()),
        onboardingRepository: MemoryOnboardingRepository(false),
      ),
    );
    await _shot(tester, '09_onboarding');
  });

  testWidgets('10 journey dark', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await _shot(tester, '10_journey_dark');
  });

  testWidgets('11 master ready', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('大师带练').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, '11_master_ready');
  });

  testWidgets('12 master lesson', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('大师带练').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('开始带练'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await _shot(tester, '12_master_lesson');
  });

  testWidgets('13 micro break ready', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('20 秒微休息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _shot(tester, '13_micro_break_ready');
  });

  testWidgets('14 micro break running', (tester) async {
    await _pumpSized(
      tester,
      ClearViewApp(usageEventStore: RecordedEventStore(seed: seededEvents())),
    );
    await tester.tap(find.text('20 秒微休息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.descendant(
      of: find.byType(MicroBreakCard),
      matching: find.text('开始'),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await _shot(tester, '14_micro_break_running');
  });
}
