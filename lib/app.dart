import 'package:material_ui/material_ui.dart';
import 'core/platform/desktop_platform.dart';
import 'screens.dart';
import 'core/services/onboarding_repository.dart';
import 'core/services/settings_repository.dart';
import 'core/services/usage_event_store.dart';
import 'ui/theme.dart';

class ClearViewApp extends StatelessWidget {
  const ClearViewApp({
    super.key,
    this.settingsRepository,
    this.usageEventStore,
    this.onboardingRepository,
    this.platform = const UnsupportedDesktopPlatform(),
    this.clock,
  });

  final SettingsRepository? settingsRepository;
  final UsageEventStore? usageEventStore;
  final OnboardingRepository? onboardingRepository;
  final DesktopPlatform platform;

  /// Injected clock for deterministic time-dependent surfaces in tests.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ClearView',
        debugShowCheckedModeBanner: false,
        // ThemeMode.system keeps CvPalette.of (platform brightness) and the
        // ThemeData brightness consistent (ux-guide §8).
        theme: ClearViewTheme.light(),
        darkTheme: ClearViewTheme.dark(),
        themeMode: ThemeMode.system,
        home: ClearViewShell(
          settingsRepository: settingsRepository,
          usageEventStore: usageEventStore,
          onboardingRepository: onboardingRepository,
          platform: platform,
          clock: clock,
        ),
      );
}
