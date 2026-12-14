# ClearView Product Requirements

- **Document status:** Product direction approved; visual-training scope baseline
- **Product:** ClearView
- **Positioning:** Screen-guided visual training and eye-care platform with audience-specific training tiers
- **Platforms:** Windows and macOS desktop
- **Client framework:** Flutter
- **Pinned SDK:** Flutter 3.50.3 (`.fvmrc`)
- **Last reviewed:** 2026-12-13

## 1. Product vision

ClearView is a visual-training platform in which users **follow visual scenes, targets, animations, and step-by-step on-screen instructions to complete structured training sessions**. The software is the training guide and presentation environment; the core value is the guided activity, not a timer, notification, or dashboard.

The product serves general users and people with specific visual-training needs through clearly separated tiers. It may host professionally governed rehabilitation protocols in a future tier, but must not imply that general screen exercises diagnose, treat, or restore vision.

### 1.1 Product promise

ClearView should answer five questions:

1. **What am I training?** State the session objective in plain language.
2. **What should I look at or do?** Present a clear visual stimulus and concise instruction.
3. **How do I follow it?** Guide progression through a structured, responsive sequence.
4. **Can I control it?** Allow pause, skip where safe, stop, and exit at any time.
5. **What did I complete?** Report session participation and protocol progress without inventing clinical outcomes.

### 1.2 Product goals

- Make the visual training canvas and guided session player the primary experience.
- Provide a protocol catalog organized by training objective and audience tier.
- Support reusable visual stimuli and interaction patterns instead of one-off exercise pages.
- Provide age- and capability-appropriate defaults, accessibility, and safety gates.
- Support both proactive recommendations and user-initiated training.
- Keep session records transparent and local-first.
- Create an extensible foundation for professionally governed protocols without prematurely claiming clinical efficacy.

### 1.3 Non-goals and prohibited claims

- Diagnosing eye conditions or measuring visual acuity, refraction, gaze, eye movement, or physiological function.
- Claiming to cure, reverse, prevent, or restore myopia, hyperopia, astigmatism, presbyopia, amblyopia, or other conditions.
- Claiming that a general-purpose on-screen animation is a clinically effective treatment.
- Replacing an optometrist, ophthalmologist, orthoptist, or other qualified professional.
- Collecting camera data, screenshots, recordings, window titles, keyboard input, or application contents in the current scope.
- Treating session duration, adherence, scores in a game, or user-reported comfort as a clinical outcome.

## 2. Audience and training tiers

ClearView supports all audiences through **separate eligibility and content tiers**, not one universal exercise plan.

| Tier | Audience | Product role | Release boundary |
|---|---|---|---|
| T1 — Visual comfort and healthy-use habits | General computer users, students, office workers | Screen breaks, real-world distance viewing prompts, natural blinking reminders, display comfort and posture habits | General wellness content review; no treatment claims |
| T2 — General visual-skill practice | Users interested in non-clinical visual attention, tracking, and visual search activities | Structured, screen-led activities with adjustable stimuli and transparent descriptions | Evidence-informed content review; no claims of improved eyesight or treatment |
| T3 — Professionally governed rehabilitation | Users with a specific visual-function need and a qualified professional's plan | Execute an individualized, reviewed protocol as an adherence and presentation tool | Disabled by default until clinical ownership, protocol validation, eligibility, contraindication, and governance gates are satisfied |

### 2.1 Audience profiles

- **General users:** minimal setup, simple explanations, safe defaults, and no clinical language.
- **Students and younger users:** age-appropriate instructions, conservative session defaults, accessible presentation, and guardian/supervisor controls where required by applicable policy or deployment context.
- **Users with a defined visual-training goal:** clear separation between general practice and professionally prescribed programs.
- **Professionals (future T3):** protocol authoring/review and assignment workflows are future scope; do not imply that a clinician portal or remote supervision already exists.

A profile is for choosing content eligibility and preferences. It is not a diagnosis and must not be used to infer a condition.

## 3. Core product experience

### 3.1 Primary surfaces

| Priority | Surface | Responsibility |
|---|---|---|
| Primary | Training Journey | Recommend or resume one suitable session; explain its objective and why it is offered |
| Primary | Visual Training Player | Render stimuli and guide the user through the active protocol |
| Secondary | Training Library | Browse by objective, tier, duration, equipment/target requirements, and eligibility |
| Secondary | Progress | Show sessions, adherence, protocol versions, and user feedback without clinical scores |
| Secondary | Profile and Settings | Audience tier, accessibility, preferences, reminders, privacy, and optional professional assignment metadata |
| System | Notifications and tray | Invite the user back; never auto-start or force a training session |

The Training Player is the defining product surface. A dashboard may summarize activity but must not replace the player.

### 3.2 Core journey

1. User chooses a basic audience profile and accessibility preferences, or accepts safe defaults.
2. ClearView filters the catalog to protocols eligible for that profile.
3. User sees a recommendation or browses the library.
4. The protocol detail explains objective, intended audience, required real-world targets (if any), duration range, safety notes, and content review status.
5. User explicitly starts the session.
6. The player renders the visual stimulus and step instruction; user follows the prompt.
7. The runtime advances by time, user confirmation, or protocol-defined interaction. It does not assume gaze tracking.
8. User can pause, skip only when allowed, or stop.
9. Completion shows what was completed, skipped, or interrupted and collects optional subjective feedback.
10. Local history informs future recommendations, not clinical assessment.

### 3.3 Visual guidance principles

- Every step must specify what is rendered, what the user should observe/do, and how progression occurs.
- Distinguish on-screen targets from real-world targets. If the instruction is to look at a distant object, the app must explicitly tell the user to look away from the display; an animation cannot substitute.
- Visual movement must be adjustable and conservative. Reduced-motion mode must provide a static or low-motion alternative.
- Avoid rapid flashes, strobing, high-frequency flicker, abrupt contrast changes, or visually aggressive effects.
- Do not require users to stare continuously or follow uncomfortable movements.
- Do not claim the app knows whether the user actually followed a target unless a separately approved sensing capability exists.
- A timer may support a step but must not be the visual focus or the sole training interaction.

## 4. Training protocol and content model

A training protocol is a versioned, validated definition interpreted by the Visual Training Runtime.

Every protocol must define:

- Stable ID, version, title, description, objective, tier, and intended audience.
- Content classification: comfort habit, general visual-skill practice, or professional rehabilitation.
- Eligibility rules, exclusions, contraindications, and required supervision.
- Required environment and targets: on-screen, real-world near/far, optional external materials, or none.
- Ordered steps and transition conditions.
- Visual stimulus type and parameters, including safe bounds and reduced-motion alternative.
- User instruction, purpose, and accessibility description for every step.
- Duration policy: timed, user-confirmed, or condition-based; no arbitrary timer requirement.
- Allowed controls: pause, skip, stop, resume, and whether a step is skippable.
- Completion semantics and events.
- Provenance, evidence references, content reviewer, accessibility reviewer, clinical reviewer where applicable, review date, and approval status.
- Protocol migration/compatibility policy for in-progress sessions.

### 4.1 Initial content direction

Initial T1 content should focus on low-risk comfort habits:
- Look away from the display and comfortably observe a real distant object.
- Take a comfortable pause from near-screen work.
- Blink naturally without forcing speed or repetition.
- Relax posture and adjust display brightness/glare for comfort.

Candidate T2 activities, subject to evidence and safety review:
- Smooth visual target-following demonstrations.
- Visual search and target identification.
- Spatial attention and visual discrimination activities.
- User-paced focus-shift prompts that use real-world targets rather than pretending that two screen objects reproduce near/far accommodation.

These are practice activities, not prescriptions or promises of improved visual acuity. Do not publish protocols with unsupported benefit claims.

### 4.2 T3 rehabilitation governance

T3 is a platform capability target, not an immediately enabled content pack. Before any T3 protocol can ship:
- A qualified clinical owner must be identified.
- Intended condition/population and inclusion/exclusion criteria must be documented by that owner.
- The exact protocol, parameters, progression, stopping criteria, and monitoring requirements must be reviewed and approved.
- The app must support an explicit assigned prescription/version and prevent casual edits to clinically meaningful parameters.
- The UI must clearly state that ClearView executes the supplied plan and does not diagnose or independently prescribe.
- Clinical outcome measurement must not be claimed unless the measurement method is validated and separately approved.
- Privacy, consent, retention, and professional oversight requirements must be reviewed.
- T3 must remain unavailable if any required governance metadata is missing or expired.

## 5. Functional requirements

### FR-01 Audience profile and eligibility

- Offer a short, optional profile setup with safe defaults.
- Separate age/accessibility preferences from clinical diagnoses.
- Filter protocols by tier, age suitability, supervision, and explicit eligibility metadata.
- Never infer a diagnosis from profile answers or session behavior.
- Allow profile changes and explain how they affect available content.

**Acceptance:** Tests cover defaults, eligibility boundaries, unsupported profile values, and the fact that T3 content is unavailable without valid assignment/governance metadata.

### FR-02 Training library and protocol detail

- Browse protocols by objective and tier.
- Show objective, instructions summary, intended audience, estimated duration range, required targets/environment, safety notes, review status, and version.
- Clearly distinguish general practice from professional rehabilitation.
- Hide protocols that are in draft/review or not eligible for the current profile.

**Acceptance:** Catalog schema tests reject missing safety/provenance metadata; UI tests verify tier labels and eligibility explanations.

### FR-03 Visual Training Player

- Render a step-specific visual stimulus and instruction in the primary training area.
- Support stimulus types through a reusable renderer contract, not page-per-exercise implementations.
- Support timed, user-confirmed, and protocol-condition transitions.
- Show current step, total progress, and what comes next without making countdown the hero.
- Provide pause, resume, stop, and protocol-authorized skip controls.
- Support reduced motion, keyboard access, semantic descriptions, scalable text, and high-contrast presentation.
- Do not represent user confirmation as proof of gaze or visual performance.

**Acceptance:** Widget and runtime tests cover each stimulus family, transitions, reduced motion, accessibility labels, interruption, and exit behavior.

### FR-04 Visual stimulus renderer

- Provide a bounded set of composable stimulus primitives (for example: static target, moving target, path/trajectory, contrast/shape set, search field, instruction-only/off-screen target).
- Keep stimulus configuration separate from rendering code.
- Validate parameter bounds before rendering.
- Provide deterministic playback under an injected clock/frame scheduler.
- Avoid flashing/strobing and enforce motion/contrast limits from the approved content policy.
- Support display scale, DPI, window resize, and multi-display changes.

**Acceptance:** Golden/widget tests verify representative stimuli and parameter boundaries; performance tests verify stable frame delivery on supported hardware classes.

### FR-05 Training runtime and session state

- Model protocol execution independently of Flutter widgets.
- Support ready, running, paused, step_transition, completed, stopped, and interrupted states.
- Persist protocol ID/version, step index, state, and event history sufficient for safe recovery.
- Never auto-resume an immersive session without user confirmation.
- Apply protocol migration rules when content changes between sessions.
- Record completion only when protocol completion conditions are satisfied.

**Acceptance:** Deterministic state-machine tests cover all transitions, duplicate actions, app lifecycle interruption, stale protocol versions, and exactly-once completion.

### FR-06 Recommendations and proactive guidance

- Recommend eligible sessions based on explicit profile preferences, schedule, recent ClearView sessions, and permitted OS context.
- Explain the recommendation reason and select no recommendation when appropriate.
- Respect quiet hours, cooldowns, deferral, and user opt-out.
- Never automatically start a training session.
- Do not infer fatigue, gaze, visual acuity, or clinical need from generic computer activity.

**Acceptance:** Unit tests cover eligibility, prioritization, cooldown, quiet hours, unavailable signals, and deterministic reasons.

### FR-07 Progress and feedback

- Record started, paused, resumed, step-completed, skipped, stopped, interrupted, and completed events separately.
- Record protocol ID and version so historical sessions remain interpretable.
- Offer optional subjective comfort feedback, clearly labeled as self-report.
- Show participation and adherence only; no fabricated eye-health score or clinical outcome.
- Allow local export and deletion under a documented retention policy.

**Acceptance:** Aggregates reconcile with source events; skipped/interrupted sessions never count as completed; no clinical metric is generated from adherence.

### FR-08 Accessibility and safety controls

- Support reduced motion, keyboard navigation, screen-reader labels, scalable text, and contrast options.
- Provide always-visible stop/pause controls during active sessions.
- Allow users to stop immediately when uncomfortable.
- Ensure protocols declare age suitability, supervision, contraindications, and stop conditions.
- Provide a plain-language safety note before first use and for relevant protocols.

**Acceptance:** Accessibility checks and tests cover control reachability, reduced-motion behavior, text scaling, safety-note visibility, and stop handling.

### FR-09 Platform, display, and lifecycle

- Support Windows and macOS as first-class targets.
- Keep OS notifications, tray, window lifecycle, display topology, and optional immersive overlays behind platform interfaces.
- Fullscreen and secondary-display rendering require explicit opt-in.
- Handle monitor disconnect, DPI/resolution changes, sleep/resume, app restart, and shutdown safely.
- Never steal focus unexpectedly.

**Acceptance:** Platform tests cover one/multiple displays, topology changes, cancellation, shutdown, and cleanup on both OSes.

### FR-10 Content governance and professional protocol management

- Validate protocol schema and governance metadata at load/build boundaries.
- Version content independently from runtime code.
- Separate draft, in-review, approved, retired, and blocked statuses.
- Require qualified clinical approval for T3.
- Retire or block unsafe/outdated protocols without deleting historical session records.

**Acceptance:** Build/catalog validation prevents unapproved T3 protocols from becoming available; audit tests verify protocol version and review metadata.

### FR-11 Privacy and local data

- Store only profile preferences, protocol definitions/assignments, session events, and user feedback required by approved scope.
- No camera sensing, screenshots, recordings, window titles, keyboard content, or application content in current scope.
- Keep data local by default.
- Any cloud sync, clinician portal, analytics, or account system requires separate requirements, threat model, consent, and privacy review.

**Acceptance:** Data inventory and tests demonstrate no collection beyond declared fields; deletion and migration behavior are verified.

### FR-12 Packaging, signing, and upgrades

- Produce reproducible Windows and macOS release artifacts.
- Define signing/notarization and secret handling before production release.
- Preserve profiles, protocol assignments, and session history during upgrades.
- Define uninstall, retention, and recovery behavior.

**Acceptance:** Clean-machine installation, launch, upgrade, data preservation, uninstall, and signature verification are documented and tested on both platforms.

## 6. Privacy, safety, and trust

1. Local-first and data-minimizing by default.
2. No biometric sensing or screen-content capture in current scope.
3. User consent is required before every active session and immersive presentation.
4. No diagnosis, treatment, vision-restoration, or unsupported efficacy claims.
5. T1/T2/T3 remain visibly distinct in content, eligibility, and governance.
6. Protocols must be safe, age-appropriate, accessible, and reviewable.
7. Stop immediately when discomfort occurs; do not encourage continuing through symptoms.
8. Concerning symptoms are referred to a qualified professional; the app does not triage or diagnose.
9. No punitive streaks, shame, or coercive notifications.
10. All displayed progress is traceable to recorded events or explicitly labeled self-report.

## 7. Architecture direction

See `docs/visual-training-platform.md` for the detailed technical plan. At minimum, separate:
- Training domain and protocol model.
- Protocol catalog, eligibility, and governance.
- Visual Training Runtime and deterministic session state machine.
- Visual Stimulus Renderer and stimulus primitives.
- Training Player presentation.
- Recommendation/orchestration engine.
- Persistence and event history.
- Platform capabilities behind `DesktopPlatform`.

## 8. Delivery roadmap and release gates

Each phase is independently planned, implemented, tested, and reviewed in its own PR. Each user story must be no more than three working days.

| Priority | Scope | Exit criteria | Status |
|---|---|---|---|
| P0 | Restore Windows/macOS CI baseline | Both matrix jobs pass dependency resolution, analysis, tests, native release builds, and artifact uploads. | **Blocked / not accepted** |
| P1 | Existing guided-habit baseline | Journey, routine player, catalog, and guidance engine are verified against existing requirements. | Implemented in main in part; not equivalent to visual-training platform acceptance. |
| P2 | Visual Training domain and protocol schema | Versioned protocol model, tier/eligibility metadata, governance validation, and deterministic runtime contracts. | Not started / needs gap analysis |
| P3 | Visual stimulus renderer and first T1/T2 vertical slices | At least one safe, end-to-end screen-guided visual activity per approved content class; accessible and tested. | Not started |
| P4 | Training library, player integration, and progress | User can discover, start, complete, pause, stop, and review visual training sessions with accurate event records. | Not started |
| P5 | Personalization, proactive scheduling, and multi-display | Explainable recommendations and opt-in multi-display experience integrated with training eligibility. | Partial existing foundations; not accepted for new scope |
| P6 | T3 professional rehabilitation governance | Clinical owner, approved protocol lifecycle, assignment/eligibility, safety controls, privacy review, and validation evidence. | Blocked pending clinical governance; do not implement clinical content yet |
| P7 | Packaging, signing, and upgrades | Reproducible signed artifacts, clean install/upgrade, data preservation, and uninstall behavior. | Not started |

### P0 current blocker

The CI workflow uses Windows and macOS runners with Flutter 3.50.3. A prior Actions run reported that jobs were not started because recent account payments had failed or the spending limit needed to be increased. This is a GitHub Actions billing/spending-limit blocker, not evidence of an application-code failure.

Resolve the repository owner's GitHub Actions billing/spending-limit issue, then rerun CI. Do not change application code to address a billing failure. P0 is complete only when both Windows and macOS jobs pass all configured steps, including native release builds and artifact uploads.

## 9. User-story sizing and delivery rules

- Each user story is no more than **three working days**.
- Every story states user value, scope, Windows/macOS impact, acceptance criteria, test plan, and dependencies.
- Prefer vertical slices that produce a usable training capability.
- Keep clinical governance work separate from general wellness/visual-skill work.
- Every phase gets its own PR; avoid bundling unrelated phases.
- Update status only after acceptance evidence exists.

## 10. Definition of Done

- The user can identify the training objective and follow the visual guidance.
- The visual stimulus and protocol are separate, reusable, validated components.
- Users can pause, stop, and exit safely; skip is available only where the protocol allows it.
- Accessibility and safety constraints are verified.
- Protocol provenance and review metadata are present.
- T3 content cannot be exposed without required clinical governance.
- Session records accurately distinguish completion, skip, stop, and interruption.
- `flutter analyze` and `flutter test` pass on the pinned SDK.
- Windows and macOS native builds pass for desktop-impacting work.
- Privacy, safety, and accessibility reviews are complete.
- README, UX guide, and requirements reflect shipped behavior.


## 11. Visual product design baseline

The detailed six-surface visual and interaction specification is maintained in `docs/visual-design-spec.md`. It decomposes the ClearView concept composition into:
1. Brand/capability header.
2. Main Visual Training Player.
3. Training Library.
4. Training Records and Progress.
5. Settings Center.
6. Session Completion.

The Training Player and stimulus canvas have priority over secondary surfaces. The reference image is an art-direction concept, not proof of implementation. The everyday application shell follows the accessible neutral design system in `docs/ux-guide.md`; cinematic dark/blue-violet effects are reserved for brand material and the training canvas. UX stories UX-01–UX-08 are each capped at three working days and must be accepted with visual, interaction, accessibility, and Windows/macOS evidence.
