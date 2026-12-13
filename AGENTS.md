# AGENTS.md

## Project purpose

ClearView is a Windows/macOS Flutter desktop assistant for screen-use habits, blink cues, break guidance, short blink-awareness sessions, and local usage summaries. It is a habit-support product, not a medical device.

## Read before changing code

1. Read `README.md` for the current implementation and development commands.
2. Read `docs/requirements.md` for product scope, priorities, constraints, and acceptance criteria.
3. Inspect the existing implementation and tests before proposing a new abstraction or dependency.
4. Treat the repository as the source of truth. Do not assume a roadmap item is implemented merely because it is documented.

## Toolchain and validation

- Use the Flutter SDK pinned in `.fvmrc` (currently Flutter 3.50.3) through FVM where available.
- Resolve dependencies with `fvm flutter pub get`.
- Run `fvm flutter analyze` and `fvm flutter test` for every code change.
- For desktop-affecting changes, validate native release builds on both Windows and macOS. The CI matrix is the cross-platform verification mechanism.
- Do not report a build, test, or platform behavior as verified unless the corresponding command or CI job actually succeeded.
- Native runner projects may be generated with `fvm flutter create --platforms=windows,macos .` as described in the README. Do not commit generated platform scaffolding unless the task explicitly requires it and its impact is understood.

## Engineering principles

- Prefer small, focused changes that fit the existing architecture. Avoid speculative abstractions, unnecessary dependencies, and broad refactors.
- Keep presentation, domain behavior, persistence, and operating-system integration separated.
- Keep `DesktopPlatform` as the boundary for OS-specific capabilities. Put new Windows/macOS integrations behind narrow platform services rather than scattering platform checks through widgets.
- Preserve lifecycle safety: timers, subscriptions, windows, tray resources, and native callbacks must be stopped or released appropriately.
- Make time-dependent behavior deterministic and testable. Inject clocks/schedulers where needed instead of relying on long real-time waits in tests.
- Validate persisted settings and stored data at boundaries; handle missing, malformed, or older data safely.
- Preserve existing user data during migrations. Destructive resets require explicit user intent.
- Do not introduce a new dependency when the current Flutter/Dart or repository facilities are sufficient.

## Code and comments

- Write code that explains itself through clear names, small functions, and straightforward control flow.
- Do not add comments that merely restate what the next line or function already says.
- Avoid excessive inline comments, generated explanations, and redundant doc comments. Add comments only for non-obvious rationale, invariants, platform workarounds, or externally meaningful contracts.
- Do not add TODO comments as a substitute for tracking unfinished work. Record meaningful follow-up work in an issue or the requirements document.
- Keep formatting consistent with Dart formatter and the repository's lint configuration.

## Product and privacy constraints

- Do not describe ClearView as diagnosing, preventing, or treating an eye condition. Avoid unsupported clinical claims or presenting configurable reminders as medical prescriptions.
- Do not equate ClearView's own timers or completed sessions with whole-system screen time, active-screen time, or operating-system idle time.
- Statistics must describe only the events actually collected. Distinguish recorded ClearView sessions from any future OS-level activity measurement.
- Do not collect or upload screenshots, screen recordings, window titles, keyboard input, or application content.
- Prefer local processing and local storage. Any future network transfer or telemetry requires an explicit product requirement, privacy review, and user-facing disclosure.
- Reminders must be deferrable and must not forcibly steal focus from full-screen work.
- A screen animation is not a substitute for looking away from the display and focusing on a real distant object.

## Workflow and scope control

- Follow the P0–P5 sequence in `docs/requirements.md`. Do not start a later phase while its prerequisite gate is unmet.
- Keep each independently reviewable user story to no more than three working days. Split larger work by platform, capability, or vertical slice.
- Each phase must have its own implementation, tests, and pull request. Include Windows and macOS impact in the plan.
- Do not mix unrelated feature work, cleanup, and formatting into one change.
- Update the README and requirements status when user-visible behavior or delivery status changes.
- Do not mark a requirement complete based only on code presence; require its stated acceptance evidence.
- Keep CI green on both Windows and macOS before treating the baseline as restored. A runner-provisioning failure is an infrastructure blocker, not evidence that application code passed or failed.
