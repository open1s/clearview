import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:clearview/core/models/clear_view_settings.dart';
import 'package:clearview/core/services/settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('persists and restores settings', () async {
    final repository = SharedPreferencesSettingsRepository();
    final settings = const ClearViewSettings().copyWith(
      breakIntervalMinutes: 15,
      blinkRatePerMinute: 6,
      gentleReminders: false,
    );

    await repository.save(settings);
    final restored = await repository.load();

    expect(restored.breakIntervalMinutes, 15);
    expect(restored.blinkRatePerMinute, 6);
    expect(restored.gentleReminders, isFalse);
  });

  test('falls back to defaults when stored JSON is malformed', () async {
    SharedPreferences.setMockInitialValues({'clearview.settings.v1': '{broken'});
    final restored = await SharedPreferencesSettingsRepository().load();
    expect(restored.breakIntervalMinutes, 10);
    expect(restored.blinkRatePerMinute, 8);
  });

  test('settings JSON round trip preserves all fields', () {
    const settings = ClearViewSettings(
      blinkRatePerMinute: 7,
      breakIntervalMinutes: 20,
      blinkRemindersEnabled: false,
      gentleReminders: false,
      launchAtLogin: true,
      pauseDuringFullscreen: false,
      reminderStyle: ReminderStyle.silent,
    );
    final restored = ClearViewSettings.fromJson(settings.toJson());
    expect(restored.toJson(), settings.toJson());
    expect(restored.validate(), isEmpty);
  });
}
