import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';
import 'core/platform/desktop_runtime.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  UsageEventStore? eventStore;
  try {
    eventStore = await SqliteUsageEventStore.open();
    await eventStore.pruneBefore(DateTime.now().subtract(const Duration(days: 90)));
  } catch (_) {
    // Keep the UI available in read-only mode if local database setup fails.
  }
  runApp(ClearViewApp(
    settingsRepository: SharedPreferencesSettingsRepository(),
    usageEventStore: eventStore,
  ));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(DesktopRuntime.instance.initialize().catchError((Object _) {}));
  });
}
