# ClearView Visual Training Platform — Technical Plan

- **Status:** Proposed architecture baseline; implementation not yet accepted
- **Parent requirements:** `docs/requirements.md`
- **Platforms:** Windows and macOS
- **Framework:** Flutter 3.50.3
- **Principle:** Protocol-driven visual training, not page-per-exercise implementation

## 1. Technical objectives

Build a reusable engine that can interpret a reviewed training protocol, render its visual stimuli, guide a user through the steps, and record what actually happened.

The architecture must support three content tiers without allowing general-purpose routines to masquerade as clinical rehabilitation:

- T1: visual comfort and healthy-use habits.
- T2: general, non-clinical visual-skill practice.
- T3: professionally governed rehabilitation protocols, disabled until governance prerequisites are met.

The first release should deliver T1/T2 vertical slices. Do not build a speculative clinician portal, cloud backend, camera pipeline, or clinical measurement system as a prerequisite.

## 2. High-level architecture

```text
Flutter Application
├── Training Journey
├── Training Library
├── Training Player
└── Progress & Profile
     |
Application Services
├── Training Coordinator
├── Recommendation Coordinator
└── Profile / Eligibility Service
     |
Training Domain
├── Protocol Model & Validator
├── Protocol Eligibility
├── Session Aggregate / State Machine
├── Step Transition Policy
└── Session Event Model
     |
Visual Training Runtime
├── Runtime Scheduler / Clock
├── Stimulus Resolver
├── Interaction Resolver
└── Session Recovery
     |
Visual Presentation
├── Static Target
├── Moving Target / Trajectory
├── Shape & Contrast Set
├── Search Field
├── Instruction / Off-screen Target
└── Accessible Fallback Renderer
     |
Infrastructure
├── Protocol Repository
├── Session Repository
├── Profile Repository
└── DesktopPlatform
    ├── Notifications
    ├── Window / Tray Lifecycle
    ├── Display Topology
    └── Optional Immersive Surface
```

Domain, runtime, and protocol validation must not depend on Flutter widgets or native OS APIs. Widgets render snapshots and dispatch user actions; they do not own protocol policy.

## 3. Core domain contracts

### 3.1 TrainingProtocol

Suggested conceptual fields:

- `id`, `version`, `title`, `description`, `objective`.
- `tier`: `comfort`, `visual_skill`, `professional_rehab`.
- `audience`: age band, supervision requirement, and accessibility notes.
- `eligibility`: profile predicates and explicit exclusions.
- `environment`: display requirements, real-world targets, lighting/context notes.
- `steps[]`: ordered protocol steps.
- `safety`: contraindications, stop conditions, user-facing caution text.
- `governance`: provenance, review status, reviewers, dates, evidence references, clinical owner for T3.
- `completionPolicy`: what qualifies as complete, partial, or interrupted.

The protocol is immutable during a running session. A session pins the exact protocol version it started with.

### 3.2 TrainingStep

Each step should contain:

- Stable step ID and order.
- Purpose and instruction.
- Stimulus specification (optional).
- User action/interaction specification.
- Transition condition: elapsed duration, explicit confirmation, or supported interaction event.
- Allowed actions: pause, skip, stop.
- Accessibility description and reduced-motion alternative.
- Safety note and optional real-world target instruction.

Avoid a single `duration` field as the universal progression mechanism. Use a typed transition policy.

### 3.3 StimulusSpec

Use a tagged union / sealed hierarchy rather than a bag of loosely typed optional fields:

- `static_target`: position, size, shape, contrast range.
- `moving_target`: path, speed bounds, easing, target size.
- `trajectory`: bounded path with deterministic playback.
- `shape_set`: predefined shapes and visual properties.
- `search_field`: static target collection and task prompt.
- `instruction_only`: no rendered stimulus; for real-world/off-screen activity.

All parameters must be validated against conservative bounds before a stimulus can be constructed. The protocol content controls intent; the renderer controls safe presentation constraints.

### 3.4 Session aggregate

The session aggregate owns:
- Session ID.
- Protocol ID and pinned version.
- Current phase and step index.
- Started/paused/resumed timestamps.
- Step outcomes and event sequence.
- User-selected stop/skip actions.
- Recovery metadata.

Suggested phases:

`ready → running ↔ paused → step_transition → running → completed`

Terminal alternatives: `stopped`, `interrupted`, `invalidated`.

Only the domain aggregate can declare completion. A UI route closing, timer expiring, or app shutting down must never imply success.

## 4. Runtime execution model

1. Load protocol and validate schema, provenance, review status, and tier eligibility.
2. Create a session pinned to protocol ID/version.
3. Resolve the current step into a stimulus and transition policy.
4. Render the stimulus through a renderer selected by stimulus type.
5. Advance only when the transition policy reports completion.
6. Persist each meaningful event with ordering and timestamps.
7. On pause/stop/interruption, stop animation drivers and release platform resources.
8. On restart, restore a non-running snapshot and require explicit user confirmation to continue.
9. On protocol version mismatch, retain the pinned version if available; otherwise mark the session non-resumable and explain why.

Inject clock/scheduler interfaces so runtime tests do not rely on real sleeps. Animation frame delivery should be separated from business time progression.

## 5. Renderer architecture

### 5.1 Renderer contract

A renderer should receive a validated stimulus specification and presentation constraints, then produce a Flutter presentation component plus an accessible semantic description.

Conceptually:

- `StimulusRenderer.canRender(spec)`
- `StimulusRenderer.build(spec, presentationContext)`
- `StimulusRenderer.semantics(spec)`
- `StimulusRenderer.dispose()` where resources are owned

Do not let renderer implementations decide whether a protocol is clinically appropriate or eligible.

### 5.2 Safety and presentation constraints

Centralize a `StimulusSafetyPolicy` that enforces:
- Maximum motion speed and acceleration.
- No strobe/flicker or rapid alternating frames.
- Bounded size, contrast, and visual density.
- Reduced-motion fallback.
- Minimum viable target size under DPI scaling.
- Pause/stop response and lifecycle cleanup.

Values must be selected through UX/accessibility and appropriate expert review; do not invent medical thresholds or present them as clinical limits.

### 5.3 First renderer set

Build only the primitives required by approved first protocols:
1. Static target / marker.
2. Smooth moving target with bounded path.
3. Static shape/target field for visual search.
4. Instruction-only state for real-world/off-screen targets.
5. Static fallback representation for reduced motion and accessibility.

Do not start with a general-purpose animation DSL or arbitrary user-authored scripts.

## 6. Eligibility and governance

Protocol availability is the intersection of:
- Content approval status.
- Tier enabled for the release.
- Audience and age suitability.
- Explicit profile eligibility.
- Required supervision/assignment.
- Required environment capabilities.
- Protocol not expired, retired, or blocked.

T3 requires all of:
- Qualified clinical owner.
- Reviewed intended population and exclusions.
- Approved protocol version and parameter ranges.
- Explicit assignment or prescription metadata.
- Safety and stop criteria.
- Privacy/consent review.
- Auditability of the exact protocol version executed.

If any T3 gate is missing, the protocol must not be selectable or executable. T3 must remain feature-disabled until the governance workflow is implemented and reviewed.

## 7. Persistence and event model

Persist protocol definitions/catalog metadata, profile preferences, session snapshots, and append-only session events locally.

Event types should include:
- `session_created`
- `session_started`
- `step_started`
- `step_completed`
- `step_skipped`
- `session_paused`
- `session_resumed`
- `session_stopped`
- `session_interrupted`
- `session_completed`
- `feedback_submitted`

Every event should include session ID, protocol ID/version, event ID, timestamp, and relevant step ID. Do not record gaze, inferred performance, or clinical outcome fields.

Progress UI may derive:
- Number of sessions started/completed.
- Participation by protocol and time range.
- Completed vs skipped/interrupted steps.
- Optional self-reported comfort feedback.

It must not derive an eye-health score, vision-restoration percentage, or clinical effectiveness claim.

## 8. Platform and display integration

Keep Windows/macOS-specific capabilities behind `DesktopPlatform` and narrow services.

- Primary window is the default training surface.
- Fullscreen and secondary display modes are explicit opt-in.
- Display topology changes must cause a safe layout recalculation or pause, never an invalid renderer state.
- DPI and resolution changes must preserve target geometry semantics.
- App sleep/restart must interrupt or pause according to protocol policy and require user confirmation before resume.
- All overlays and animation resources must be disposed on stop, completion, cancellation, window close, and display removal.

Do not couple the protocol engine to display IDs or platform-specific window handles.

## 9. Security, privacy, and data minimization

- No camera access in the initial platform.
- No screenshot or screen recording capture.
- No application/window title or keystroke collection.
- No network dependency for the core training loop.
- Local storage encryption requirements should be assessed before storing any sensitive clinical assignment data; do not assume current preferences storage is sufficient for T3.
- Any remote professional workflow requires a separate threat model, consent model, access control design, audit policy, retention policy, and legal/privacy review.

## 10. Test strategy

### Domain tests
- Protocol schema and governance validation.
- Eligibility matrix for T1/T2/T3.
- State-machine transitions and illegal transition rejection.
- Step skip/stop/completion semantics.
- Protocol version pinning and migration behavior.

### Runtime tests
- Deterministic time progression with fake clock.
- Pause/resume and interruption.
- Duplicate event prevention.
- Runtime recovery without auto-start.
- Renderer resolution and safety-policy rejection.

### Widget/accessibility tests
- Stimulus presentation for each renderer.
- Reduced-motion fallback.
- Keyboard and screen-reader semantics.
- Text scaling and contrast.
- Stop/pause availability in all active states.
- Resize and narrow-window behavior.

### Platform tests
- Windows/macOS native release builds.
- DPI/resolution changes.
- Multi-display attach/detach.
- Sleep/resume and app shutdown.
- Fullscreen opt-in and exit cleanup.

## 11. Delivery plan — stories capped at three working days

| Story | Estimate | Deliverable | Acceptance focus |
|---|---:|---|---|
| VT-01 Domain taxonomy and tier enums | 1–2 days | Training tier, content class, audience, eligibility primitives | Exhaustive serialization and eligibility tests |
| VT-02 Protocol schema v1 | 2–3 days | Versioned protocol/step/stimulus/transition model | Schema validation rejects malformed and incomplete metadata |
| VT-03 Protocol governance validator | 2 days | Review status, provenance, T3 fail-closed gates | Unapproved/ungoverned protocols cannot be loaded for execution |
| VT-04 Session aggregate and state machine | 2–3 days | Deterministic session lifecycle independent of widgets | Transition matrix and exactly-once event tests |
| VT-05 Renderer contract and static target | 2–3 days | Renderer interface + static target primitive | Widget, semantics, DPI, reduced-motion tests |
| VT-06 Moving target renderer | 2–3 days | Bounded path animation with injected clock | Speed bounds, pause, reduced-motion, lifecycle tests |
| VT-07 Search-field renderer | 2–3 days | Static visual search surface | Stable rendering, semantic description, protocol-driven prompt |
| VT-08 Instruction-only/off-screen step | 1–2 days | Real-world target guidance step | Explicitly distinguishes screen vs off-screen instruction |
| VT-09 First T1/T2 protocol vertical slice | 2–3 days | One end-to-end approved protocol per selected tier | User can discover, start, follow, stop, and complete |
| VT-10 Player integration | 2–3 days | Runtime + renderers + existing Guided Journey | Session state and event history reconcile |
| VT-11 Training library and detail | 2–3 days | Tier-filtered catalog and protocol detail | Eligibility and governance visible and enforced |
| VT-12 Progress event integration | 2 days | Session event history and transparent summaries | No fabricated clinical metrics |
| VT-13 Accessibility and safety audit | 2–3 days | Reduced-motion, keyboard, screen-reader, contrast pass | Documented manual and automated checks |
| VT-14 Windows/macOS display verification | 2–3 days | DPI, resize, sleep, multi-display and cleanup evidence | Both platforms pass documented matrix |
| VT-15 T3 discovery and governance RFC | 2–3 days | Clinical workflow and risk analysis only; no clinical protocol content | Clinical owner and review gates identified before implementation |

Dependencies: VT-01 → VT-02 → VT-03/04 → VT-05/06/07/08 → VT-09/10 → VT-11/12/13/14. VT-15 is a separate discovery track and does not block T1/T2 delivery.

## 12. Explicitly deferred decisions

- Camera-based gaze or eye-movement tracking.
- Clinical outcome measurement and validated visual acuity tests.
- Cloud sync, accounts, clinician portal, remote assignment, or telehealth.
- User-authored protocol scripting or arbitrary animation DSL.
- Automated diagnosis or adaptive clinical prescription.
- Any claim that completing a screen exercise restores eyesight.

These require separate product, safety, privacy, security, and evidence reviews.
