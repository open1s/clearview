# ClearView

ClearView is a Windows/macOS desktop assistant for more intentional screen-use habits. It provides gentle blink cues, optional break guidance, short blink-awareness sessions, and usage summaries. It is a habit-support tool, not a medical device or a diagnosis/treatment product.

## Current implementation

- Six-area Flutter desktop UI: Dashboard, Break Guide, Blink Training, Statistics, Settings, and Immersive Scenarios.
- Immersive Ocean Drift, Forest Breeze, and Cosmic Pause environments with animated native Flutter atmosphere, selectable durations, and a real pause/resume countdown.
- Light Material 3 theme and responsive desktop/mobile-width navigation.
- Immutable settings model with product-policy constraints (6–8 blink cues/minute; 5–30 minute break interval), persisted locally with validated defaults.
- Break and blink-training flows use the shared lifecycle-safe countdown service, with start/pause/resume/reset controls and completion state.
- SQLite-backed local completion event log for finished break and blink-training sessions, with weekly aggregates, CSV export, explicit record deletion, and 90-day retention.
- Native Windows/macOS system tray integration with close-to-tray behavior and reopen/quit actions.
- Deterministic reminder scheduling: blink cues and break reminders fire from user preferences and application state, are suppressed during active sessions and (when configured) fullscreen use, support deferral ("稍后提醒"), and never double-fire after schedule recalculation. Reminders currently surface as in-app, non-focus-stealing banners.
- Automated GitHub Actions validation matrix for Windows and macOS: dependency resolution, analysis, tests, native release builds, and downloadable build artifacts.
- `DesktopPlatform` contract separating UI/domain code from operating-system integration.
- Unit/widget tests for settings defaults, timer lifecycle, break controls/completion, all three training phases, and dashboard rendering.

## Not implemented yet

The app now persists settings and ClearView completion events locally, supports CSV export and explicit record deletion, and prunes events older than 90 days on startup. It also provides a native system tray with close-to-tray behavior and schedules blink cues and break reminders with deferral. Native OS notification delivery and permission handling, launch-at-login registration, fullscreen detection of other foreground apps, active-screen-use monitoring, and independent multi-display break overlays remain incomplete. Statistics report only recorded ClearView break/training events; they do not measure whole-system screen time, other-app usage, or blink-response rates.

## Development

Use FVM with the pinned Flutter 3.50.3 SDK (`.fvmrc`). Install FVM and Xcode on macOS, or Visual Studio with the Desktop development with C++ workload on Windows. The repository keeps the Flutter source compact; generate the native runner projects once after cloning:

```sh
fvm install 3.50.3
fvm use 3.50.3
fvm flutter create --platforms=windows,macos .
fvm flutter pub get
fvm flutter analyze
fvm flutter test
fvm flutter run -d macos
# On Windows: flutter run -d windows
```

## Continuous integration

`.github/workflows/flutter-ci.yml` runs on pushes to `main` and `feature/**`, pull requests, and manual dispatch. It pins Flutter 3.50.3 on macOS and Windows, generates both desktop runner projects, runs analysis and tests, and builds the native app for the runner OS. A green workflow is required before treating a change as verified.

## Product behavior notes

- Blink cues and break intervals are configurable product choices, not clinically established optimal prescriptions.
- The short blink-awareness sequence is not a clinically validated treatment.
- Break guidance should encourage looking at a real distant object; a screen animation is not a substitute for looking away.
- Reminders should be deferrable and must not forcibly steal focus from full-screen work.

## Architecture direction

Flutter owns presentation and the initial domain layer. `lib/core/platform/desktop_platform.dart` remains the boundary for native desktop capabilities; tray and window lifecycle integration live in `desktop_runtime.dart`. Settings and event storage are isolated behind repository/service boundaries. Monitoring, reminders, and multi-display overlays must remain isolated behind platform services.
