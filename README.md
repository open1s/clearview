# ClearView

ClearView is a Windows/macOS desktop assistant for more intentional screen-use habits. It provides gentle blink cues, optional break guidance, short blink-awareness sessions, and usage summaries. It is a habit-support tool, not a medical device or a diagnosis/treatment product.

## Current implementation

- Six-area Flutter desktop UI: Dashboard, Break Guide, Blink Training, Statistics, Settings, and Immersive Scenarios.
- Immersive scenario experience with animated Ocean Drift, Forest Breeze, and Cosmic Pause environments, selectable break durations, and a real pause/resume countdown.
- Light Material 3 theme and responsive desktop/mobile-width navigation.
- Immutable settings model with product-policy constraints (6–8 blink cues/minute; 5–30 minute break interval).
- Break and blink-training flows use the shared lifecycle-safe countdown service, with start/pause/resume/reset controls and completion state.
- Automated GitHub Actions validation matrix for Windows and macOS: dependency resolution, analysis, tests, and native desktop release builds.
- `DesktopPlatform` contract separating UI/domain code from operating-system integration.
- Unit/widget tests for settings defaults, timer lifecycle, break controls/completion, all three training phases, and dashboard rendering.

## Not implemented yet

The platform contract currently has only a safe unsupported fallback. Native system tray integration, OS notifications, launch-at-login registration, fullscreen detection, active-screen-use monitoring, and independent multi-display break overlays still require Windows/macOS implementations. Settings are in-memory only and statistics are prototype data. Do not interpret UI labels or sample charts as evidence that OS-level monitoring is active.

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

Flutter owns presentation and the initial domain layer. `lib/core/platform/desktop_platform.dart` is the boundary for native desktop capabilities. Platform-specific implementations should be added behind this interface rather than leaking OS APIs into widgets. Persistence and event-based statistics should be introduced as separate services in a later milestone.
