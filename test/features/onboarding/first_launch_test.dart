import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clearview/app.dart';
import 'package:clearview/core/models/clear_view_settings.dart';
import 'package:clearview/core/services/onboarding_repository.dart';
import 'package:clearview/core/services/settings_repository.dart';
import 'package:clearview/features/guide/routine_player_page.dart';
import 'package:clearview/features/onboarding/first_launch_page.dart';

import '../../fakes/recorded_event_store.dart';

/// Records saves so tests can assert the reminder style chosen during
/// onboarding reaches persistence.
class RecordingSettingsRepository implements SettingsRepository {
  ClearViewSettings? lastSaved;

  @override
  Future<ClearViewSettings> load() async => lastSaved ?? const ClearViewSettings();

  @override
  Future<void> save(ClearViewSettings value) async => lastSaved = value;
}

class MemoryOnboardingRepo implements OnboardingRepository {
  MemoryOnboardingRepo(this.completed);

  bool completed;

  @override
  Future<bool> isCompleted() async => completed;

  @override
  Future<void> markCompleted() async => completed = true;
}

Future<void> pumpApp(
  WidgetTester tester, {
  OnboardingRepository? onboarding,
  RecordingSettingsRepository? settings,
  RecordedEventStore? eventStore,
}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ClearViewApp(
    settingsRepository: settings,
    onboardingRepository: onboarding,
    usageEventStore: eventStore,
  ));
}

void main() {
  testWidgets('first launch shows the welcome flow instead of the shell', (tester) async {
    await pumpApp(tester, onboarding: MemoryOnboardingRepo(false));
    await tester.pump();

    expect(find.byType(FirstLaunchPage), findsOneWidget);
    expect(find.text('欢迎使用 ClearView'), findsOneWidget);
    expect(find.text('第 1 步 · 共 3 步'), findsOneWidget);
    // The shell must stay hidden until the flow is dismissed.
    expect(find.text('训练库'), findsNothing);
  });

  testWidgets('a completed onboarding flag goes straight to the shell', (tester) async {
    await pumpApp(tester, onboarding: MemoryOnboardingRepo(true));
    await tester.pump();

    expect(find.byType(FirstLaunchPage), findsNothing);
    expect(find.text('欢迎使用 ClearView'), findsNothing);
  });

  testWidgets('skip leaves the flow, marks it done and lands on the journey', (tester) async {
    final onboarding = MemoryOnboardingRepo(false);
    await pumpApp(tester, onboarding: onboarding);
    await tester.pump();

    await tester.tap(find.text('跳过'));
    await tester.pump();

    expect(find.byType(FirstLaunchPage), findsNothing);
    expect(onboarding.completed, isTrue);
  });

  testWidgets('choosing a reminder style persists it through the settings repository', (tester) async {
    final onboarding = MemoryOnboardingRepo(false);
    final settings = RecordingSettingsRepository();
    await pumpApp(tester, onboarding: onboarding, settings: settings);
    await tester.pump();

    await tester.tap(find.text('开始第一次引导'));
    await tester.pump();
    expect(find.text('选择提醒方式'), findsOneWidget);

    await tester.tap(find.text('标准'));
    await tester.pump();

    expect(settings.lastSaved?.reminderStyle, ReminderStyle.standard);
  });

  testWidgets('finishing the flow starts the first break routine', (tester) async {
    final onboarding = MemoryOnboardingRepo(false);
    final store = RecordedEventStore();
    await pumpApp(tester, onboarding: onboarding, eventStore: store);
    await tester.pump();

    await tester.tap(find.text('开始第一次引导'));
    await tester.pump();
    await tester.tap(find.text('继续'));
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(FirstLaunchPage), findsNothing);
    expect(onboarding.completed, isTrue);
    expect(find.byType(RoutinePlayerPage), findsOneWidget);
    expect(find.text('第 1 步 · 共 4 步'), findsOneWidget);
  });

  testWidgets('the settings shortcut from the flow opens the settings page', (tester) async {
    await pumpApp(tester, onboarding: MemoryOnboardingRepo(false));
    await tester.pump();

    await tester.tap(find.text('先看看设置'));
    await tester.pump();

    expect(find.byType(FirstLaunchPage), findsNothing);
    // The title shows in both the shell header and the settings heading.
    expect(find.text('设置中心'), findsWidgets);
  });
}
