# ClearView Visual Product Design Specification

- **Status:** Proposed visual/interaction baseline for the visual-training platform
- **Parent:** `docs/requirements.md`
- **Technical architecture:** `docs/visual-training-platform.md`
- **Platforms:** Windows and macOS desktop
- **UI framework:** Flutter 3.50.3 / Material 3
- **Reference:** ClearView promotional concept image generated on 2026-12-13
- **Scope:** Six major regions represented in the reference composition
- **Important:** The reference image is an art-direction reference, not a pixel-accurate implementation specification or evidence of implemented features.

## 1. Product experience and visual direction

ClearView is a screen-guided visual-training platform. Users follow a structured visual scene and its instructions. The training canvas is the product's primary experience; the shell, catalog, progress, and settings support discovery, control, and review.

### 1.1 Art direction

Use a two-layer visual language rather than applying the promotional image's dark glass effect to every screen:

- **Application shell:** calm, precise, readable, low-distraction. Use the existing UX guide's neutral surfaces, accessible typography, clear hierarchy, and restrained teal accent. Light theme is the default; dark theme follows the OS.
- **Training canvas:** immersive, visually rich, and purpose-built for the current stimulus. A deep navy/blue environment, subtle ambient gradients, carefully bounded glow, and scene-specific illustration are permitted here. Visual effects must never obscure the target, instruction, or stop controls.
- **Brand/marketing composition:** may use the full dark blue-violet cinematic treatment from the concept image. This is not a mandate for the everyday application shell.

Avoid pervasive glass blur, decorative neon, ornamental shadows, and gradient cards in catalog/settings/progress. Reserve glow for the actual stimulus target or a meaningful active-state cue.

### 1.2 Design principles

1. The active visual stimulus is the visual hierarchy's focal point.
2. Instructions are short, unambiguous, and visible without competing with the stimulus.
3. Every active session has persistent pause and stop/exit controls.
4. Time is supporting metadata; do not make a giant countdown the hero.
5. Never use color alone to communicate state.
6. The user can pause, stop, or leave without penalty.
7. The app never claims to detect gaze, focus, visual acuity, or exercise correctness unless a separately validated and consented capability exists.
8. T1, T2, and T3 content must be visibly differentiated; T3 is unavailable until clinical governance gates are met.
9. Motion is purposeful, bounded, and disabled or simplified under reduced-motion preferences.
10. The interface must remain understandable at common desktop scaling and narrow window sizes.

## 2. Global shell and navigation

### 2.1 Desktop frame

- Target a comfortable desktop content width of 1,120–1,440 logical pixels.
- At widths >= 1,080 px, use a left navigation rail of 224 px and a flexible content area.
- At widths 800–1,079 px, collapse the rail to a compact icon/label navigation mode.
- Below 800 px, use a compact navigation layout and stack content; do not shrink training controls below usable sizes.
- Default page padding: 24 px; card padding: 20–24 px; section gap: 24–32 px.
- Window minimum size must preserve the training canvas, primary instruction, and persistent controls. Define and test the exact minimum after inspecting current window constraints.

### 2.2 Navigation

Primary destinations:
1. **训练首页** — recommended session, continue session, browse entry.
2. **训练课程** — searchable/filterable catalog and protocol detail.
3. **训练记录** — factual session history and user feedback.
4. **设置** — presentation, accessibility, reminders, display, privacy.

The active Training Player is a mode/state of the application, not a fifth management destination. It may occupy the full content area and optionally enter fullscreen only after explicit user action.

### 2.3 Global shell elements

- Brand mark and wordmark in the sidebar header.
- Navigation items with icon + text; selected item uses a subtle accent surface.
- A compact local-data/privacy status in the sidebar footer or Settings, not a large dashboard tile.
- Window title and native controls remain platform-consistent.
- No fabricated health score, streak pressure, or whole-device screen-time claim.

## 3. Sub-image 01 — Brand and capability header

**Reference region:** top banner with ClearView eye mark, wordmark, tagline, and four capability claims.

### Purpose
Establish product identity and explain the platform's capability in seconds. In the actual desktop app this becomes a compact brand/header area, not a large hero banner consuming training space.

### Layout
- Brand symbol + wordmark on the left.
- One-line product descriptor beneath or beside the wordmark.
- Up to four compact capability descriptors on wide marketing surfaces; in-app shell shows at most one contextual status.
- No capability tile should look like an active clinical certification.

### Content direction
- Brand: ClearView.
- Product descriptor: “视觉训练与眼部健康习惯平台”.
- Capability labels: “视觉引导训练”, “分层课程”, “个性化训练计划”, “本地隐私保护”.
- Avoid “科学恢复视力”, “恢复清晰视界”, “治疗近视” or similar efficacy claims.

### Interaction
- Wordmark returns to Training Home.
- Capability descriptors on the marketing surface are informational, not fake buttons.
- In-app logo click is optional and must not disrupt an active session.

### Acceptance
- Brand and descriptor remain legible at 100%, 125%, 150%, and 200% scaling.
- No claim implies clinical validation or guaranteed visual improvement.
- The header never displaces the active training canvas below the fold.

## 4. Sub-image 02 — Main Visual Training Player

**Reference region:** large landscape scene with a central target, instruction pill, session status, and pause control. This is the highest-priority design surface.

### Purpose
Render the protocol's visual stimulus and guide the user through one step at a time. The visual should be striking but functionally clear.

### Layout zones
1. **Session header:** protocol name, tier badge, current step / total steps, and thin overall progress.
2. **Instruction bar:** one concise action sentence; optional secondary purpose line.
3. **Stimulus canvas:** largest area, with a clear target/trajectory and no competing decorative elements.
4. **Context cue:** only when required, e.g. “请看向房间尽头的真实物体”; explicitly mark off-screen tasks.
5. **Control dock:** persistent pause/resume and stop/exit; skip only if the protocol allows it.
6. **Optional step status:** compact remaining-time or user-confirmation state. Never use a huge countdown as the focal point.

### Stimulus presentation
- Static target: centered or protocol-defined position with a clear shape and stable contrast.
- Moving target: smooth bounded path, visible current target, no sudden jumps, no strobe/flicker.
- Trajectory: line/path is secondary to the target; path must not become visual clutter.
- Search field: consistent target sizes and spacing; instruction names the requested object/feature.
- Off-screen target: do not render a misleading on-screen substitute; show an explicit real-world instruction and a “完成此步” confirmation.
- Completion transition: short fade or cross-fade; no flash, burst, or rapid zoom.

### Interaction states
- Ready: objective, safety note if applicable, and explicit “开始训练”.
- Running: instruction, stimulus, progress, pause, stop.
- Paused: freeze stimulus and progression; show “已暂停”; provide “继续” and “结束”.
- Step transition: briefly announce the next step; do not hide controls.
- Completed: transition to the completion summary.
- Interrupted: explain that the session did not finish; offer resume only when the pinned protocol version is still valid, otherwise restart.
- Stopped: record as stopped/partial, never completed.

### Safety and accessibility
- No gaze-following claims or hidden eye tracking.
- Reduced motion replaces movement with a static target/stepwise cue where protocol permits; otherwise the protocol is unavailable in reduced-motion mode.
- Keyboard: Space pause/resume, Escape opens a clear pause/exit state; no keyboard shortcut can silently discard a session.
- Screen-reader semantics describe target state and instruction, not inferred user performance.
- Minimum target size, motion bounds, contrast range, and stimulus density must be validated centrally by the renderer policy, not hand-tuned per widget.
- Stop must remain reachable in fullscreen and on all supported display configurations.

### Acceptance
- User can identify what to do within three seconds of the step appearing.
- Target and instruction remain distinguishable at 100–200% scaling.
- Pause takes effect immediately; stop exits safely.
- Resize, DPI change, display detach, app sleep, and reduced-motion preference do not leave a runaway animation.
- Session completion is determined by the domain protocol, not by a timer or route closure.

## 5. Sub-image 03 — Training Library

**Reference region:** three prominent course cards and a category sidebar.

### Purpose
Help users discover a suitable protocol and understand its objective, audience, requirements, and safety notes before starting.

### Layout
- Page title and short explanatory subtitle.
- Filter rail or compact filter row: tier, objective, duration range, and eligibility.
- Responsive course grid: three columns on wide screens, two on medium, one on narrow.
- Course cards use consistent dimensions and a restrained surface; the thumbnail may use a distinct illustration for each protocol.
- A detail view presents the complete protocol summary before the start action.

### Course card anatomy
- Title and tier marker (T1/T2/T3).
- Objective in one sentence.
- Intended audience / age suitability where relevant.
- Estimated duration as a range or “按步骤完成”; never imply duration is a medical prescription.
- Required environment (screen target / real-world distant target / quiet space).
- Review status/provenance where relevant.
- Primary action: “查看课程” or “开始训练” depending on whether a detail view is required.

### Detail view
- Objective and intended audience.
- What the user will see and do, in step order.
- Required environment and accessibility alternatives.
- Safety notes, exclusions, stop conditions.
- Content source, reviewer/owner, protocol version, last-reviewed date.
- Explicit distinction between general practice and professionally assigned rehabilitation.

### T3 behavior
- If governance is missing, do not show a clickable “start” action.
- A future locked informational state may explain that professional review/assignment is required, without presenting it as an available treatment.
- Never allow a general user to edit clinical prescription parameters.

### Acceptance
- Filters never expose ineligible or unapproved protocols.
- Cards do not use arbitrary efficacy percentages or “recovery level”.
- Each course has distinct title, purpose, tier, provenance, and detail content.
- Empty search/filter results provide a clear reset action.

## 6. Sub-image 04 — Training Records and Progress

**Reference region:** weekly bar chart, session counts, duration, and recent activity.

### Purpose
Show what the user actually did, not whether their eyesight improved.

### Layout
1. Page heading and scope note.
2. Summary row: sessions completed, total participation time, and distinct protocols used, all derived from recorded events.
3. Period selector: 7 days / 30 days / all.
4. Activity chart: count or minutes per day with visible labels and accessible text equivalent.
5. Protocol breakdown: completed / partial / stopped, clearly distinguished.
6. Recent session list with date, protocol, tier, duration, and outcome.
7. Optional subjective feedback, explicitly labeled “你的主观感受”.

### Data semantics
- Completed means protocol completion policy was satisfied.
- Partial/stopped/interrupted are separate outcomes.
- Duration means time recorded by ClearView for that session, not total computer use.
- Self-reported comfort is not visual acuity or clinical response.
- No eye-health score, vision recovery percentage, or comparative ranking.

### Empty and error states
- No history: explain that records appear after a session; provide “浏览课程”.
- Storage unavailable: explain that the record could not be saved; do not falsely show success.
- Partial history: label the covered time range and avoid extrapolation.

### Acceptance
- Every chart value can be traced to session events.
- Filter changes update chart and list consistently.
- Export/delete actions are explicit and privacy-aware.
- Skipped steps are not counted as completed steps.

## 7. Sub-image 05 — Settings Center

**Reference region:** left settings categories and right-side controls.

### Purpose
Let users tune presentation, accessibility, reminders, and platform behavior without turning setup into a prerequisite for training.

### Categories and controls

#### Training preferences
- Preferred training tiers (T1/T2; T3 only when eligible and assigned).
- Preferred objectives and session length range.
- Recommendation frequency and quiet hours.
- Default start behavior; never auto-start a training session.

#### Visual presentation
- Light / dark / follow system.
- Stimulus size presets and safe bounded scale.
- Contrast preset, with a preview.
- Training canvas background style, limited to approved themes.
- Animation intensity: standard / reduced; respect OS reduced-motion by default.
- Fullscreen and secondary display opt-in.

#### Accessibility
- Follow OS text scaling.
- Reduced motion.
- High-contrast support.
- Keyboard shortcut reference and screen-reader support.
- Avoid color-only status indicators.

#### Notifications
- Enable/disable recommendations.
- Reminder cadence and deferral choices.
- Quiet hours.
- No focus stealing, no sound by default, no guilt language.

#### Privacy and data
- Local storage explanation.
- View/export/delete local session records.
- Clear explanation of collected fields.
- Camera and screen capture remain unused in current scope.

#### About
- App version, protocol content version, licenses, privacy information, and support links.

### Interaction
- Settings apply immediately with an undo/confirmation where meaningful.
- Destructive actions require a confirmation dialog that states exactly what is deleted.
- Changes affecting an active session are deferred until the next session unless safe to apply immediately.
- Provide “恢复默认设置” with confirmation.

### Acceptance
- Every control has a plain-language explanation and accessible label.
- Defaults allow a first session without visiting Settings.
- Settings cannot override protocol safety bounds.
- Display changes cannot leave a session in an invalid state.

## 8. Sub-image 06 — Session Completion

**Reference region:** trophy/celebration panel, session summary, and next action.

### Purpose
Close the session with clear factual feedback and a sensible next step, without gamifying clinical outcomes.

### Layout
- Calm completion symbol or restrained illustration; no competitive trophy by default.
- Title: “训练已完成” or “本次引导已完成”.
- Summary: protocol name, steps completed / total, recorded duration, and skipped steps.
- Optional self-report: “现在感觉如何？” with neutral response choices and “跳过”.
- Next action: “返回训练首页” and optional “查看训练记录”.
- If a next recommendation is offered, explain why and make it optional.

### Language rules
- Do not say “视力提升 X%”, “恢复成功”, “眼睛更健康” or “训练效果达到 X 分”.
- Do not award a clinical score or imply that adherence equals efficacy.
- Partial completion is acknowledged neutrally: “已完成 3/4 步；未完成步骤已记录”.

### Acceptance
- Summary reconciles exactly with the session event log.
- Self-report is optional and labeled as subjective.
- No automatic next session starts.
- Completion animation respects reduced motion and can be skipped.

## 9. Shared components and interaction contracts

| Component | Required behavior |
|---|---|
| Tier badge | Text + shape/icon; T1/T2/T3 meaning available to assistive technology |
| Protocol card | Objective, audience, tier, duration estimate, eligibility, provenance |
| Stimulus canvas | Renderer-driven, bounded, deterministic, semantics-aware |
| Instruction panel | One primary action sentence + optional purpose line |
| Progress indicator | Step index and overall progress; no health score |
| Session controls | Pause/resume and stop always reachable; skip only by protocol |
| Safety note | Visible before relevant session; not hidden in settings |
| Feedback control | Optional, neutral, explicitly self-reported |
| Empty state | Explain absence and offer a useful next action |
| Error state | Explain what failed and preserve safe session state |

### Interaction timing
- Use short transitions to clarify state changes, not to decorate.
- Standard page transition: fade or fade + small vertical translation, approximately 160–200 ms.
- Reduced motion: cross-fade or immediate state replacement.
- No looping ambient motion outside the training canvas.
- Avoid pulsing controls that could distract from the stimulus.

## 10. Responsive behavior and desktop specifics

- Support Windows and macOS window resizing, high-DPI scaling, display attach/detach, and sleep/resume.
- The training canvas scales proportionally while preserving target geometry and minimum target size.
- Text and controls must not overlap at 125%, 150%, or 200% display scaling.
- Fullscreen is user-initiated, has a persistent exit affordance, and never starts from a notification.
- Secondary-display presentation is opt-in and has a safe fallback to the primary window.
- Native title-bar/window behavior should remain platform-consistent; do not simulate macOS traffic lights on Windows or vice versa.
- Test both keyboard and pointer operation.

## 11. Visual QA checklist

- [ ] The training stimulus is the strongest focal point on the Player.
- [ ] Instruction is readable and does not overlap the stimulus.
- [ ] Primary and secondary actions are visually distinct.
- [ ] Pause and stop remain visible in every active state.
- [ ] Tier, eligibility, and review status are understandable.
- [ ] No unsupported clinical claims or fabricated health metrics appear.
- [ ] Reduced-motion mode has a complete usable path.
- [ ] Keyboard focus is visible and follows visual order.
- [ ] Screen reader receives meaningful labels and progress.
- [ ] Empty, loading, error, paused, interrupted, and completed states are designed.
- [ ] Layout is verified on Windows and macOS at common DPI scales.
- [ ] No platform-specific window control is imitated incorrectly.

## 12. Delivery stories — each <= 3 working days

| ID | Estimate | Deliverable | Acceptance evidence |
|---|---:|---|---|
| UX-01 | 1–2 days | Design tokens and application shell alignment | Theme/token review; screenshots at wide and compact sizes |
| UX-02 | 2–3 days | Training Player layout and state prototypes | Ready/running/paused/interrupted/completed widget tests |
| UX-03 | 2–3 days | Stimulus visual language and renderer presentation samples | Golden tests for static, moving, search, and off-screen steps |
| UX-04 | 2 days | Training Library cards, filters, and detail page | Eligibility and provenance UI tests |
| UX-05 | 2 days | Progress and record visualization | Event-to-aggregate reconciliation tests |
| UX-06 | 2 days | Settings IA and controls | Defaults, accessibility labels, active-session safety tests |
| UX-07 | 1–2 days | Completion and feedback flow | Summary/event reconciliation and reduced-motion tests |
| UX-08 | 2–3 days | Windows/macOS visual QA and responsive pass | DPI, resize, keyboard, screen-reader, and display matrix |

Dependencies: UX-01 → UX-02/03/04/05/06/07 → UX-08. UX-02 and UX-03 should be validated before polishing secondary pages.

## 13. Relationship to existing UX guide

This document specializes the existing `docs/ux-guide.md` for the visual-training platform. Existing accessibility, typography, spacing, and interaction rules remain applicable unless explicitly superseded here. The dark cinematic treatment is limited to the brand/marketing composition and the stimulus canvas; it does not replace the accessible application-shell design system.
