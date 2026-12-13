# AGENTS.md

## Product direction

ClearView is a proactive, guided eye-care-habit assistant for Windows and macOS desktops. Its primary job is to guide a person through useful, safe screen-use and eye-rest habits at the right moments—not to present a timer, statistics dashboard, or settings manager as the product.

Read `docs/requirements.md` before product or UX work. The guided experience and its orchestration are the product; timers, notifications, statistics, settings, tray support, and platform signals are supporting capabilities.

## Read before changing code

1. Read `README.md` for the current implementation and development commands.
2. Read `docs/requirements.md` for product scope, guided experience, constraints, priorities, and acceptance criteria.
3. Inspect the existing implementation and tests before proposing a new abstraction or dependency.
4. Treat the repository as the source of truth. Do not assume a roadmap item is implemented merely because it is documented.

## Experience and interaction principles

- Lead with a clear "what should I do now?" guided experience, not a timer or analytics dashboard.
- The app should proactively decide when a gentle prompt is appropriate and then guide the user through a complete, understandable routine.
- A guidance flow must explain the purpose of each step, show progress in context, and transition naturally between steps. A countdown may support a step but must never be the whole interaction.
- Keep the user in control: allow skip, pause, defer, stop, and reminder preferences. Never trap the user, force focus, or punish missed sessions.
- Adapt guidance only from signals the product actually has and is permitted to use. Clearly distinguish observed facts, user preferences, and estimates.
- Do not fabricate health status, eye fatigue, blink rate, gaze, or screen-time measurements.
- Keep Statistics and Settings secondary to the main guided journey. Do not make users configure every detail before receiving value.
- Use plain, calm, non-alarmist language. Do not shame users for ignoring reminders or missing routines.
- Guidance content must be safe, age-appropriate, and reviewed before being presented as health advice.

## Toolchain and validation

- Use the Flutter SDK pinned in `.fvmrc` (currently Flutter 3.50.3) through FVM where available.
- Resolve dependencies with `fvm flutter pub get`.
- Run `fvm flutter analyze` and `fvm flutter test` for every code change.
- For desktop-affecting changes, validate native release builds on both Windows and macOS. The CI matrix is the cross-platform verification mechanism.
- Do not report a build, test, or platform behavior as verified unless the corresponding command or CI job actually succeeded.
- Native runner projects may be generated with `fvm flutter create --platforms=windows,macos .` as described in the README. Do not commit generated platform scaffolding unless the task explicitly requires it and its impact is understood.

## Engineering principles

- Prefer small, focused changes that fit the existing architecture. Avoid speculative abstractions, unnecessary dependencies, and broad refactors.
- Keep presentation, guidance policy/orchestration, domain behavior, persistence, and operating-system integration separated.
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

## Health, product, and privacy constraints

- ClearView supports general healthy screen-use habits; it is not a medical device and must not diagnose, prevent, or treat eye disease or other medical conditions.
- Do not present fixed schedules, blink frequencies, exercises, or durations as medically prescribed or clinically proven without an appropriate evidence review.
- Guidance may include low-risk habits such as looking away at a distant object, taking a comfortable break, blinking naturally, and adjusting posture or display comfort. Do not encourage pressing or rubbing the eyes, staring contests, painful movements, or continuing an activity that causes discomfort.
- If a user reports persistent pain, sudden vision changes, or other concerning symptoms, the product must not attempt diagnosis; it should advise stopping the exercise and seeking appropriate help from a qualified adult/health professional.
- Do not equate ClearView's own timers or completed sessions with whole-system screen time, active-screen time, or operating-system idle time.
- Do not infer eye strain, fatigue, gaze direction, or blink rate from unrelated activity signals.
- Do not collect or upload screenshots, screen recordings, window titles, keyboard input, or application content.
- Prefer local processing and local storage. Any future network transfer or telemetry requires an explicit product requirement, privacy review, and user-facing disclosure.
- Reminders must be deferrable and must not forcibly steal focus from full-screen work.
- A screen animation is not a substitute for looking away from the display and focusing on a real distant object.

## Workflow and scope control

- Follow the roadmap and release gates in `docs/requirements.md`. Do not start a later phase while its prerequisite gate is unmet.
- Keep each independently reviewable user story to no more than three working days. Split larger work by platform, capability, or vertical slice.
- Each phase must have its own implementation, tests, and pull request. Include Windows and macOS impact in the plan.
- Do not mix unrelated feature work, cleanup, and formatting into one change.
- Update the README and requirements status when user-visible behavior or delivery status changes.
- Do not mark a requirement complete based only on code presence; require its stated acceptance evidence.
- Keep CI green on both Windows and macOS before treating the baseline as restored. A billing or runner-provisioning failure is an infrastructure blocker, not evidence that application code passed or failed.
