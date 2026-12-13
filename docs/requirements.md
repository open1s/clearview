# ClearView Product Requirements

- **Document status:** Product direction revision
- **Product:** ClearView
- **Positioning:** Proactive guided eye-care-habit assistant
- **Platforms:** Windows and macOS desktop
- **Client framework:** Flutter
- **Pinned SDK:** Flutter 3.50.3 (`.fvmrc`)
- **Last reviewed:** 2026-12-13

## 1. Product vision

ClearView should actively guide users through healthy screen-use and eye-rest habits. It must not feel like a countdown timer surrounded by a dashboard and settings pages.

The primary user value is: **ClearView notices when a useful intervention may be appropriate, explains what to do, guides the user through it step by step, and helps the habit become sustainable.**

The product is a proactive guide, not a passive tracker.

### 1.1 Product promise

When a user opens ClearView—or receives an appropriate prompt—the product should be able to answer:

1. **Why now?** Explain briefly why a break or habit prompt is being suggested, using only signals actually available.
2. **What should I do?** Recommend one suitable, safe activity rather than presenting a list of timers.
3. **Guide me through it.** Lead the user step by step with clear instructions, visual cues, and meaningful transitions.
4. **What next?** Close the experience with a calm completion message and an appropriate next recommendation.
5. **Am I building a habit?** Show useful progress based on completed guidance, not invented health metrics.

### 1.2 Product goals

- Make the guided journey the primary experience and default entry point.
- Provide proactive, context-sensitive guidance with sensible defaults; users should not need to configure every interval or manually start every routine.
- Turn individual activities into coherent guided routines with a beginning, sequence, completion, and follow-up.
- Adapt timing and recommendations to user preferences, actual application state, and permitted OS signals.
- Build sustainable habits without guilt, pressure, or disruptive interruptions.
- Keep data local by default and make every displayed metric traceable to its source.

### 1.3 Non-goals and boundaries

- Medical diagnosis, treatment, clinical monitoring, or claims of preventing or curing eye conditions.
- Replacing an optometrist, ophthalmologist, or other qualified health professional.
- Measuring gaze direction, physiological blink rate, or eye fatigue using a camera or unsupported inference.
- Capturing screenshots, screen recordings, keyboard input, window titles, or application contents.
- Claiming whole-device screen time from ClearView's own timers or completed-session records.
- Treating a timer, notification, statistics page, or configuration panel as the complete product experience.

## 2. Target user experience

### 2.1 Primary interaction model: Guided Journey

The main surface should be a **Guided Journey** (working name), not a traditional Dashboard.

It should answer "What should I do now?" and provide one primary recommended action. Supporting information and controls remain available but visually secondary.

A typical journey:

1. The guidance engine evaluates current schedule, user preferences, recent ClearView activity, and available OS context.
2. It decides whether to do nothing, prepare a future prompt, or offer a guidance session.
3. When appropriate, it presents a concise, non-blocking invitation with a reason.
4. If accepted, the user enters a guided routine. The app explains each step and moves through the sequence without requiring the user to operate a timer manually.
5. The user can pause, skip a step, defer, or end the routine at any time.
6. The app records only the interaction events needed for local progress and future scheduling.
7. The engine uses the result to avoid repetitive prompts and select a sensible next recommendation.

The engine may act proactively, but it must not launch an intrusive full-screen routine without user consent.

### 2.2 Core experience principles

- **Guidance over configuration:** sensible defaults and a useful first session without setup.
- **Routine over countdown:** a timer is a component of a step, not the whole feature.
- **One clear next action:** avoid overwhelming users with multiple competing exercises.
- **Context over rigid intervals:** use actual signals when available; degrade honestly when unavailable.
- **Support, not enforcement:** no forced focus, blocking, shame, streak loss pressure, or punitive language.
- **Transparent adaptation:** explain why a suggestion appears and allow the user to adjust it.
- **Progress over surveillance:** show completed routines and consistency, not fabricated biological measurements.

### 2.3 Core user journeys

1. First launch: understand the purpose, choose a lightweight preference profile, and start a guided routine without a lengthy setup flow.
2. Daily use: receive a timely suggestion, accept or defer it, and complete a guided routine.
3. In-session: follow clear step instructions, progress cues, and transitions; pause, skip, or stop freely.
4. After a session: receive a short recap and an appropriate next step.
5. Habit review: understand completed routines and patterns without being told that the app measured eye health.
6. Settings: adjust prompt behavior, accessibility, quiet hours, and privacy without having to manage the guidance engine manually.

## 3. Product information architecture

| Priority | Surface | Role |
|---|---|---|
| Primary | Guided Journey | Current recommendation, explanation, start/continue action, and active guided routine. |
| Secondary | Routine Library | Browse available guided routines and understand their purpose and steps. |
| Secondary | Progress | Review completed routines and habit consistency. |
| Secondary | Settings | Preferences, schedule, quiet hours, notification behavior, accessibility, and privacy. |
| System | Tray and notifications | Deliver low-disruption prompts and allow the user to return to the current journey. |

A traditional Dashboard may exist as a compact overview, but it must not dominate the navigation or be the primary product value proposition.

## 4. Guided routine model

A routine is a structured sequence, not a single timer.

Each routine definition must include:

- Stable identifier, title, short purpose, and user-facing description.
- Eligibility conditions and contexts where it should not be suggested.
- Ordered steps, each with an instruction, optional visual cue, optional duration, and completion condition.
- Safe pause, skip, cancel, and resume behavior.
- A completion message and optional follow-up.
- Content provenance and review status for any health-related claim.
- Accessibility text and reduced-motion alternatives.

A step may be timed, untimed, or user-confirmed. Do not add a countdown when it does not improve the instruction.

### 4.1 Initial routine content direction

The initial content catalog should focus on low-risk, general screen-use habits, for example:

- Look away from the display and focus comfortably on a distant object.
- Take a comfortable pause from near-screen work.
- Blink naturally; do not force repeated or rapid blinking.
- Relax shoulders and adjust a comfortable sitting posture.
- Check display brightness, glare, and viewing comfort.

These are habit prompts, not individualized medical prescriptions. Do not prescribe a fixed blink rate or imply that a specific short exercise treats an eye condition. Any stronger health claim or exercise protocol requires evidence review and appropriate professional review before release.

### 4.2 Routine execution states

The routine engine must model at least:

- idle
- recommended
- offered
- accepted
- in_progress
- paused
- step_skipped
- deferred
- completed
- cancelled
- interrupted

Transitions must be explicit and testable. Repeated events must not create duplicate completion records. Sleep, app restart, notification dismissal, or display changes must not silently mark a routine complete.

## 5. Functional requirements

### FR-01 Guided Journey home

- Make the current recommended action the most prominent content.
- Explain why it is being suggested in plain language, including when the reason is only schedule-based.
- Provide one clear primary action to begin or resume the guided routine.
- Show a calm alternative when no action is currently recommended; do not invent an urgent need.
- Show active routine progress when a session is underway.
- Keep statistics, settings, and routine catalog access secondary.

**Acceptance:** A first-time user can start a meaningful guided routine without navigating a timer page or configuring intervals. The home surface answers what to do next and why. Widget tests cover recommendation, no-recommendation, active, paused, and interrupted states.

### FR-02 Guidance orchestration engine

- Evaluate user preferences, quiet hours, recent prompts, completed/deferred routines, schedule, and available platform context.
- Select one suitable recommendation or explicitly select no recommendation.
- Prevent duplicate, overly frequent, or contextually inappropriate prompts.
- Support configurable quiet hours, cooldowns, deferral, and interruption handling.
- Separate policy decisions from UI and OS notification delivery.
- Expose the decision reason for explanation and deterministic testing.
- Never infer eye fatigue, gaze, or physiological state from generic activity signals.

**Acceptance:** Unit tests cover eligibility, prioritization, cooldown, quiet hours, repeated events, missing signals, and deterministic decision reasons.

### FR-03 Step-by-step guided routine player

- Present one step at a time with concise instructions and optional visual guidance.
- Transition automatically when a timed step completes; user-confirmed steps must provide a clear continue action.
- Show overall routine progress without making the user manage a stopwatch.
- Support pause, resume, skip, defer, and stop.
- Provide reduced-motion and accessible alternatives.
- Persist enough state to recover safely after app restart; do not resume an intrusive overlay without user confirmation.

**Acceptance:** State-machine tests cover every transition, interruption, repeated action, app lifecycle change, and exactly-once completion recording. Widget tests verify the user can understand and control the routine without interacting with a timer control.

### FR-04 Recommendation and notification delivery

- Use OS notifications as an entry point back into a guided journey, not as the entire feature.
- Support permission denial, unavailable services, disabled reminders, quiet hours, and deferral.
- Do not steal focus or automatically start an intrusive routine.
- Avoid duplicate prompts after sleep/resume, restart, or schedule recalculation.
- Explain the suggested action in the notification using concise, non-alarmist language.

**Acceptance:** Verify notification granted/denied, disabled reminders, schedule changes, sleep/resume, duplicate prevention, deferral, and return-to-routine behavior on Windows and macOS.

### FR-05 Routine catalog and content governance

- Provide a small, curated set of useful routines rather than an unstructured collection of timers.
- Each routine must have a clear purpose, step sequence, duration policy, contraindication/skip guidance where relevant, and source/review metadata.
- Separate content from execution logic so routines can be revised without changing the state machine.
- Do not publish unsupported clinical claims or fixed exercise prescriptions.
- Make content versioning and review status visible to maintainers.

**Acceptance:** Every shipped routine passes content review, accessibility review, and automated schema validation. No routine can be marked production-ready without provenance and review metadata.

### FR-06 Habit progress and local event history

- Record recommendation offered, accepted, deferred, skipped, interrupted, and completed events as distinct event types.
- Show completed routines and consistency patterns, not inferred eye-health scores.
- Distinguish app-generated reminders from actions the user actually completed.
- Provide local export and explicit deletion where supported.
- Apply the documented retention policy and explain what is stored.

**Acceptance:** Aggregates reconcile with source events; deferred or dismissed reminders never count as completed routines; deletion and retention tests cover boundary conditions.

### FR-07 Context awareness and OS state

- Use only the minimum OS signals needed to decide whether to offer or defer a prompt.
- Distinguish OS idle/activity signals from ClearView's internal timer state.
- Detect fullscreen or presentation contexts only where a reliable platform capability exists.
- When detection is unavailable or permission is denied, use an explicit conservative fallback and explain limitations.
- Do not collect screenshots, window titles, keyboard content, or application content.

**Acceptance:** Tests cover active/idle transitions, fullscreen transitions, API failure, permission denial, sleep/resume, and fallback behavior on both platforms. UI must not claim to measure total screen time.

### FR-08 Settings and personalization

- Provide sensible defaults so users can benefit before configuring settings.
- Allow adjustment of prompt frequency, quiet hours, preferred routine types, accessibility, and notification behavior.
- Personalization must be based on explicit preferences and observed interaction events only.
- Provide reset-to-default and clear explanation of the effect of each preference.
- Do not expose internal scheduling knobs as the main product workflow.

**Acceptance:** Defaults, validation, persistence, reset, and preference effects are covered by tests.

### FR-09 System tray and application lifecycle

- Support tray integration and close/reopen/quit behavior on supported platforms.
- Keep current guidance state consistent across window hide/show and app lifecycle transitions.
- Avoid orphaned processes, duplicate tray instances, and leaked native resources.

**Acceptance:** Verify tray actions, close/reopen/quit lifecycle, and safe recovery of an in-progress routine independently on Windows and macOS.

### FR-10 Multi-display and immersive guidance

- Support optional visual guidance on connected displays where appropriate.
- Avoid blocking the user's work or unexpectedly stealing focus.
- Track display topology changes, docking/undocking, resolution changes, and display removal during a routine.
- Provide a reliable skip/exit path and clean up overlays on completion, cancellation, app shutdown, or display disconnect.
- Ensure visual environments reinforce the real-world instruction rather than substitute for it.

**Acceptance:** Test one display, multiple displays, topology changes, cancellation, app shutdown, and overlay cleanup on Windows and macOS.

### FR-11 Packaging, signing, and upgrades

- Produce reproducible Windows and macOS release artifacts.
- Define signing/notarization requirements and secret handling before release signing.
- Preserve user preferences and local routine history during upgrades.
- Define uninstall, data retention, and recovery behavior.

**Acceptance:** Clean-machine installation, launch, upgrade, data preservation, uninstall, and signature verification are documented and tested on both platforms.

## 6. Privacy, safety, and trust

1. Local-first: preferences, routine definitions, and interaction history remain local in the current scope.
2. Data minimization: store only what is needed to operate guidance and show transparent habit progress.
3. No screen-content collection: screenshots, recordings, window titles, keyboard input, and application content are out of scope.
4. No biometric inference: no camera-based blink, gaze, or fatigue detection in the current product scope.
5. Transparent signals: distinguish user preferences, app events, OS signals, and estimates.
6. User control: every prompt can be deferred or dismissed; every routine can be paused or stopped.
7. No shame mechanics: no punitive streak loss, guilt messages, or escalating nagging.
8. Health boundaries: no diagnosis, treatment, or unsupported efficacy claims. Concerning symptoms should be directed to an appropriate qualified professional, not assessed by the app.
9. No telemetry or remote sync without a separate approved requirement, privacy review, and user-facing disclosure.

## 7. Architecture direction

The implementation should separate:

- **Guidance domain:** routine definitions, step model, execution state machine, recommendation model, and completion events.
- **Guidance orchestration:** policy evaluation, eligibility, prioritization, cooldowns, quiet hours, and decision explanations.
- **Content catalog:** versioned, reviewed routine content independent of widgets and platform code.
- **Application experience:** Guided Journey home, routine player, routine library, and progress.
- **Platform capabilities:** notifications, OS state signals, tray/window lifecycle, and display topology behind `DesktopPlatform` or narrow platform services.
- **Persistence:** preferences, routine execution state, and local interaction history behind repositories.

Flutter owns presentation and shared domain behavior. Platform-specific APIs must not leak into routine policy or widgets. A timer is a reusable step capability; it is not the architecture's central domain object.

## 8. Delivery roadmap and release gates

Each phase is independently planned, implemented, tested, and reviewed in its own pull request. Each user story must be no more than three working days.

| Priority | Scope | Exit criteria | Status |
|---|---|---|---|
| P0 | Restore Windows/macOS CI baseline | Both matrix jobs pass dependency resolution, analysis, tests, native release builds, and artifact uploads. | **Blocked / not accepted** |
| P1 | Guided Journey and routine player | First-launch-to-completion journey works; curated routines, explicit state machine, user controls, and deterministic tests exist. | Not accepted; existing timer/notification primitives are not equivalent to this experience. |
| P2 | Guidance orchestration and context | Recommendations use preferences and available OS context with explainable decisions, cooldowns, quiet hours, and safe fallbacks. | Partial platform state monitor exists; reliable OS idle/fullscreen signals remain unavailable. |
| P3 | Habit progress and personalization | Event taxonomy, local progress, preference-driven adaptation, and transparent history. | Existing local usage-event storage is a foundation; event semantics need extension for recommendations and routine outcomes. |
| P4 | Multi-display guided environments | Optional display-aware visual guidance, topology handling, and cleanup verified on both platforms. | Display topology and overlay implementation exists in the repository; product-level integration and cross-platform acceptance remain to be verified. |
| P5 | Packaging, signing, and upgrades | Reproducible signed artifacts, clean install/upgrade, data preservation, and uninstall behavior. | Not started. |

### P0 current blocker

The CI workflow is configured for `macos-latest` and `windows-latest`, using Flutter 3.50.3. PR #8 updated the Windows unzip setup and Flutter test view API usage, and was merged into main.

The main push run `49065551947` (run number 103, head `dea9df28b997c66fdbe0c13a486f40ff9831c12a`) failed on both jobs before any steps ran. The recorded jobs had `runner_id=0`, empty runner names, and empty step arrays; downloadable job logs were unavailable.

Run `49069096210` established the concrete cause: both jobs were never started, with the annotation "The job was not started because recent account payments have failed or your spending limit needs to be increased." The blocker is GitHub Actions billing/spending-limit configuration in the repository owner's account, not the workflow, runner image, or application code. Resolve the billing issue, then rerun CI.

A later local pinned-SDK validation fixed the reported analyzer and widget-test issues; the requirements status records local analyze/test success, but cross-platform CI and native release verification remain required before P0 can be accepted.

Do not change application code to address the billing failure. P0 is complete only when both Windows and macOS jobs pass all configured steps, including native release builds and artifact uploads.

## 9. User-story sizing and delivery rules

- Split work into user stories of no more than **three working days**.
- Each story must state user value, scope, platform impact, acceptance criteria, test plan, and dependencies.
- Prefer vertical slices that deliver a usable part of the guided journey.
- Each phase gets its own pull request; avoid bundling unrelated phases.
- Update this document's status only after acceptance evidence exists.
- A CI infrastructure failure is neither a code pass nor a code failure; record it as a blocker and preserve the distinction.

## 10. Definition of Done

- The user can understand what ClearView recommends and why.
- The main journey guides the user through a complete routine; it is not merely a timer or settings page.
- Users can pause, skip, defer, and stop without penalty.
- Routine content has provenance and required review.
- Tests cover recommendation decisions, state transitions, interruption, and event accuracy.
- `flutter analyze` and `flutter test` pass on the pinned SDK.
- Windows and macOS native builds pass for desktop-impacting work.
- Manual platform checks are recorded for OS integration that cannot be fully automated.
- Privacy, safety, and accessibility implications have been reviewed.
- README and this requirements document reflect shipped behavior.
