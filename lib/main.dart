import 'dart:async';
import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/platform/desktop_platform.dart';
import 'core/platform/desktop_runtime.dart';
import 'core/platform/native_desktop_platform.dart';
import 'core/services/onboarding_repository.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  UsageEventStore? eventStore;
  try {
    eventStore = await SqliteUsageEventStore.open();
    await eventStore.pruneBefore(DateTime.now().subtract(const Duration(days: 90)));
  } catch (_) {
    // Database initialization is non-fatal; the app remains usable without local statistics.
  }

  final DesktopPlatform platform =
      (Platform.isWindows || Platform.isMacOS || Platform.isLinux)
      ? const NativeDesktopPlatform()
      : const UnsupportedDesktopPlatform();

  runApp(ClearViewApp(
    settingsRepository: SharedPreferencesSettingsRepository(),
    onboardingRepository: SharedPreferencesOnboardingRepository(),
    usageEventStore: eventStore,
    platform: platform,
  ));

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(DesktopRuntime.instance.initialize().catchError((Object _) {}));
  });
}
