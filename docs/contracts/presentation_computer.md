# Module contract: presentation_computer

- Status: **proposed** (rewritten for the GDD 1.1.0 timing bar in #134; pending approval of R1 and R2)
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/computer/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (#110: shows the screen when the player uses a station, forwards state, connects intents). State source: R2 (`@joseDanielRestrepoOrozco`) vibecoding rules (#117), always through R1. Diegetic use on 3D monitors: R3 (`@juanDiegoR63`) through the separate `diegetic_screens.md` contract (#20).**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **GDD 1.1.0 p. 14 (table 10, figure 2), p. 17-18 (2.3.1, figure 4, table 14) and p. 35 (table 30). Requirements VIB-001, VIB-002, VIB-003, VIB-004, VIB-005, VIB-008, VIB-012, VIB-013, VIB-018, VIB-020, VIB-021, VIB-025, CTL-007, APP-013, UIX-012, ART-008, AST-029, AST-030.**
- Issues: [#12](https://github.com/Cruz1122/vibeliving/issues/12) (`R4-08`, first version), [#134](https://github.com/Cruz1122/vibeliving/issues/134) (`R4-26`, this version). Tool styles: [#141](https://github.com/Cruz1122/vibeliving/issues/141) (`R4-33`).
- Sibling contract: [`presentation_phone.md`](presentation_phone.md).

## Single responsibility

The vibecoding screen **displays** the dashboard the player is building ("Torre de control"), the timing bar, and the progress and quality of the active contract, and **emits an intent** each time the player presses Enter. It never decides whether an attempt is a hit, and never computes work, quality, stress or the size of the zone.

**Out of scope:**
- Hit or miss, work per hit, quality cost, stress, streaks and the effective zone (R2, #117 and #161; balance R5).
- Delivering the contract: it happens on the phone (#135). The computer is only a vibecoding station, not a navigable system (GDD p. 35, APP-013).
- Sitting down at / leaving the station in the 3D world and the hands animation (R1 / R3).
- The texture shown on 3D monitors (`diegetic_screens.md`, #20). Animations per tool level (#141 leaves them out).
- Audio: none is approved. The screen only exposes the hook.

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/computer/computer_screen.tscn` |
| Root node type | `Control`, full rect. The monitor inside keeps a logical size of **1600 × 1000 px** (16:10), centered over a dimmed backdrop. `# PROVISIONAL (R5: screen size)` |
| Placement | 2D overlay shown by R1 while the player uses the station. In a 1600 × 1000 `SubViewport` the monitor fills it (#20). |
| Dependencies required to open | None. Opens standalone with tool level `0`, no contract, no zone and no session. |
| Player input | **Enter** (main or numpad, without Alt/Ctrl/Meta) is the attempt (`attempt` action). **E** (`interact`) or **Escape** asks to leave; a leave key pressed in the same frame the screen appears is ignored, so the key that opened it cannot close it. Right click is not bound. `# PROVISIONAL (R5: leave key, OQ-16)` |

### Tool levels (canonical)

| `tool_level` | Tool (GDD table 10) | What changes |
|---|---|---|
| `0` | I — Optical Studio con Copassanger (also the contingency look) | Light, plain lilac-grey background with dark text; lens icon. |
| `1` | II — OpenVibe desde la terminal | Dark plain background, monospaced font and square corners; terminal icon. |
| `2` | III — Vibex | Soft purple gradient, "AI-Powered" badge and rounder cards; hexagon icon. |
| `3` | IV — Pointer con Clawd | Deeper purple gradient, badge and drawn sparkles next to the title; pointer-and-claw icon. |

The dashboard has the same parts, texts and layout at every level (GDD figure 2, VIB-020). Team comment of 2/12 ("too many colors", "too much contrast"): the computer interface and the four dashboards use only the short palette of the theme (`BACKGROUND`, `PANEL`, `PANEL_BORDER`, the action green `BUTTON`/`ACCENT`, `TEXT`, `TEXT_MUTED`), borders of 1-2 px and neutral cards, buttons and badges. Each level keeps the background of GDD table 10 (VIB-020) made sober: I light, II dark, III and IV soft gradients made only of purples of the palette family (`ToolStyles.SURFACES`), without rainbow or bright accents. On top, one identity that is not a color (font, badge, sparkles, corners), plus its name and icon in the title bar (UIX-012); the timing bar is the same at every level. The monitor frame (the computer model), the size and every value stay (VIB-021). The styles live in `scripts/tool_styles.gd`; all colors are `# PROVISIONAL (R5: final palette)`. The tools and icons are fictional and drawn in code: none copies a real product. Contingency uses level `0` (`ToolStyles.CONTINGENCY_LEVEL`).

### Public methods (root node)

All methods only change what is shown. Setters may be called before the node is in the tree.

| Method signature | Caller | Description |
|---|---|---|
| `set_zone(width: float) -> void` | R1 (from R2) | Width of the target zone as a share of the bar, `0.0`–`1.0`, with difficulty, stress, tool and the result of earlier attempts **already applied**. No session runs before the first call. It may change after every attempt (#141 review: a hit narrows it, a miss widens it; the rule and the amounts are R2's). The new width is accepted at once (`get_zone()`, the label "Zona de acierto: N %") and the painted zone **slides** to it around the same center in `zone_resize_seconds`; no slide with `reduce_motion`, while hidden, for the first zone or for `0`. |
| `set_zone_center(center: float) -> void` | R1 (from R2) | Middle of the zone, `0.0`–`1.0`. Stays until the next call; default `0.5` `# PROVISIONAL (R5: zone position)`. The first zone of a session is centered and R2 moves it after every hit ([19_state_modifiers.md](../design/requirements/19_state_modifiers.md), section 4); R1 sends the new center before the new width, so the width slides around it. R2 keeps the whole zone inside the bar; the painted zone is `[center - width/2, center + width/2]`, still **cut** at the ends as a guard. |
| `set_decoy_zone(width: float, center: float) -> void` | R1 (from R2) | Psychosis decoy: a second zone of `width` around `center`, painted like the zone at a flickering strength, never named and never edged by the label. R2 places it apart from the real zone and judges an attempt inside it as a miss; the screen only paints it. `0` width removes it, whatever the center (R2 sends `NAN` then). With `reduce_motion` it stays still at half strength. Hidden under elucubration. `# PROVISIONAL (R5: decoy flicker)` |
| `set_crossing_seconds(seconds: float) -> void` | R1 (from R2) | Seconds the indicator takes to cross the bar once. The session shortens it after every hit and sends the new value; the domain owns the floor. Invalid or non-finite values are ignored. |
| `set_session_active(active: bool, reason: String = "") -> void` | R1 (from R2 `start` / `session_finished`) | Opens or closes the session. Opening needs a contract and starts the indicator at the left end. `reason` is the text shown while closed. Repeating the current value changes nothing. |
| `set_elucubration_active(active: bool) -> void` | R1 (from R2 / HUD state) | While active the **whole bar** is painted as valid, with the elucubration color of the theme (`Palette.RUMINATION`, the HUD bar), and the label "Elucubración: toda la barra vale"; the hint says that any point counts. The timing bar and the progress bar become the HUD rumination bar itself (`pill_bar.gdshader` in liquid mode, violet, wavy surface and shine) and a hit flashes the timing bar white. Entering, the zone swells into that bar in 0.6 s and lands with a flash while the progress bar crossfades and its liquid rises; leaving, it shrinks back into the zone. `reduce_motion` switches at once, stills the liquid and drops the flash. Only a look: Enter still emits the position and **R2 decides** the hit. The received zone is kept and comes back when it ends. Same at the four tool levels. |
| `set_progress_blocked(blocked: bool, message: String = "") -> void` | Playground and tests | While blocked, the indicator stops, Enter has no effect, and the screen shows a message. `message` replaces the default text. The session is kept. |
| `show_attempt_result(hit: bool) -> void` | R1 (from R2 `attempt_resolved`) | Paints the result of the last attempt (text, mark, flash) and emits the sound hook. Ignored while hidden. May be called inside `attempt_requested`. |
| `discard_pending_attempt() -> void` | R1 (when R2 ignores a press) | Clears the pending mark and text of a press that will get no result. A press that already has a result keeps it. |
| `set_progress(value: float) -> void` | R1 (from R2) | Work done on the contract, `0.0`–`1.0`. Also assembles the dashboard. |
| `set_quality(value: float) -> void` | R1 (from R2) | Quality of the contract, `0.0`–`1.0` (R1 divides the 0–100 value). Independent of progress. |
| `set_contract(contract_id: StringName, client_name: String, title: String, deadline_label: String) -> void` | R1 (from R2) | Active contract shown in the header. `deadline_label` comes formatted. A different non-empty id than the current one resets progress to 0 and quality to unknown (-1); send `set_progress`/`set_quality` after it. |
| `clear_contract() -> void` | R1 | No active contract: values hidden, empty dashboard, session closed, title, deadline, project choices, progress and quality reset, and the screen explains that there is no project. |
| `set_project_choices(projects: Array) -> void` | R1 | Workable projects (active or late with work left) offered before starting when more than one is open. Each entry carries `{id, client, title, deadline, progress, late}`. When `projects.size() > 1` and no contract is active, the screen renders a picker overlay with one focusable button per project; the first row (or the previously focused project after a refresh) takes the focus, so `ui_up`/`ui_down`/`ui_accept` (keyboard and gamepad) choose. Calling it again with an unchanged list rebuilds nothing. |
| `set_tool_level(level: int) -> void` | R1 (from R2) | Changes the look. Clamped to `0`–`3`. Repaints the same nodes: it does not rebuild the scene and does not touch the session (indicator, attempt of the crossing, mark, feedback), the values or the contract. A `SubViewport` showing the screen keeps the same texture object. In contingency R1 sends `0`. |
| `get_zone() -> Vector2` (received zone, cut at the ends; not the slide nor the elucubration bar), `get_decoy_zone() -> Vector2` (received decoy, zero length without one), `is_elucubration_active()`, `get_progress()`, `get_quality()` (`-1.0` before the first value), `get_contract_id()`, `get_project_choices()`, `is_project_picker_visible()`, `get_tool_level()`, `get_feedback()` (`&""`, `&"pending"`, `&"hit"`, `&"miss"`), `is_session_running()`, `is_progress_blocked()`, `is_hand_pressing()`, `get_hand_press_count()` | Tests, R1 diagnostics | Last accepted values. The hand is the 2D hand next to ENTER (ART-002): every emitted `attempt_requested` plays a 0.14 s press toward the key; `reduce_motion` counts the press and leaves the hand still. Presentation only: it never depends on the verdict. |

### Configuration (display only)

| Export | Default | Status |
|---|---|---|
| `reduce_motion` (root) | `false` | No fades, tint, sliding bars or sliding zone. The indicator still moves and every result keeps frame, text and mark. |
| `progress_duration`, `flash_seconds` (root) | `0.35` s | `# PROVISIONAL (R5)` |
| `zone_resize_seconds` (root) | `0.25` s | Slide of a new zone width. `# PROVISIONAL (R5)` |
| `crossing_seconds` (`%TimingBar`) | `2.0` s | Initial sweep time. The session replaces it with `set_crossing_seconds` after every hit. |
| `back_and_forth` (`%TimingBar`) | `true` | Proposed in the GDD. `# PROVISIONAL (R5)` |

## Outputs, events, and signals (intents)

| Signal | Emitted when | Notes |
|---|---|---|
| `attempt_requested(indicator_position: float, crossing_index: int)` | Enter is pressed while the session runs. `0.0` is the left end and `1.0` the right end, in both directions. `crossing_index` is `%TimingBar.get_crossing_index()` at the press. | **Every press is emitted**; the screen has no per-crossing limit. R2 resolves every press except under the elucubration buff, where it resolves one per `crossing_index` (BAL-D1). Key repeat (echo) never emits. Also the hook for the button click sound. Changes no value by itself. |
| `project_selected(contract_id: StringName)` | The player clicks or accepts (`ui_accept`) a project in the multi-project picker (`set_project_choices`). | Intent only: the screen never mutates contract or session state; R1 validates the id and starts the chosen session. R1 re-pushes the list on hour and day ticks and when a contract changes status or work, so a finished project never stays as a row. |
| `feedback_cue_requested(cue: StringName)` | A result is shown. `cue` is `&"hit"` or `&"miss"`. | Sound hook. The screen plays no audio. |
| `computer_close_requested()` | Right click (`interact`), Escape or the "Levantarse" button. | R1 ends the session (R2 keeps work and quality) and returns control to the FPS controller. The event that opened the screen does not close it. |

## Invariants

1. Progress and quality are two separate values, bars and labels. Both are within `[0.0, 1.0]`. Progress reads `100%` only at `1.0`; quality shows one decimal when needed.
2. Progress, quality, zone, session, block, contract and tool level are **never changed by the screen itself** (`clear_contract` closes the session).
3. The position of the indicator depends only on the total time of the session, not on how it is split into frames.
4. The dashboard shows more at every increase of progress and is complete only at `1.0`.
5. No signal depends on color alone: the zone is named and edged (elucubration too, with its own label); the normal zone is one flat `Palette.BUTTON` green at every level, with no pattern, gradient or shader, hit and miss differ in text, mark shape and frame, and a spent indicator is explained by the mark. At every tool level the bar sits on an opaque dark dock with WCAG contrast of at least 3:1 for zone, edges and indicator and 4.5:1 for its text (figures printed by the test).
6. While the session runs, Enter is consumed by the screen and does not reach the world. While a session runs the screen has no focusable control and releases the focus of others in its viewport. Only the project picker, which exists only while no session runs, has focusable buttons.
7. The scene opens and runs without `gameplay/`, `world/`, `content/`, or `main.tscn`, and works the same inside a `SubViewport`.
8. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.
9. A tool level change keeps the node tree, the monitor frame and size, and the whole session state.

## Allowed dependencies

- `res://game/presentation/...` (own scenes, scripts, theme) and Godot built-ins.
- `scripts/vibecoding_stub.gd` stands in for #117 in the playground and the tests only, **never** in `computer_screen.tscn`.

## Lifecycle

1. **Creation:** R1 instantiates `computer_screen.tscn` once and keeps it hidden until the player uses a station.
2. **Opening:** `set_tool_level`, `set_contract`, `set_zone`, `set_zone_center`, `set_progress`, `set_quality`, show, `set_session_active(true)`.
   If an employee is using the workstation, the session instead shows that employee's contract, tool, progress and quality without starting a player session. It uses `set_session_active(false, reason)` to keep the existing dashboard read-only. Tool purchase and payroll are separate office menus.
3. **Use:** `attempt_requested` → R2 `attempt(position, crossing_index)` → `set_progress` / `set_quality` / `show_attempt_result`; R1 also forwards `set_zone_center`, `set_zone`, `set_decoy_zone` and `set_crossing_seconds` after every attempt and whenever a bar, the buff or psychosis changes. `set_zone` may change the width at any time (it slides); `set_elucubration_active` may switch at any time.
4. **End:** R2 `session_finished(reason)` → `set_session_active(false, text)`. An active session keeps accepting work at 04:00 (#152).
5. **Release:** hiding keeps the state and stops the indicator. Freeing it drops it; R1 replays it.

## Errors and failures

| Failure condition | Screen behavior | Consumer response |
|---|---|---|
| A value outside `[0.0, 1.0]` | Clamped silently. | None. |
| A value is NaN | Ignored with `push_warning`; previous value kept. | Fix the source in R2. |
| `level` outside `0`–`3` | Clamped with `push_warning`. | Check R2's tool data. |
| `set_session_active(true)` without contract | No session; explains that there is no project. | Send `set_contract` first. |
| Session open without zone | Enter does nothing until `set_zone`. | Send `set_zone`. |
| No answer to an attempt | Its mark stays pending until the next attempt or the end of the session. | Answer with `show_attempt_result`. |

## Pending decisions

| Topic | Owner | Provisional default |
|---|---|---|
| Approval of this version | R1 / R2 | Proposed. |
| Back-and-forth movement | R5 | On (proposed in the GDD). |
| Hit ramp: speed factor, speed floor, zone shrink factor and zone floor | R2 / R5 | The session owns the ramp; the screen only receives `set_crossing_seconds` and `set_zone`. The current defaults are `0.88`, `0.6` s, `0.95` and `0.08`, `# PROVISIONAL (R2/R5)`. |
| Position of the zone | R5 / R2 | `0.5` until R2 sends one. |
| How much a hit narrows and a miss widens the zone, its limits, and the work of a hit at each width | R2 / R5 | Not decided by the screen. The playground stub simulates hit ×0.85 (min 8 %, #117), miss ×1.2 (max 40 %) and work per hit × (20 % / width), all `# PROVISIONAL (R2/R5)`. |
| Elucubration: every press a hit, and whether the zone changes while it lasts | R2 / R5 | The screen only paints it. The stub counts every press as a hit and freezes the width. R2 resolves one hit per crossing (BAL-D1). |
| Session during the pause of the phone or other overlays | R1 | Hiding the screen stops the indicator. |
| Screen size | R5 / R3 | 1600 × 1000 px (16:10). |
| Final palette of the four tool styles | R5 | Short theme palette plus the sober level backgrounds of GDD table 10 (`tool_styles.gd`), after the team comment of 2/12. Only the exact tones are provisional. |
| Terminal font of level II | R5 | Monospaced **system** font (Consolas, DejaVu Sans Mono…); nothing is shipped. Falls back to the default font if none is installed. |
| Text of the badge | R5 | "AI-Powered", as written in VIB-020 (diegetic parody, not translated). |

## Acceptance tests

`game/presentation/computer/tests/test_computer_screen.gd`.

- [x] **Normal case:** the indicator crosses in 2 s and reverses at each end; the position is the same for 60 fps, 7 ms, 2.5 s, 4.1 s, uneven and single deltas.
- [x] **Normal case:** Enter at 0.5 s emits `attempt_requested(0.25)` and changes neither progress nor quality; `show_attempt_result` paints what it receives and emits one cue.
- [x] **Edge case:** holding Enter 10 s emits 1 attempt (key repeat is ignored); hammering it emits one attempt per press with no bank; a 7 s hitch does not bank attempts.
- [x] **Edge case:** no contract, no zone, closed session, 04:00 block or hidden screen emit no attempts.
- [x] **Module can be reused without the main scene:** `computer_screen.tscn` and `computer_playground.tscn` open with `--headless --quit-after 60` without errors; 20 attempts against the stub give 20 matching results.
- [x] **Tool styles (#141):** four styles told apart by background (I light, II dark, III and IV soft purple gradients, hue and saturation checked), font, badge, sparkles and corners, every color of the interface from the theme palette or `ToolStyles.SURFACES` (checked on every painted node and on the hit and miss flash); same nodes, texts, frame and session after each change; zone one flat `Palette.BUTTON` green at every level (no hatch, gradient or shader, same color over time and while sliding); contrast of the bar and of the dashboard texts measured per level; the playground selector I-IV keeps the same `SubViewport` texture.
- [x] **Zone resize and elucubration (#141 review):** the painted width slides from the old to the new width around a fixed center and ends exactly on it; the label reads the new width at once; `reduce_motion`, hidden screen and the first zone jump; elucubration swells the zone into the HUD rumination bar over the whole bar (no edges), with its label, at the four levels (contrast printed), Enter still only emits the position; the playground stub narrows on hits, widens on misses, gives less work when wide, and its switch turns elucubration on.
- [ ] **Compatible with current consumers:** R1 drives the screen only with the methods and signals above (#110); R3 renders it in a `SubViewport` (#20).

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; composition consumer | Pending PR review |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Owner of the attempt result, zone, progress and quality | Pending PR review |
| R5 (Design / QA) | `@altamayo02` | Validates provisional values | Pending PR review |
| R4 (UI) | `@GuzGuz0208` | Author and implementer (#134) | Proposed by author |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-17 | Initial proposal (#12). | _this PR_ | Pending R1, R2, R5 |
| 2026-12-01 | Timing bar of the GDD 1.1.0 (#134). Added `attempt_requested`, `feedback_cue_requested`, `set_zone`, `set_zone_center`, `set_session_active`, `set_progress_blocked`, `show_attempt_result`, `set_quality`. Removed the prompt input (`prompt_submitted`, `set_prompt_*`) and delivery (`delivery_requested`, `set_delivery_available`), which moves to the phone (#135). | _this PR_ | Pending R1, R2, R5 |
| 2026-12-01 | Four tool styles (#141): `set_tool_level` repaints in place and keeps the session; tool icon, terminal font, gradients and badge; timing bar palette per level with a hatched zone. No signature changed. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-01 | Zone resize and elucubration (#141 review): added `set_elucubration_active`, `is_elucubration_active` and `zone_resize_seconds`; `set_zone` now slides the painted width (the received one is used at once). No signature changed. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-02 | Flat green zone (#141, team comment): the zone is one flat `Palette.BUTTON` at the four levels, without hatch. `%TimingBar.get_zone_hatch()` returns stripes only under elucubration, which keeps its violet hatch. No signal or method of the screen changed. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-02 | Short palette (#141, team comment): the computer interface and the four dashboards use only the theme palette, without colored accents; level backgrounds of GDD table 10 kept but sober (I light, II dark, III and IV soft purple gradients); one identity per tool that is not a color; one timing bar style for all levels (`ToolStyles.TIMING`); hit in the action green, miss in text color. No signal or method of the screen changed. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-08 | State modifiers ([19_state_modifiers.md](../design/requirements/19_state_modifiers.md)): added `set_decoy_zone` and `get_decoy_zone` (`%TimingBar.set_decoy`, `get_decoy`, `get_decoy_alpha`, `decoy_flicker`); the zone center now moves after every hit. No existing signature changed. | _this PR_ | Pending R1, R2, R4, R5 |
| 2026-12-13 | T-401 (BAL-D1): `attempt_requested` gained `crossing_index: int`; added `discard_pending_attempt()`. Listeners of the old one-argument signal must accept the second argument. | _this PR_ | Pending R1, R2, R5 |
| 2026-12-13 | T-545 (ART-002): a 2D hand beside ENTER presses on every attempt; added the read-only `is_hand_pressing()` and `get_hand_press_count()`. No signal or method changed. | _this PR_ | Pending R1, R4, R5 |
| 2026-12-14 | T-524 (VIB-001, OQ-20): added multi-project picker API (`set_project_choices`, `get_project_choices`, `is_project_picker_visible`, `project_selected`) for stations with more than one active or late workable project. No existing signature changed. | _this PR_ | Pending R1, R4, R5 |
