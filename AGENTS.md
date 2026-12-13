# AGENTS.md

## Product direction

ClearView is a cross-platform (Windows/macOS) visual-training and eye-care guidance platform. Its defining experience is **screen-led visual guidance**: the application renders clear visual stimuli and instructions that users follow to complete structured training sessions. It is not primarily a timer, reminder utility, or statistics dashboard.

The product serves multiple audiences through explicitly separated training tiers: general visual comfort habits, general visual-skill practice, and professionally governed rehabilitation protocols. These tiers must not be conflated. Read `docs/requirements.md` and `docs/visual-training-platform.md` before product, UX, content, or architecture work.

## use agent-desktop

Use agent-desktop, it is SKILL and mcp tool to operate UI app, when need to check and operate clearview

## Dont Add code comments

Dont allow multiple lines comments， if must add comments， only one line 

## Read before changing code

1. Read `README.md` for current implementation and development commands.
2. Read `docs/requirements.md` for product scope, release gates, and acceptance criteria.
3. Read `docs/visual-training-platform.md` for training taxonomy, runtime architecture, protocol contracts, safety gates, and roadmap.
4. Read `docs/ux-guide.md` for shared accessibility and interaction foundations.
5. Read `docs/visual-design-spec.md` for the six-surface visual design, layout, interaction, and visual QA requirements.
6. Inspect the existing implementation and tests. Treat repository code and tests as evidence; do not assume documented plans are implemented.

## Experience and interaction principles

- The training canvas and step-by-step visual guidance are the core product experience.
- A session must have a defined training objective, target/stimulus, instructions, progression, exit path, and completion feedback.
- Distinguish visual stimuli rendered by ClearView from real-world targets the user must observe away from the display.
- A timer is optional protocol metadata, not the training model or primary interaction.
- Keep the user in control: pause, skip where safe, stop, and exit must remain available. Never force focus or automatically launch an immersive session.
- Support keyboard navigation, screen readers, reduced motion, adjustable stimulus presentation, and conservative defaults.
- Adapt only from explicit preferences and observed application events. Do not infer gaze, eye movement, visual acuity, fatigue, or physiological state without a separately approved, validated, consent-based capability.
- Never fabricate a clinical score, diagnosis, treatment response, or measured visual function.
- Keep calm, plain, non-alarmist language. No shame, punitive streaks, or coercive reminders.

## Training safety and clinical boundaries

- General comfort routines, visual-skill activities, and clinical rehabilitation are separate content classes with separate eligibility and release gates.
- Do not claim that screen animations restore eyesight, reverse myopia, cure refractive error, or treat disease.
- Do not present general-purpose exercises as clinically prescribed therapy or claim efficacy without appropriate evidence and professional review.
- Rehabilitation protocols require an identified qualified clinical owner, documented intended population, contraindications, individualized prescription parameters, review/version metadata, and a safe stop/escalation policy before implementation or release.
- Stop or skip an activity when the user reports discomfort. Do not encourage painful movement, pressing/rubbing eyes, staring contests, forced rapid blinking, or continuing through symptoms.
- For persistent pain, sudden vision changes, double vision, or other concerning symptoms, do not diagnose; direct the user to an appropriate qualified health professional.
- Screen animation cannot replace real-world distance viewing or any other instruction that explicitly requires an off-screen target.
- Age, accessibility, and supervision requirements must be explicit in each protocol. Do not assume one protocol is suitable for every user.

## Privacy and platform constraints

- No camera-based gaze, blink, or fatigue inference in the current scope.
- Do not collect screenshots, screen recordings, window titles, keyboard input, or application content.
- Prefer local processing and storage. Any cloud sync, remote clinician portal, telemetry, or sensitive profile requires a separate product requirement, privacy/security review, and user-facing disclosure.
- Platform-specific APIs stay behind narrow services and `DesktopPlatform`; visual training domain logic must remain platform-independent.
- Fullscreen or multi-display presentation is opt-in, interruptible, and must provide a reliable exit path.

## Toolchain and validation

- Use the Flutter SDK pinned in `.fvmrc` (currently Flutter 3.50.3) through FVM where available.
- Resolve dependencies with `fvm flutter pub get`.
- Run `fvm flutter analyze` and `fvm flutter test` for every code change.
- For desktop-affecting changes, validate native release builds on both Windows and macOS. CI is the cross-platform verification mechanism.
- Do not report a build, test, or platform behavior as verified unless the corresponding command or CI job actually succeeded.
- Do not commit generated platform scaffolding unless explicitly required and its impact is understood.

## Engineering principles

- Prefer small, focused changes. Avoid speculative abstractions and unnecessary dependencies.
- Separate presentation, training domain, protocol/content, runtime orchestration, persistence, and OS integration.
- Model protocols as versioned data/configuration interpreted by a deterministic runtime; do not hard-code each exercise as a separate page.
- Keep rendering deterministic and testable. Inject clocks, schedulers, and stimulus drivers where needed.
- Validate protocol schema, safety metadata, and persisted data at boundaries.
- Preserve existing user data during migrations. Destructive resets require explicit user intent.

## Code and comments

- Prefer self-explanatory names and straightforward control flow.
- Do not add comments that restate the code. Comment only non-obvious rationale, invariants, platform workarounds, and external contracts.
- Do not add TODO comments as a substitute for tracking work. Record follow-up work in issues or requirements.
- Keep formatting consistent with Dart formatter and repository lint configuration.

## Workflow and scope control

- Follow the release gates in `docs/requirements.md`; do not silently mark planned capabilities complete.
- Each independently reviewable user story must be no more than three working days.
- Every story states user value, scope, Windows/macOS impact, acceptance criteria, test plan, and dependencies.
- Use vertical slices that produce a usable and safe part of the guided training experience.
- Keep PRs focused. Update requirements and UX documentation when user-visible behavior or delivery status changes.
- Keep Windows/macOS CI green before declaring the baseline restored. Billing or runner-provisioning failures are infrastructure blockers, not application-code results.
