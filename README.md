# ClearView

ClearView is a Windows/macOS desktop assistant for more intentional screen-use habits. It provides gentle blink cues, optional break guidance, short blink-awareness sessions, and usage summaries. It is a habit-support tool, not a medical device or a diagnosis/treatment product.

## Current implementation

- Five-page Flutter desktop UI: Dashboard, Break Guide, Blink Training, Statistics, and Settings.
- Light Material 3 theme and responsive desktop/mobile-width navigation.
- Immutable settings model with runtime validation, versioned JSON serialization, and local SharedPreferences persistence (6–8 blink cues/minute; 5–30 minute break interval).
- SQLite-backed local completion event log for finished break and blink-training sessions, with weekly aggregates and in-app statistics.
- Local CSV export, explicit record deletion with confirmation, and automatic 90-day event retention.
- Break and blink-training flows use the shared lifecycle-safe countdown service, with start/pause/resume/reset controls and completion state.
- Automated GitHub Actions validation matrix for Windows and macOS: dependency resolution, analysis, tests, and native desktop release builds.
- `DesktopPlatform` contract separating UI/domain code from operating-system integration, plus a native tray/window runtime.
- Unit/widget tests for settings defaults, timer lifecycle, break controls/completion, all three training phases, and dashboard rendering.

## Not implemented yet

The app now creates a native Windows/macOS tray icon, supports close-to-tray behavior, and provides tray actions to reopen or quit. OS notifications, launch-at-login registration, fullscreen detection of other foreground apps, active-screen-use monitoring, and independent multi-display break overlays remain incomplete. Settings and ClearView completion events are stored locally. Users can export or clear event records; records older than 90 days are pruned on startup. Statistics now report only recorded ClearView break/training events; whole-system active screen time, other-app usage, blink-response rates, and longest uninterrupted screen session are not yet measured. Do not interpret UI labels or sample charts as evidence that OS-level monitoring is active.

## Development

Requires Flutter 3.50 stable with Dart 3.14 or newer. The repository keeps the Flutter source compact; generate the native runner projects once after cloning:

```sh
flutter create --platforms=windows,macos .
flutter pub get
flutter analyze
flutter test
flutter run -d macos
# On Windows: flutter run -d windows
```

## Continuous integration

`.github/workflows/flutter-ci.yml` runs on pushes to `main` and `feature/**`, pull requests, and manual dispatch. It validates on macOS and Windows, generates both desktop runner projects, runs analysis and tests, and builds the native app for the runner OS. A green workflow is required before treating a change as verified.

## Product behavior notes

- Blink cues and break intervals are configurable product choices, not clinically established optimal prescriptions.
- The short blink-awareness sequence is not a clinically validated treatment.
- Break guidance should encourage looking at a real distant object; a screen animation is not a substitute for looking away.
- Reminders should be deferrable and must not forcibly steal focus from full-screen work.

## Architecture direction

Flutter owns presentation and the initial domain layer. `lib/core/platform/desktop_platform.dart` is the boundary for native desktop capabilities; tray and window lifecycle integration live in `desktop_runtime.dart`. Settings and event storage are isolated behind repository interfaces. Monitoring, reminders, and multi-display overlays must remain isolated behind platform services.
