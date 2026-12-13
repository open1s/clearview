# ClearView

ClearView is a Windows/macOS desktop assistant for more intentional screen-use habits. It provides gentle blink cues, optional break guidance, short blink-awareness sessions, and usage summaries. It is a habit-support tool, not a medical device or a diagnosis/treatment product.

## Current implementation

- Five-page Flutter desktop UI: Dashboard, Break Guide, Blink Training, Statistics, and Settings.
- Light Material 3 theme and responsive navigation.
- Domain settings model with product-policy constraints (6–8 blink cues/minute; 5–30 minute break interval).
- Lifecycle-safe countdown service for timed sessions.
- `DesktopPlatform` contract separating UI/domain code from operating-system integration.
- Unit/widget tests for settings defaults, settings updates, timer lifecycle, and the dashboard shell.

## Not implemented yet

The platform contract currently has only a safe unsupported fallback. Native system tray integration, OS notifications, launch-at-login registration, fullscreen detection, active-screen-use monitoring, and independent multi-display break overlays still require Windows/macOS implementations. Settings are not persisted yet, and statistics currently use prototype data. Do not interpret the UI's status labels or sample charts as evidence that OS-level monitoring is active.

## Development

Requires Flutter stable with Dart 3.4 or newer.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d macos
# On Windows: flutter run -d windows
```

## Product behavior notes

- Blink cues and break intervals are configurable product choices, not clinically established optimal prescriptions.
- The short blink-awareness sequence is not a clinically validated treatment.
- Break guidance should encourage looking at a real distant object; a screen animation is not a substitute for looking away.
- Reminders should be deferrable and must not forcibly steal focus from full-screen work.

## Architecture direction

Flutter owns presentation and the initial domain layer. `lib/core/platform/desktop_platform.dart` is the boundary for native desktop capabilities. Platform-specific implementations should be added behind this interface rather than leaking OS APIs into widgets. Persistence and event-based statistics should be introduced as separate services in a later milestone.
