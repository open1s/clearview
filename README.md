# ClearView

ClearView is a Windows/macOS desktop assistant for more intentional screen-use habits. It provides gentle blink cues, optional break guidance, short blink-awareness sessions, and usage summaries. It is a habit-support tool, not a medical device or a diagnosis/treatment product.

## Current implementation

- Guided Journey home as the default surface: one recommendation with a plain-language why-now reason, a calm no-recommendation state, an active/paused routine strip, and interrupted-session recovery. Statistics, routine library, and settings stay secondary.
- Step-by-step guided routine player: one step at a time with purpose + instruction, slim progress (never a hero countdown), always-available pause/skip/stop, calm completion recap, reduced-motion support, and screen-reader live-region step announcements.
- Guidance orchestration engine: deterministic recommendations from preferences, recorded events, quiet hours (with overnight wrap), prompt cooldowns, and deferral; every decision carries an explainable reason. When the OS reports idle time, the due signal is measured continuous computer use ("已连续使用约 N 分钟") and away time counts as rest; without that signal it falls back to schedule-based reasons. Nothing infers eye fatigue, gaze, or physiological state.
- Routine catalog in `lib/core/content/` with provenance and review metadata; schema validation refuses routines without complete provenance (FR-05).
- Event taxonomy: offered/accepted/deferred/skipped/interrupted recorded as distinct types alongside break/training completions; deferred or dismissed prompts never count as completions; v1→v2 SQLite migration preserves existing rows; CSV export, explicit deletion, and 90-day retention.
- OS notification delivery with in-app banner fallback when notifications are denied or unavailable; return-to-routine via the in-app banner never auto-starts a routine; duplicate prompts prevented across sleep/resume, restart, and schedule recalculation.
- Active computer-use time detection: the native runners report keyboard/mouse idle time (`CGEventSource` on macOS, `GetLastInputInfo` on Windows) over a `clearview/usage` channel; `UsageTimeTracker` accumulates today's active use and the current continuous stretch, pauses on away time, treats sleep/suspension gaps as rest, resets the stretch on a completed break, and persists today's total. Reminder scheduling consumes the same signal, so prompts follow actual use rather than wall-clock time while someone is away. When the OS gives no idle reading, the UI says monitoring is unavailable and shows no usage numbers.
- Opt-in multi-display break overlays: fullscreen guided break on the primary display plus passive, non-activating overlays on secondary displays, with orphan-free cleanup on pause/stop/completion/disconnect.
- Seamless 20-second micro-break: a compact card docked over whatever screen is open (with a ring countdown), one tap from the tray 「开始 20 秒微休息」 or the home screen; 「稍后 5 分钟」 defers and a finished micro-break records a completed break that resets the continuous-use stretch.
- Settings: break interval, blink cues, reminder style, quiet hours, auto-guide, close-to-tray, launch-at-login preference, and reset-to-defaults (with confirmation), all persisted with validated defaults and legacy fallbacks.
- Native Windows/macOS system tray integration with close-to-tray behavior and reopen/quit actions.
- Calm clinical-soft design system (see `docs/ux-guide.md`): centralized tokens in `lib/ui/theme.dart`, shared visual components in `lib/ui/visuals.dart` (animated background, ring meters, hero status panel, metric tiles, step cues), light/dark following the OS, 40px minimum targets.
- Automated GitHub Actions validation matrix for Windows and macOS: dependency resolution, analysis, tests, native release builds, and downloadable build artifacts.
- `DesktopPlatform` contract separating UI/domain code from operating-system integration.
- 176 unit/widget tests covering the guidance engine, usage tracking, routine player, event store migration, settings, delivery, overlays, micro-breaks, and journey states.

## Not implemented yet

- OS notification tap activation: a delivered OS notification currently has no tap action; return-to-routine works through the in-app banner path. Wiring it requires a `DesktopPlatform` extension plus native work.
- Fullscreen detection of other foreground apps remains unavailable; the app degrades to schedule-based prompting and says so.
- Usage time counts keyboard/mouse activity at the machine (idle below the 2-minute away threshold). It does not identify which app or window is in use, and it is not a measure of gaze, eye state, or attention.
- Statistics report only recorded ClearView events; they do not measure other-app usage or blink-response rates.

## Platform verification status

The GitHub Actions matrix (`.github/workflows/flutter-ci.yml`) is green on both `macos-latest` and `windows-latest`: dependency resolution, analysis, tests, native release builds, and artifact uploads. The following OS integrations are implemented in code but still need a manual two-platform pass on real hardware, which automated CI cannot cover:

- Native overlay window creation on secondary displays (FR-10).
- Real display-topology events from the OS display manager (FR-10).
- OS notification delivery and tap behavior (FR-04).
- Launch-at-login registration end to end (implemented via nativeapi `LaunchAtLogin`: SMAppService on macOS 13+, the Windows Run registry key / Startup folder).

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
