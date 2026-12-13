import 'package:material_ui/material_ui.dart';
import 'core/platform/desktop_platform.dart';
import 'screens.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';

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
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF3478E5),
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: const Color(0xFFF5F7FA),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE9EDF3)),
            ),
          ),
        ),
        home: ClearViewShell(
          settingsRepository: settingsRepository,
          usageEventStore: usageEventStore,
          platform: platform,
        ),
      );
}
