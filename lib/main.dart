import 'package:flutter/material.dart';

import 'app.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final eventStore = await SqliteUsageEventStore.open().catchError((Object _) => null);
  runApp(ClearViewApp(
    settingsRepository: SharedPreferencesSettingsRepository(),
    usageEventStore: eventStore,
  ));
}
