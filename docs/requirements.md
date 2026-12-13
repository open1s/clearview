# ClearView Product Requirements

- **Document status:** Baseline requirements and delivery plan
- **Product:** ClearView
- **Platforms:** Windows and macOS desktop
- **Client framework:** Flutter
- **Pinned SDK:** Flutter 3.50.3 (`.fvmrc`)
- **Current repository version:** 0.2.0+1
- **Last reviewed:** 2026-12-13

## 1. Product overview

ClearView is a desktop assistant that helps people build more intentional screen-use habits through gentle blink cues, optional break guidance, short blink-awareness sessions, and summaries of ClearView-recorded activity.

ClearView is a habit-support and productivity tool. It is not a medical device and must not claim to diagnose, prevent, or treat eye disease or other medical conditions.

### 1.1 Product goals

1. Provide understandable, low-disruption reminders and guided sessions.
2. Let users configure reminder frequency and session behavior.
3. Record ClearView session events locally so summaries and exports are traceable to actual events.
4. Behave consistently on Windows and macOS, with platform differences isolated behind explicit interfaces.
5. Minimize data collection and keep user activity data local by default.
6. Make the product reliable during long-running desktop use, including sleep/resume, app close/reopen, and multi-display setups.

### 1.2 Non-goals

- Medical diagnosis, treatment, clinical monitoring, or claims of clinically proven efficacy.
- Measuring gaze direction, blink rate from a camera, or physiological state.
- Capturing screenshots, screen recordings, keyboard input, window titles, or application contents.
- Uploading user activity data or providing cloud analytics in the current product scope.
- Claiming whole-device screen time from ClearView's own countdowns or completed-session records.

## 2. Users and primary workflows

### 2.1 Primary user

A desktop user who wants lightweight reminders and simple visibility into their use of ClearView's break and blink-training features.

### 2.2 Core workflows

1. Open Dashboard and understand today's ClearView-recorded activity and available actions.
2. Configure blink cues, break intervals, and other supported preferences in Settings.
3. Start, pause, resume, reset, and complete a break guidance session.
4. Complete the short blink-awareness training sequence.
5. Review weekly usage summaries and export recorded events as CSV.
6. Close the window to the system tray where supported, then reopen or quit from the tray.

## 3. Product surfaces

The current application contains six areas:

| Area | Requirement |
|---|---|
| Dashboard | Show a clear overview and entry points to the main workflows. |
| Break Guide | Provide an optional guided break countdown with start, pause, resume, reset, and completion states. |
| Blink Training | Provide a short, three-phase blink-awareness session with visible phase and completion states. |
| Statistics | Summarize only persisted ClearView events; provide CSV export and explicit record deletion. |
| Settings | Expose validated preferences with safe defaults and local persistence. |
| Immersive Scenarios | Offer optional visual environments for a break session without implying that an animation replaces looking away from the display. |

The product should retain a calm, light visual theme, readable desktop layouts, and responsive behavior at narrower window sizes. Keyboard accessibility and sensible focus order are required for interactive controls.

## 4. Functional requirements

### FR-01 Dashboard

- Present a concise summary of ClearView activity for the current day.
- Provide direct navigation to Break Guide, Blink Training, Statistics, Settings, and Immersive Scenarios.
- Clearly label unavailable measurements. Do not present a placeholder or estimate as measured screen time.
- Dashboard summaries must be derived from persisted records or explicitly labeled configuration/state.

**Acceptance:** Dashboard renders without overflow at supported desktop window sizes; summary values reconcile with the local event store; no unsupported whole-system screen-time claim is displayed.

### FR-02 Blink cues and settings

- Allow users to configure the blink-cue frequency within the product's current policy range of 6–8 cues per minute.
- Allow users to configure the break interval within the current product policy range of 5–30 minutes.
- Validate values at the model/repository boundary, not only in UI controls.
- Persist settings locally and restore validated values on restart.
- Missing or invalid persisted values must fall back to documented safe defaults.

These ranges are configurable product decisions, not clinically established prescriptions.

**Acceptance:** Unit tests cover defaults, lower/upper bounds, out-of-range values, malformed persisted values, and restart persistence.

### FR-03 Break guidance

- Provide an optional 20-second guided break countdown as the current baseline interaction.
- Support start, pause, resume, reset, and completion.
- Prevent duplicate active timers and clean up timer resources when the owning lifecycle ends.
- Completion must create one local usage event; pause, reset, or cancellation must not be recorded as a completed session.
- Break guidance should encourage the user to look away from the display and focus on a real distant object.

**Acceptance:** Deterministic tests cover every state transition, zero-time completion, repeated actions, lifecycle cleanup, and exactly-once event recording.

### FR-04 Blink-awareness training

- Provide a three-phase sequence with durations of 30 seconds, 60 seconds, and 30 seconds.
- Show the current phase, remaining time, and a clear completion state.
- Support the lifecycle controls defined by the shared session timer.
- Record a completion event only after the full sequence finishes.

The sequence is an awareness exercise, not a clinically validated treatment.

**Acceptance:** Tests verify phase order, phase durations, pause/resume behavior, reset behavior, completion, and exactly-once persistence.

### FR-05 Statistics and event history

- Store completed ClearView break and blink-training sessions locally in SQLite.
- Provide weekly aggregates based on stored event timestamps.
- Provide CSV export of the recorded event data.
- Allow users to explicitly delete stored records.
- Apply the current 90-day retention policy on startup.
- Statistics must state what they measure and must not imply that they measure all computer use, other applications, active screen time, or physiological blink responses.

**Acceptance:** Repository tests cover insert/read, aggregation boundaries, export field correctness, deletion, and retention cutoff behavior. Aggregates must reconcile with source events.

### FR-06 System tray and window lifecycle

- Provide native Windows/macOS tray integration where supported.
- Support close-to-tray behavior and tray actions to reopen and quit.
- Avoid orphaned processes, duplicate tray instances, and leaked native resources.
- Keep platform-specific behavior behind the desktop platform/runtime boundary.

**Acceptance:** Verify tray menu actions, close/reopen/quit lifecycle, and resource cleanup independently on Windows and macOS.

### FR-07 Operating-system notifications (planned)

- Schedule notifications from user preferences and actual application state.
- Support notification permission denial, unavailable notification services, and user-disabled reminders without crashing.
- Notifications must be deferrable or dismissible and must not forcibly steal focus.
- Avoid duplicate notifications after sleep/resume, app restart, or schedule recalculation.
- Do not treat a scheduled notification as proof that a user saw or acted on it.

**Acceptance:** Platform tests or documented manual test evidence cover permission granted/denied, disabled reminders, schedule changes, sleep/resume, duplicate prevention, and deferral.

### FR-08 Fullscreen and idle-state detection (planned)

- Detect only the minimum OS state needed to decide whether a reminder should be deferred.
- Distinguish OS idle/activity signals from ClearView's internal timer state.
- Define platform-specific capability availability and failure behavior.
- When detection is unavailable or permission is denied, use a documented conservative fallback; do not silently claim detection succeeded.
- Do not collect screenshots, window titles, keyboard content, or application content.

**Acceptance:** Tests cover active/idle transitions, fullscreen transitions, permission/API failure, sleep/resume, and fallback behavior on both platforms. UI and statistics must not misrepresent the signal as total screen time.

### FR-09 Launch at login and tray preferences (planned)

- Allow users to enable or disable launch at login where the OS supports it.
- Persist the user's preference and reconcile it with actual OS registration state.
- Handle unsupported OS versions, permission denial, and registration failure explicitly.
- Provide clear settings for tray behavior, including close-to-tray where supported.

**Acceptance:** Verify enable, disable, already-registered, registration failure, restart persistence, and uninstall/cleanup behavior on both platforms.

### FR-10 Multi-display break overlay (planned)

- Support an independent break overlay on each connected display.
- Track display topology changes, docking/undocking, resolution changes, and display removal during a session.
- Avoid stealing focus unexpectedly and provide a reliable exit/skip path.
- Ensure overlays are removed when a session ends, the app quits, or a display disconnects.
- Respect OS windowing and accessibility behavior.

**Acceptance:** Manual and automated platform tests cover one display, multiple displays, topology changes during a session, cancellation, app shutdown, and overlay cleanup on Windows and macOS.

### FR-11 Packaging, signing, and upgrades (planned)

- Produce reproducible Windows and macOS release artifacts.
- Define signing/notarization requirements and secret handling before enabling release signing.
- Provide an upgrade path that preserves user settings and event history.
- Define uninstall behavior, data-retention behavior, and rollback/recovery expectations.
- Do not publish unsigned or unnotarized artifacts as production-ready where platform policy requires signing.

**Acceptance:** Clean-machine installation, launch, upgrade, data preservation, uninstall, and signature verification are documented and tested on both platforms.

## 5. Privacy, security, and data requirements

1. Local-first: settings and usage events remain on the user's device in the current scope.
2. Data minimization: collect only ClearView feature events needed for the product's own summaries.
3. No screen-content collection: screenshots, recordings, window titles, keyboard input, and application content are out of scope.
4. Transparent metrics: every statistic must be traceable to a defined event or explicitly identified OS signal.
5. Explicit deletion: user-requested deletion must remove the corresponding local records.
6. Retention: apply the documented 90-day event retention policy; tests must establish the exact cutoff semantics.
7. Safe persistence: validate deserialized settings and handle database errors without silently fabricating data.
8. No telemetry or remote sync without a separate approved requirement, privacy review, and user disclosure.

## 6. Non-functional requirements

### NFR-01 Reliability

- Timers and scheduled work must behave correctly across pause/resume, app lifecycle transitions, system sleep, and clock changes.
- A recoverable platform capability failure must not crash the entire application.
- Persisted data must survive normal application upgrades.

### NFR-02 Cross-platform consistency

- Windows and macOS are first-class supported desktop targets.
- Shared domain behavior should be consistent; native differences belong behind platform interfaces.
- A feature is not complete until its acceptance evidence covers both platforms or explicitly documents a platform limitation.

### NFR-03 Performance

- Avoid unnecessary periodic work and excessive wakeups.
- Keep event aggregation and export proportional to the selected data range.
- Do not introduce heavyweight dependencies for small platform or persistence tasks without evidence.

### NFR-04 Accessibility and usability

- Controls must have meaningful labels and visible focus states.
- Keyboard navigation must cover primary workflows.
- Reminders and overlays must be dismissible/deferable and must not trap users.

### NFR-05 Maintainability

- Keep presentation, domain logic, persistence, and OS integration separated.
- Use deterministic tests for timers and schedules.
- Keep comments concise; document non-obvious invariants and platform workarounds rather than restating code.

## 7. Architecture constraints

- Flutter owns presentation and shared application/domain behavior.
- `DesktopPlatform` is the boundary for OS-specific capabilities.
- `desktop_runtime.dart` owns desktop runtime integration such as tray/window lifecycle.
- Settings and event persistence remain behind repository/service boundaries.
- New notification, activity-detection, login-startup, and overlay capabilities must be isolated behind narrow platform services.
- Avoid coupling business rules directly to Flutter widgets or platform-specific APIs.
- Do not add cloud services or network dependencies for current local-only requirements.

## 8. Delivery roadmap and release gates

Work must follow this order. Each phase is independently planned, implemented, tested, and reviewed in its own pull request.

| Priority | Scope | Exit criteria | Status |
|---|---|---|---|
| P0 | Restore Windows/macOS CI baseline | Both matrix jobs complete dependency resolution, analysis, tests, native release build, and artifact upload successfully. | **Blocked / not accepted** |
| P1 | Reminder scheduling and OS notifications | Reliable schedule, permission handling, deferral, sleep/resume behavior, and cross-platform tests. | Implemented locally (2026-12-13): deterministic reminder scheduling with unit tests; `NativeDesktopPlatform` delivers OS notifications via nativeapi's `NotificationManager` (stable tag prevents duplicates, `isSupported`/`initialize` failure falls back to in-app snackbar with deferral). macOS debug build links successfully; Windows build and on-screen notification verification still require CI (blocked on billing). |
| P2 | Fullscreen and OS idle/activity detection | Accurate platform signals, explicit fallback behavior, privacy review, and tests. | Partially implemented: `SystemStateMonitor` polls the `DesktopPlatform` signals with tests; nativeapi 0.6.3 exposes no frontmost-app fullscreen or system idle-time API, so `NativeDesktopPlatform` returns the documented conservative fallbacks (`false` / `null`) and the settings UI states the options are not yet effective. Needs a native capability source before it can be completed. |
| P3 | Launch at login and tray settings | Persisted preferences, OS registration lifecycle, and Windows/macOS verification. | Implemented locally (2026-12-13): launch-at-login registers via nativeapi `LaunchAtLogin` (`setProgram` + `enable`/`disable`, explicit failure surfaced in settings UI); tray integration and close-to-tray live in `DesktopRuntime` with a persisted `closeToTray` preference (default true) and settings toggle. Windows/macOS runtime verification still requires CI. |
| P4 | Multi-display rest overlays | Independent overlays, topology-change handling, cleanup, and cross-platform verification. | Not started |
| P5 | Packaging, signing, and upgrades | Reproducible signed release artifacts, upgrade/data-preservation tests, and uninstall behavior. | Not started |

### P0 current blocker

The CI workflow is configured for `macos-latest` and `windows-latest`, using Flutter 3.50.3. PR #8 updated the Windows unzip setup and Flutter test view API usage, and was merged into main.

The main push run `49065551947` (run number 103, head `dea9df28b997c66fdbe0c13a486f40ff9831c12a`) failed on both jobs before any steps ran. The recorded jobs had `runner_id=0`, empty runner names, and empty step arrays; downloadable job logs were unavailable. This is evidence of a runner/job initialization failure, but does not establish its underlying cause.

Run `49069096210` (main push of PR #9, 2026-12-13) established the concrete cause: both jobs were never started, with the annotation "The job was not started because recent account payments have failed or your spending limit needs to be increased." The blocker is GitHub Actions billing/spending limit configuration in the repository owner's account settings, not the workflow, the runner image, or application code. Resolve the billing issue, then rerun the same main commit.

Separately, the local pinned-SDK baseline (Flutter 3.50.3) had one failing widget test and 22 analyzer issues that would have failed CI's analyze/test steps once runners start; these were fixed on 2026-12-13 (migration to `package:material_ui`, `RadioGroup` adoption, `Material` ancestry for tiles inside decorated containers, stale dashboard test expectations). `flutter analyze` and `flutter test` now pass locally on the pinned SDK.

Do not change application code to address the billing failure. Resolve the GitHub Actions billing/spending-limit issue, then rerun the same main commit. P0 is complete only when both Windows and macOS jobs reach and pass all configured steps, including native release builds and artifact uploads.

## 9. User-story sizing and delivery rules

- Split work into user stories of no more than **three working days**.
- Each story must state user value, scope, platform impact, acceptance criteria, test plan, and dependencies.
- Split cross-platform work into independently verifiable slices where that reduces risk, but retain an explicit Windows/macOS completion gate for the feature.
- Every phase gets its own pull request; avoid bundling unrelated phases.
- Update this document's status only after acceptance evidence exists.
- A CI infrastructure failure is neither a code pass nor a code failure; record it as a blocker and preserve the distinction.

## 10. Definition of Done

A requirement is done only when all applicable items are satisfied:

- Behavior matches the requirement and documented constraints.
- Unit/widget tests cover business rules, boundary cases, and failure paths.
- `flutter analyze` and `flutter test` pass on the pinned SDK.
- Windows and macOS native builds pass for desktop-impacting work.
- Manual platform checks are recorded for OS integration that cannot be fully automated.
- Privacy and accessibility implications have been reviewed.
- README and this requirements document reflect the shipped behavior.
- The pull request contains only the intended scope and has been reviewed.
