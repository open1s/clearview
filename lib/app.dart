import 'package:material_ui/material_ui.dart';
import 'core/platform/desktop_platform.dart';
import 'screens.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';
import 'ui/theme.dart';

class ClearViewApp extends StatelessWidget {
  const ClearViewApp({
    super.key,
    this.settingsRepository,
    this.usageEventStore,
    this.platform = const UnsupportedDesktopPlatform(),
  });

  final SettingsRepository? settingsRepository;
  final UsageEventStore? usageEventStore;
  final DesktopPlatform platform;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ClearView',
        debugShowCheckedModeBanner: false,
        theme: ClearViewTheme.dark(),
        home: ClearViewShell(
          settingsRepository: settingsRepository,
          usageEventStore: usageEventStore,
          platform: platform,
        ),
      );
}
