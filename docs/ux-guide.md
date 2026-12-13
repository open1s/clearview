# ClearView UX Design Guide

> **Visual-training platform update:** Use `docs/visual-design-spec.md` as the product-specific six-surface design authority. This guide remains the shared foundation for typography, spacing, accessibility, shell behavior, and general interaction patterns. Where the product-specific specification is more specific, it takes precedence.

- **Status:** UX direction for the Guided Journey phase (P1) and later UI phases
- **Owner:** UX/UE expert
- **Audience:** the Developer implementing `lib/`
- **Sources:** `docs/requirements.md` (product direction), `AGENTS.md` (health/privacy constraints), `ui-ux-pro-max` and `ui-taste` design skills
- **Stack constraints:** Flutter 3.50.3, Material 3, Windows + macOS desktop. **No new dependencies.** All tokens below are expressible with `ThemeData` + plain `Color`/`TextStyle`/`EdgeInsets` constants.

This guide is normative for UI work. Where it conflicts with older code in `lib/screens.dart` (hardcoded light colors) or `lib/ui/theme.dart` (dark glass theme), this guide wins; the code converges to it during the Guided Journey implementation.

---

## 1. Design principles

Derived directly from `docs/requirements.md` §1–§2 and `AGENTS.md`. Every screen and component decision below traces back to one of these.

1. **Guided-first.** The home surface answers "What should I do now?" with one primary recommendation and one primary action. Timers, statistics, and settings are supporting cast, never the hero.
2. **Routine over countdown.** A countdown is a property of one step inside a routine. No screen is organized around a big timer number as the main content.
3. **User control, always visible.** Pause, skip, defer, and stop are first-class, always-reachable controls in every active state — not buried in menus. There is no state the user cannot leave in one click.
4. **Calm, non-alarmist language.** Short sentences, plain words, no exclamation marks, no guilt ("你忽略了 3 次提醒" is banned). Missing a session is never framed as failure.
5. **No fabricated health data.** The UI shows only what ClearView actually recorded (completed/deferred/skipped routines) and, when the OS reports idle time, active computer-use time measured from keyboard/mouse activity (labeled as such). No fatigue scores, blink rates, "eye health" percentages, or attention/gaze inferences. Every metric carries a source line.
6. **No focus stealing.** Prompts are non-blocking banners or notifications; the routine player runs inside the app window the user chose to open. Fullscreen overlay only with explicit prior opt-in, always with a visible skip.
7. **Explain the why.** Every recommendation shows its reason in one line ("你已连续使用约 25 分钟" — schedule/signal-based, honestly labeled). When the reason is only schedule-based, say so.
8. **One accent, locked.** One accent color carries all primary actions, active states, and progress across every screen. Neutrals do the rest (ui-taste anti-slop law).
9. **Calm motion.** Motion explains state change (step advance, completion); it never decorates. Reduced-motion settings collapse all motion to cross-fades.
10. **Honest degradation.** When a signal is unavailable (fullscreen detection, OS idle), the UI says so in one quiet line instead of pretending.

---

## 2. Visual system

### 2.1 Style direction

**Calm clinical-soft**: flat surfaces, generous whitespace, one teal accent, soft neutral greys, 12–16 px corner radii, no glassmorphism, no decorative gradients, no shadows-as-decoration (ui-taste anti-slop: one accent, one grey family, shape lock, zero gradients without brand reason). The existing immersive scenario screens (Ocean Drift etc.) are the single sanctioned exception: atmosphere animation lives there and nowhere else.

### 2.2 Color palette

One grey family (cool slate). One accent (teal — continuous with the existing cyan brand). Semantic green/amber/red reserved for status only, never decoration.

#### Light theme (default)

| Token | Hex | Usage |
|---|---|---|
| `background` | `#F6F9FB` | App background |
| `surface` | `#FFFFFF` | Cards, panels, header bar |
| `surfaceAlt` | `#EEF3F6` | Nested blocks, hover fill, table stripes |
| `ink` | `#16323F` | Primary text (≥ 12.6:1 on surface) |
| `muted` | `#475569` | Secondary text, captions (7.5:1 on surface) |
| `faint` | `#64748B` | Tertiary/meta text only, ≥ 12 px (4.76:1) |
| `border` | `#DDE5EB` | Hairlines, card outlines |
| `accent` | `#0E7490` | Primary buttons, active nav, progress, links (4.6:1 on white) |
| `onAccent` | `#FFFFFF` | Text/icons on accent |
| `accentSoft` | `#E0F2F7` | Accent tint fill: selected nav item, info banners |
| `success` | `#047857` | Completion states, "done" checks (5.2:1) |
| `successSoft` | `#E7F6EF` | Completion banner fill |
| `warning` | `#B45309` | Caution text (e.g., "signal unavailable") (5.3:1) |
| `danger` | `#B91C1C` | Destructive actions only (5.9:1) |
| `focusRing` | `#0E7490` | Keyboard focus outline, 2 px |

#### Dark theme

| Token | Hex | Usage |
|---|---|---|
| `background` | `#0C141A` | App background |
| `surface` | `#132029` | Cards, panels |
| `surfaceAlt` | `#1A2B36` | Nested blocks, hover fill |
| `ink` | `#E8EEF2` | Primary text (≥ 13:1 on surface) |
| `muted` | `#A8B8C4` | Secondary text (≥ 7:1) |
| `faint` | `#8296A3` | Tertiary/meta text (≥ 4.6:1) |
| `border` | `#24363F` | Hairlines |
| `accent` | `#3ECFDF` | Primary actions, progress (≥ 8:1 on background) |
| `onAccent` | `#06222A` | Text on accent (dark text on bright teal) |
| `accentSoft` | `#123B44` | Accent tint fill |
| `success` | `#4ADE80` | Completion states |
| `successSoft` | `#12331F` | Completion banner fill |
| `warning` | `#FBBF24` | Caution text |
| `danger` | `#F87171` | Destructive actions |
| `focusRing` | `#3ECFDF` | Keyboard focus outline |

Rules:

- Never hardcode hex in widgets; all colors come from `ThemeData`/`ColorScheme` extensions (see §8).
- Accent is spent on: primary action, active navigation, progress indicators, focus ring. Nothing else. Charts use accent + `muted`; status colors appear only in status contexts.
- Dark mode follows the OS (`theme:` + `darkTheme:` on `MaterialApp`, no in-app toggle in v1; add one later under Settings → Appearance if requested).

### 2.3 Typography

**Font:** platform system UI stack — Segoe UI Variable on Windows, SF Pro on macOS (Flutter's default). Rationale: zero new dependencies, native rendering, no font-loading lifecycle. The skill's wellness pairing (Lora/Raleway) is recorded as the optional future brand direction only if fonts are ever bundled as assets; do not add `google_fonts`.

**Scale** (logical px; all sizes respect `MediaQuery.textScalerOf`):

| Role | Size / line height | Weight | Usage |
|---|---|---|---|
| Display | 28 / 36 | 600 | Page title on Guided Journey only |
| Title | 20 / 28 | 600 | Page titles (secondary pages), card titles |
| Heading | 16 / 24 | 600 | Section headings inside cards |
| Body | 15 / 22 | 400 | Default text, step instructions |
| Secondary | 13 / 18 | 400 | Captions, reasons, helper text |
| Meta | 11 / 16 | 400 | Source lines, timestamps, legal-ish notes |
| Metric | 24 / 32 | 600 | Statistics numbers (tabular figures) |

Rules:

- Body text minimum 13 px; nothing below 11 px anywhere.
- Line length in reading panels ≤ ~70 characters (max content width 720 px for prose, 1080 px for the app shell).
- Emphasis via weight of the same face only — never a second font, never color for emphasis inside body text.
- Countdown digits use tabular figures so they don't jitter.

### 2.4 Spacing & shape

- **Spacing scale:** 4 / 8 / 12 / 16 / 24 / 32 / 48. Related controls: 8–12 apart; sections: 24–32 apart; more space above a heading than below.
- **Page padding:** 24 px; card padding: 20 px.
- **Corner radii (shape lock):** cards & panels 16, buttons & inputs 10, chips/badges 999 (pill), dialogs 20. No other radii.
- **Elevation:** flat by default. Cards = `surface` + 1 px `border`, elevation 0. Only dialogs and floating snackbars get elevation (8 / 4). No colored halos, no glass blur outside scenario screens.

### 2.5 Iconography

- Material Symbols outlined set (Flutter's built-in `Icons.*_outlined`), 20 px inside text contexts, 24 px in navigation, stroke-consistent. No emoji in UI chrome, ever.
- Direction: nature-and-rest metaphors (leaf, cup, eye, moon, window/sun) over medical metaphors (no stethoscopes, crosses, or pulse lines — this is a habit tool, not a clinic).
- Every icon-only control gets a tooltip AND a `Semantics` label; prefer icon+label for all primary actions.

### 2.6 Motion

- Vocabulary: **fade + 8 px vertical slide, 180 ms, ease-out** for content state changes (step advance, panel swap); **150 ms color/opacity** for hover/press; **250 ms ease-out** for dialog/sheet entrance, 150 ms exit (exits faster than entrances).
- Animate at most 1–2 elements per view change. Never animate layout size; never animate anything the user is reading.
- **Reduced motion:** when `MediaQuery.disableAnimationsOf(context)` is true (maps to OS reduce-motion), replace all slide/scale with pure cross-fade (120 ms) and disable the step "breathing" cue and any looping atmosphere animation outside scenario screens (scenario screens keep a static poster frame).
- The step visual cue (§5.2) may gently pulse (2 s cycle, opacity 0.7→1.0) to indicate "this step is active" — this is the only looping animation in the core product, and it is disabled under reduced motion.

---

## 3. App shell & navigation

- **Layout:** left sidebar (220 px) on windows ≥ 1050 px wide; `NavigationBar` at the bottom in compact windows. Content column centered, max width 1080 px.
- **Order:** Guided Journey (default, pre-selected on launch) · Routine Library · Progress · Settings. The existing Dashboard/Scenarios entries fold in: "总览" is replaced by Guided Journey; immersive scenarios become an optional step type inside routines and a Routine Library entry, not a top-level tab.
- **Sidebar:** app wordmark top; nav items with icon + label; selected item = `accentSoft` pill fill + accent icon; version string bottom in `meta` style.
- **Header:** current page title only. Global status line (e.g., "本地记录 · 未连接系统活动监测") lives in the sidebar bottom or Settings, not as a permanent header element.
- **Keyboard:** every interactive element reachable by Tab in visual order; Esc pauses (never cancels) an active routine; focus ring 2 px `focusRing` with 2 px offset, always visible — never suppressed.

---

## 4. Screen-by-screen UX spec

### 4.1 Guided Journey (home, primary surface)

The only surface allowed to use the Display type size. Answers, top to bottom:

1. **Recommendation card** (the hero, ~40% of viewport height):
   - Eyebrow (`secondary`, accent color): the reason — "已连续使用约 25 分钟" or "按你的休息计划" (honestly labeled; schedule-only reasons say "按你的休息计划").
   - Title (`display`): the routine name, e.g., "远眺休息".
   - One-line purpose (`body`): what it does for the user, no health claims — "离开屏幕片刻，让眼睛看看远处。"
   - Primary button (accent filled): "开始" / "继续" (if paused/interrupted) — one label per intent, always "开始"/"继续", never "Start now"/"立即体验" variants.
   - Secondary text button: "稍后提醒" (defer, opens 5/15/30-min choice inline) and "今天不用" (dismiss for this cycle). Both are always visible, never hidden behind an overflow menu.
2. **Active/paused routine strip** (replaces the card when a session is underway): routine name, step x of y, thin progress bar, "回到引导" button. Tapping anywhere on it opens the player.
3. **Calm alternative** (when no recommendation): a quiet panel — "现在没有需要提醒的事。你可以随时从引导库开始一次休息。" plus a low-key "浏览引导库" link. No invented urgency, no red, no badge counts.
4. **Secondary row** (deliberately small, `secondary` type): links to Progress and Settings. No metric tiles on the home surface.

**States to implement (match FR-01 acceptance):** first-run (see 4.6), recommendation, no-recommendation, active, paused, interrupted ("上次引导被中断了，可以继续或重新开始" — neutral wording, no apology theater).

### 4.2 Routine Player (the guided routine)

Full content area, single-column, max width 720 px, centered vertically. One step at a time.

Layout per step, top to bottom:

1. **Routine header:** routine name (`title`), "第 2 步 · 共 4 步" (`secondary`), thin overall progress bar (accent, 4 px).
2. **Step instruction block:** the step's purpose line (`secondary`, muted) — *why* this step exists ("让睫状肌… " is banned; say "让眼睛从近处切换到远处，放松一下"); then the instruction itself (`heading` size, `ink`) — one imperative sentence, e.g., "望向房间尽头或窗外的物体，保持放松。"
3. **Visual cue zone** (~200 px): a calm abstract illustration or gentle pulse dot indicating the active step. For "look away" steps the cue explicitly says (meta text): "请看向真实物体——屏幕上的动画不能代替远眺。" Under reduced motion the zone shows a static illustration.
4. **Step progress area:** for timed steps, a slim linear progress bar (accent) with remaining time in `secondary` text ("约 15 秒") — **never** a giant numeric countdown as the visual center. For user-confirmed steps, no timer at all; just the primary "好了" button.
5. **Control row (always visible):** primary action ("继续" for confirmed steps / auto-advance note for timed steps) · "暂停" · "跳过此步" · "结束" (stop). Stop asks one inline confirm ("结束这次引导？" / "结束" / "继续引导") only if ≥ 1 step is incomplete; otherwise it exits directly. All controls ≥ 40 px tall.
6. **Completion state:** success check (success color), calm recap ("完成了 4 步中的 4 步" or "完成了 3 步，也很好。"), one follow-up suggestion ("接下来可以…"), and "完成" button that returns to Guided Journey. Skipped steps are recorded as skipped, never as completed, and never shamed.

**Transitions:** step advance = fade+slide 180 ms; timed step auto-advances with the same transition and a brief "下一步：…" preview line during the last 3 seconds (text, not a beep).

**Interruption/recovery:** app restart or sleep during a routine → on relaunch the home shows the paused strip with "继续" / "重新开始" / "放弃". Never auto-resume into an overlay.

### 4.3 Routine Library (secondary)

- Grid of routine cards (2–3 per row, 320 px min width): routine name (`title`), purpose one-liner (`body`), total duration ("约 2 分钟", `secondary`), step count. Card tap → detail view.
- Detail view: purpose paragraph, ordered step list (number, instruction, duration or "由你确认"), "开始这次引导" primary button. Content provenance appears as meta text ("内容来源：ClearView 通用护眼习惯指南 · 已审阅 v1.2") — required by FR-05.
- No "difficulty", no streaks, no badges, no comparison language.

### 4.4 Progress (secondary)

- Header states scope honestly: "只统计 ClearView 中实际完成的引导，不代表系统屏幕使用时间。"
- Top: three quiet metric tiles (Metric type scale): 完成休息 / 完成训练 / 完成引导 (7 天). Numbers only from recorded events; empty = "0 次" with a neutral empty state (§6.5), not a guilt message.
- Middle: 7-day bar chart — accent bars on `surfaceAlt` track, day labels in `secondary`, counts in tabular figures. Color is never the only carrier of meaning: counts are printed.
- Bottom: recent activity list (event type, time, outcome: 完成/跳过/中断). Deferred/dismissed reminders are listed distinctly and never counted as completions (FR-06).
- Data controls (export CSV, delete records) live here AND in Settings → 数据与隐私; destructive delete always confirms via dialog with explicit consequence text.

### 4.5 Settings (secondary)

Grouped panels, each with `heading` + one-line explanation of effect (FR-08):

1. **提醒节奏** — blink cue toggle + rate (6–8/分钟, slider with value label), break interval (5–30 分钟), reminder style radio (柔和/标准/仅记录). Each control's caption states what it changes in plain language.
2. **免打扰** — quiet hours (time range picker), pause-during-fullscreen toggle with honest caption ("检测不可用时将按保守方式处理" until FR-07 lands).
3. **引导偏好** — preferred routine types (multi-select chips), overlay opt-in toggle with explicit description of what fullscreen overlay does and that it can always be skipped.
4. **辅助功能** — reduce-motion override (跟随系统/开启/关闭), text size note pointing to OS scaling.
5. **数据与隐私** — plain-language storage statement (local only, 90-day retention, no screenshots/window titles/keyboard content), export CSV, clear records (danger-styled, confirmed).
6. **应用** — launch at login, close-to-tray, reset-to-default button.

Every setting applies immediately with a quiet inline confirmation; no "Save" button. Reset-to-default confirms first.

### 4.6 First launch

Three lightweight steps max, skippable, ≤ 60 seconds total:

1. Welcome: what ClearView does in two sentences + "开始第一次引导" primary CTA and "先看看设置" text link.
2. One preference choice (reminder style: 柔和/标准/仅记录) with sensible default pre-selected — a single choice, not a wizard.
3. Straight into a short guided routine (the "look away" routine) so value arrives before configuration.

Skipping anything is allowed and never re-prompted aggressively.

### 4.7 System surfaces (tray, notifications, banners)

- **In-app banner** (reminder while app is open): top of content area, `accentSoft` fill, accent left edge 3 px, one-line reason + action ("开始休息") + "稍后" + close icon. Auto-dismisses after 60 s; never modal; never steals focus.
- **OS notification:** title "ClearView", body = the same one-line reason + action phrasing; deep-links to the Guided Journey. No sounds by default in 柔和 mode.
- **Micro-break card (seamless rest):** a compact 344 px card docked bottom-right over the current screen with a slim ring countdown, one line of purpose ("看向远处，松开下巴"), 「开始 20 秒」 and 「稍后 5 分钟」. It never blocks work: no window is focused or covered. Reaching the tray item 「开始 20 秒微休息」 starts it straight away; completion records a break that resets the continuous-use stretch. The completed recap offers 「接着忙」 and 「来一次远眺」 without auto-starting a routine.
- **Tray menu:** 打开 ClearView / 开始 20 秒微休息 (starts the last session immediately) / 稍后提醒 (5/15/30 分钟) / 退出. Tray icon is monochrome, adapts to menu bar/taskbar theme.

---

## 5. Component specs

### 5.1 Guidance card (recommendation)

- Container: `surface`, radius 16, 1 px `border`, padding 24. Optional 3 px accent left edge when a recommendation is active (absent in the calm-alternative state — the edge color itself signals "action available").
- Content order: reason eyebrow → title → purpose → primary button row → defer/dismiss row.
- Min height 180 px; the primary button is the largest button on the screen (height 48 px).

### 5.2 Step progress indicator

- Overall: 4 px linear bar, `surfaceAlt` track, accent fill, above the step list; label "第 x 步 · 共 y 步".
- Per-step (in recap/library contexts): numbered circles 24 px — completed = success fill + white check; current = accent outline + accent number (with the gentle pulse under non-reduced motion); skipped = `border` outline + muted number + strikethrough-free muted label; upcoming = `border` outline + muted number.
- Never color-only: circles carry number/check glyphs.

### 5.3 Countdown treatment

- A countdown is a step property, rendered as: slim progress bar + "约 N 秒" text in `secondary`. Maximum numeric size for remaining time is the `title` role (20 px) placed beside the bar — **never** a 42 px+ hero number (this explicitly replaces the current `_InfoPage` treatment).
- If a countdown doesn't improve the instruction, the step has none (user-confirmed steps).
- Paused state: bar freezes, label "已暂停", controls switch to "继续".

### 5.4 Buttons & actions

| Variant | Look | Use |
|---|---|---|
| Primary | accent fill, `onAccent` text, radius 10, height 40 (48 for the journey hero) | One per view: 开始/继续/好了/完成 |
| Secondary | outlined, `ink` text, `border` | 暂停, 浏览引导库 |
| Text | accent text, no fill | 稍后提醒, 跳过此步, 今天不用 |
| Danger | `danger` outline or fill | 清除记录, 结束 (confirm step) |

- Min size 40 × 40 px (desktop pointer target; exceeds WCAG 2.2's 24 px minimum), 8 px minimum gap between adjacent targets.
- Labels are verbs matching intent exactly; one phrasing per intent across the app ("开始" everywhere, never "立即开始"/"开始吧").
- Press feedback: background darken 150 ms (no scale on desktop). Disabled: 38% opacity + disabled cursor, with the reason disabled where non-obvious.

### 5.5 Empty states

Composed, never a lone icon: small outline illustration (24–48 px, `faint`) + one sentence saying what's missing + one action to fill it.

- No recommendations: "现在没有需要提醒的事。" + "浏览引导库".
- No history: "还没有完成记录。完成第一次引导后会显示在这里。" + "开始一次引导".
- Storage unavailable: "本地记录暂不可用，统计数据已停用。" (warning color, honest, no fake zeros).

### 5.6 Banners, snackbars, dialogs

- Banner: see 4.7. Snackbar (floating, radius 12, surface + elevation 4): operation feedback only ("已导出到 …"), 4–6 s, optional one action.
- Dialog (radius 20, elevation 8): destructive confirms and stop-confirmation only. Title = the question, body = consequence, actions = 取消 (text) + confirm (filled, danger if destructive). Never used for promotions or tips.

---

## 6. Accessibility

- **Contrast:** body text ≥ 4.5:1, large text (≥ 18 px bold / 24 px) ≥ 3:1, non-text UI indicators (progress fill, focus ring, borders conveying state) ≥ 3:1 against adjacent colors. All token pairs in §2.2 were chosen to meet this; any new color pair must be measured before use.
- **Targets:** ≥ 40 × 40 px interactive targets, ≥ 8 px spacing (desktop pointer context; WCAG 2.2 AA minimum is 24 px — we hold a higher bar).
- **Focus:** visible 2 px `focusRing` + 2 px offset on every focusable element; logical Tab order; Esc = pause in the player; Enter activates the primary action.
- **Screen readers:** every icon-only control has a `Semantics` label; step transitions announce "第 x 步：〈instruction〉" via `Semantics` live region; progress bars carry `Semantics(value: "第 2 步，共 4 步")`; countdown remaining time is announced as text, not per-tick.
- **Reduced motion:** honor `MediaQuery.disableAnimationsOf`; collapse to cross-fades; disable the pulse cue and looping atmosphere; static poster in scenario screens. Also expose the manual override in Settings → 辅助功能.
- **Text scaling:** all type via `TextTheme` scaled by `MediaQuery.textScalerOf`; layouts must survive 1.3× without clipping (test the player control row at 1.3×).
- **Color independence:** state is never color-only (numbers on bars, check/cross glyphs, text labels on statuses).

---

## 7. Do / Don't (health-safety & tone)

**Do**

- Do say: "休息一下，看看远处", "按你的节奏来", "完成了 3 步，也很好".
- Do label every metric with its source ("来自 ClearView 本地完成记录").
- Do keep defer/dismiss visible at every prompt.
- Do show "屏幕动画不能代替远眺" wherever a visual cue accompanies a look-away step.
- Do route symptom language to safety: if content ever touches discomfort ("如果感到不适，请停下来休息；持续不适请咨询专业人士"), keep it generic and non-diagnostic, and stop there.

**Don't**

- Don't use medical framing: no "治疗/预防/缓解干眼症", no "睫状肌训练", no clinical claims, no "20-20-20 法则" presented as clinically proven (it may appear as a named habit convention only with reviewed content metadata).
- Don't prescribe fixed blink rates or durations as medically required — present them as product defaults the user can change.
- Don't include eye-pressing/rubbing, forced rapid blinking, staring contests, or any painful movement in any routine or illustration.
- Don't show fatigue scores, "eye health" percentages, blink-rate measurements, per-app usage of other applications, or usage figures when the OS idle signal is unavailable.
- Don't guilt: no streak-loss messages, no "你已经 X 天没有休息", no red badges for missed sessions.
- Don't steal focus: no modal prompts, no auto-opened fullscreen overlay, no window grab — ever.
- Don't make the countdown the hero of any screen.
- Don't use alarm sounds, red warning styling, or urgent language for routine reminders.

---

## 8. Implementation notes for the Developer

- Centralize §2 tokens in `lib/ui/theme.dart` as `ThemeData` (light + dark) plus a small `CvTokens` class for spacing/radius constants; delete the hardcoded `ink/muted/blue/line` constants in `lib/screens.dart` and the unused glass palette as screens migrate. Access everything via `Theme.of(context)` — no static color references in widgets.
- `MaterialApp(theme: light, darkTheme: dark, themeMode: ThemeMode.system)`.
- Reuse Material 3 components (`Card`, `FilledButton`, `LinearProgressIndicator`, `NavigationBar`) styled by the theme; custom widgets only where this guide specifies (guidance card, step indicator, banner).
- No new packages: fonts are system defaults, icons are built-in Material, charts are the existing hand-rolled bars.
- Widget tests should assert on semantics labels and state text (recommendation / no-recommendation / active / paused / interrupted), matching FR-01's acceptance list.

---

## 9. Verification note

This guide is a design document; no visual rendering or screenshot comparison was performed (no image-generation or rendering pass was in scope for this deliverable). Contrast ratios above are computed from the hex values against their stated backgrounds; the Developer should confirm them with a contrast check when implementing tokens, and validate real renders (light + dark, 1.0× and 1.3× text scale) during the Guided Journey build per the ui-taste visual-verification workflow.
