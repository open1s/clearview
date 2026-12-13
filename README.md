# ClearView

ClearView is a Windows/macOS desktop assistant for more intentional screen-use habits. It provides gentle blink cues, optional break guidance, short blink-awareness sessions, and usage summaries. It is a habit-support tool, not a medical device or a diagnosis/treatment product.

## Current implementation

- Guided Journey home as the default surface: one recommendation with a plain-language why-now reason, a calm no-recommendation state, an active/paused routine strip, and interrupted-session recovery. Statistics, routine library, and settings stay secondary.
- Step-by-step guided routine player: one step at a time with purpose + instruction, slim progress (never a hero countdown), always-available pause/skip/stop, calm completion recap, reduced-motion support, and screen-reader live-region step announcements.
- Guidance orchestration engine: deterministic recommendations from preferences, recorded events, quiet hours (with overnight wrap), prompt cooldowns, and deferral; every decision carries an explainable reason; nothing infers eye fatigue, gaze, or physiological state.
- Routine catalog in `lib/core/content/` with provenance and review metadata; schema validation refuses routines without complete provenance (FR-05).
- Event taxonomy: offered/accepted/deferred/skipped/interrupted recorded as distinct types alongside break/training completions; deferred or dismissed prompts never count as completions; v1→v2 SQLite migration preserves existing rows; CSV export, explicit deletion, and 90-day retention.
- OS notification delivery with in-app banner fallback when notifications are denied or unavailable; return-to-routine via the in-app banner never auto-starts a routine; duplicate prompts prevented across sleep/resume, restart, and schedule recalculation.
- Opt-in multi-display break overlays: fullscreen guided break on the primary display plus passive, non-activating overlays on secondary displays, with orphan-free cleanup on pause/stop/completion/disconnect.
- Settings: break interval, blink cues, reminder style, quiet hours, auto-guide, close-to-tray, launch-at-login preference, and reset-to-defaults (with confirmation), all persisted with validated defaults and legacy fallbacks.
- Native Windows/macOS system tray integration with close-to-tray behavior and reopen/quit actions.
- Calm clinical-soft design system (see `docs/ux-guide.md`): centralized tokens in `lib/ui/theme.dart`, light/dark following the OS, 40px minimum targets, no glass/gradients outside the immersive scenarios.
- Automated GitHub Actions validation matrix for Windows and macOS: dependency resolution, analysis, tests, native release builds, and downloadable build artifacts.
- `DesktopPlatform` contract separating UI/domain code from operating-system integration.
- 123 unit/widget tests covering the guidance engine, routine player, event store migration, settings, delivery, overlays, and journey states.

## Not implemented yet

- OS notification tap activation: a delivered OS notification currently has no tap action; return-to-routine works through the in-app banner path. Wiring it requires a `DesktopPlatform` extension plus native work.
- Launch-at-login registration is a persisted preference but not yet registered with the OS.
- Fullscreen detection of other foreground apps and active-screen-use monitoring remain unavailable; the app degrades to schedule-based prompting and says so.
- Statistics report only recorded ClearView events; they do not measure whole-system screen time, other-app usage, or blink-response rates.

## Platform verification status

All checks (`fvm flutter analyze`, `fvm flutter test`) pass locally on macOS with the pinned SDK. The following are **verified on macOS locally only and unverified on Windows** (CI is currently blocked by a GitHub Actions billing issue, not by code):

- Native overlay window creation on secondary displays (FR-10).
- Real display-topology events from the OS display manager (FR-10).
- OS notification delivery and tap behavior (FR-04).
- Launch-at-login registration.

Cross-platform acceptance for FR-04/FR-10 requires the two-platform manual pass once CI is restored.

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
