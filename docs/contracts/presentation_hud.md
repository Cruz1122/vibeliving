# Module contract: presentation_hud

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/hud/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (`AppRoot.mount_hud` / `bind_vitals_to_hud`, #78). State source: R2 (`@joseDanielRestrepoOrozco`) vitals module (#35 / #36), always through R1.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("always-readable four-bar HUD"; "At 100% stress, the display gains a red tint")**
- Issue: [#9](https://github.com/Cruz1122/vibeliving/issues/9) (`R4-05`). Implementation: [#10](https://github.com/Cruz1122/vibeliving/issues/10) (`R4-06`). Balance, clock and quick access: [#136](https://github.com/Cruz1122/vibeliving/issues/136) (`R4-28`).

## Single responsibility

The HUD **displays** the four well-being bars (dopamine, sleep, stress, rumination/elucubration) as a percentage and applies the red full-screen tint when stress is at its maximum. It also shows the balance, the day and hour, the notice of the 04:00 limit, and the five-slot quick access (#136). It is **read-only**: it never computes, stores authoritatively, or changes any of these values.

**Out of scope:**
- Using the selected object (right click, CTL-006), the sixth furniture slot (OQ-44), and the owned or missing state of the vaper.
- The Enterprise deadline. The GDD (4.3) says it is never shown, so the HUD has no method for it.
- Bar formulas, rates, initial values, and effects (R2 domain, R5 balance data).
- The interaction prompt (`interactable_focused` / `interactable_unfocused` from `world_interaction.md`), which will get its own section or contract once #44 lands.
- Attributes (vibecoding, sawing, tunnel focus, stamina, vices). They are not shown in the always-visible HUD.

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/hud/hud.tscn` |
| Root node type | `Control` (full-rect anchors), mounted by R1 inside `PresentationMount` (`CanvasLayer`) |
| Dependencies required to open | None (opens standalone, with every bar at `0.0`) |

### Public methods (root node)

| Method signature | Caller | Description |
|---|---|---|
| `set_bar_value(bar_id: StringName, value: float) -> void` | R1 (`AppRoot`), R4 playgrounds/tests | Shows `value` for `bar_id`. `value` is normalized `0.0`–`1.0` and **display-only**. The bar animates from the shown value to the new one. |
| `get_bar_value(bar_id: StringName) -> float` | Tests, R1 diagnostics | Returns the last **target** value accepted for `bar_id` (already clamped), not the animated value. Unknown ids return `0.0`. |
| `is_stress_tint_active() -> bool` | Tests | `true` while the red tint is shown. |
| `set_balance(balance: int) -> void` | R1, from `EconomyState.balance_changed` (#115) | Shows the balance in lucas, with thousands grouped by a dot. A negative balance carries a minus sign (`−`, U+2212): a new game sends `-80` and the HUD shows `−80 lucas`. Until the first call it shows `-- lucas`. |
| `get_balance() -> int` | Tests | Last balance received; `0` before the first one. |
| `set_day(day: int) -> void` | R1, from `GameClock` (`core_clock.md`, #109) | Shows `Día 04`. Days start at `1`. |
| `get_day() -> int` | Tests | Last day received; `0` before the first one. |
| `set_time(hour: int, minute: int = 0) -> void` | R1, from `GameClock` | Shows `13:20`. `hour_changed` can connect to it directly. Calling it every frame with `get_minute()` is allowed. |
| `set_day_locked(locked: bool) -> void` | R1, from `GameClock` | Shows or hides the notice of the 04:00 limit. The HUD never infers it from the hour. |
| `is_lock_notice_visible() -> bool`, `get_lock_notice_text() -> String` | Tests | State and text of the notice. |
| `set_quick_slot_count(slot_id: StringName, count: int) -> void` | R1, from the inventory state | Shows the units left of a consumable (`x3`). Starts at `x0`. The HUD applies no maximum; the 9 units of OQ-44 belong to the domain. |
| `get_quick_slot_count(slot_id: StringName) -> int` | Tests | Last count received. |
| `set_selected_quick_slot(slot_id: StringName) -> void` | R1 | Marks the selected slot. `&""` marks none, which is the initial state. |
| `get_selected_quick_slot() -> StringName` | Tests, R1 diagnostics | Slot shown as selected, or `&""`. |
| `get_quick_slot_ids() -> Array[StringName]` | Tests | The five slot ids, in key order. |
| `set_quick_access_visible(shown: bool) -> void`, `is_quick_access_visible() -> bool` | R1 | Shows or hides the quick access. While hidden it also ignores the wheel and the keys. |
| `set_quick_access_input_enabled(enabled: bool) -> void` | R1 | Gives the wheel and the keys 1 to 5 to another context while the slots stay visible (CTL-009, CTL-011). |

### Bar identifiers (canonical)

| `bar_id` | GCD name (ES) | Notes |
|---|---|---|
| `&"dopamine"` | Dopamina | |
| `&"sleep"` | Sueño | |
| `&"stress"` | Estrés | Drives the red tint. |
| `&"rumination"` | Elucubración | English id matches the GCD translation used in `docs/sources/` and #78. |

These ids must be **identical** in the vitals contract (#35). If R2 changes them, this contract and #78 change in the same review round.

### Quick access slot identifiers (canonical)

| Key | `slot_id` | Name (ES) | Shows units |
|---|---|---|---|
| 1 | `&"phone"` | Celular | No |
| 2 | `&"vaper"` | Vaper | No |
| 3 | `&"papas"` | Papas | Yes |
| 4 | `&"speedmin"` | Speedmin | Yes |
| 5 | `&"human"` | Human | Yes |

The three consumable ids match the shop item ids of R5 (#146).

### Configuration (display only)

All look-and-feel parameters live in one module-private `Resource`: `HudStyle` (`game/presentation/hud/scripts/hud_style.gd`, default instance `hud_style_default.tres`), assigned to the HUD root's `@export var style`. R1 may assign another `HudStyle` (for example a reduced-motion preset), but nothing outside presentation needs to know its fields.

| Field (in `HudStyle`) | Default | Status |
|---|---|---|
| `stress_tint_threshold` | `1.0` | From the GCD ("at 100% stress"). R5 validates whether "100%" means `>= 1.0` exactly. |
| `transition_duration` | `0.25` s | `# PROVISIONAL (R5: bar animation duration)` |
| `stress_tint_color`, `stress_tint_base_alpha`, `stress_tint_edge_alpha` | `#F03A3A`, `0.22`, `0.6` | `# PROVISIONAL (R5: tint intensity)`; red cast plus a stronger glow at the edges (GCD mockup) |
| `stress_pulse_*` | starts at `0.5`, 0.8–3 beats/s | `# PROVISIONAL (R5: stress pulse)` |
| `stress_edge_start`, `stress_edge_fade_speed` | `0.4`, `2.0`/s | `# PROVISIONAL (R5: stress edge glow)` |
| `liquid_wave_px`, `liquid_wave_speed`, `liquid_slosh_px` | `5` px, `1.0`, `6` px | `# PROVISIONAL (R5: liquid rumination bar)` |
| `rumination_sparkle_threshold`, `rumination_sparkle_amount`, `rumination_sparkle_lifetime`, `rumination_sparkle_colors` | `1.0`, `90`, `5` s, lavender / pink / gold / aqua | `# PROVISIONAL (R5: rumination sparkles)` |
| `rainbow_*` | cool iridescent colors, motion from `0.0` | `# PROVISIONAL (R5: dopamine iridescence)` |
| `dopamine_screen_start`, `dopamine_aura_*`, `dopamine_saturation_boost`, `dopamine_chromatic_px`, `dopamine_wave_*`, `dopamine_breath_period` | `0.7`, alpha `0.7`, `+0.45`, `4` px, `5` s | `# PROVISIONAL (R5: dopamine screen effect)` |
| `sleep_effect_start`, `sleep_tint_*`, `sleep_eyelid_max`, `sleep_blink_period` | `0.6`, dark blue, `0.85`, `4` s | `# PROVISIONAL (R5: sleep effect)` |
| `debt_color` | `#FFA394` | `# PROVISIONAL (R5: debt color)`; it only reinforces the sign |
| `lock_notice_title`, `lock_notice_body` | `Son las {time}: se acabó el día`, `El reloj se detuvo. Duerme para continuar.` | `# PROVISIONAL (R5: notice texts)`; `{time}` is the hour received |
| `lock_notice_fade` | `0.25` s | `# PROVISIONAL (R5: notice animation)`; `reduce_motion` skips it |
| `reduce_motion` | `false` | Turns off all movement (including the sparkles; the liquid surface stays still); tints stay so the information is still shown. |

## Outputs, events, and signals

| Signal | Emission condition |
|---|---|
| `quick_slot_select_requested(slot_id: StringName)` | The player turned the wheel or pressed a key from 1 to 5, and the slot is not the selected one. It is only an intent. |

The HUD does not select the slot by itself: the owner of the selection answers with `set_selected_quick_slot(slot_id)`. Wheel down asks for the next slot and wheel up for the previous one, wrapping at the ends (`# PROVISIONAL (R5: wheel wrap)`). Nothing in the game may depend on the HUD to know a value.

The raw wheel and key events are read in one replaceable node, `QuickAccess/Input`, through `_unhandled_input`. `# PROVISIONAL (R1: input actions)`: `project.godot` has no action for them yet. R1 can turn it off with `set_quick_access_input_enabled(false)` and drive the selection itself.

## Screen layout

- The bars keep their place. The day, hour and balance sit below them (figure 12 of the GDD).
- The notice of the 04:00 limit is at the top center and does not touch the bars.
- The quick access is at the bottom center. **It lies inside the bottom 26.7 % of the screen that the El Aserrador strip uses in meetings**, so R1 calls `set_quick_access_visible(false)` when a meeting starts and `true` when it ends. Nothing else of the HUD enters that strip.
- Every HUD control ignores the mouse.

## Contexts (GDD 3.5)

The wheel and the keys belong to the active context. When the phone, a menu or another screen opens, R1 calls `set_quick_access_input_enabled(false)`, and `true` when it closes. Events already handled by another control (for example a digit typed in a text field) and events while the tree is paused never reach the quick access.

## Red tint rule

1. The tint is **shown** when the accepted stress value is `>= stress_tint_threshold` (default `1.0` = 100 %).
2. The tint is **removed** as soon as an accepted stress value is `< stress_tint_threshold`.
3. The rule uses the **target** value, not the animated one, so the tint toggles exactly when the value arrives.
4. No hysteresis, fade timing, or gameplay effect is implied. If R5 wants a different threshold (for example, values shown as 100 % after rounding), it changes `stress_tint_threshold` or this rule through a contract change.

## Visual feedback rules (display only)

These effects only change how the received values look. They never feed back into gameplay.

- **Dopamine:** the cool iridescent fill moves and glows more as the value rises. Above `dopamine_screen_start`, a full-screen "mystical lucidity" effect fades in: an iridescent aurora flowing around the screen border, extra saturation of the world behind the HUD, a soft chromatic aberration toward the edges, soft blurred waves of light rolling around the screen border (faster at higher dopamine), and a slow breathing pulse. The effect reads the screen behind the HUD (`hint_screen_texture`), so R1 must mount the HUD above the 3D world (already the case with `PresentationMount`).
- **Stress:** the bar throbs from `stress_pulse_start` and beats faster and harder toward 100 %. From `stress_edge_start` a red glow creeps in from the screen edges, wider, stronger and throbbing faster as stress rises. It is **not** the red tint: the tint rule above (full red cast at the threshold) is unchanged, and `is_stress_tint_active()` still reports only the tint.
- **Rumination:** the bar fills left to right like the others, but as a liquid: its leading edge is a moving, wavy surface (with foam, soft inner light and bubbles) that sloshes when the value changes. When the accepted value reaches `rumination_sparkle_threshold` (100 %), a single burst of ethereal sparkles appears over the screen. It appears again only after a value below the threshold is received and the threshold is reached again. Display only; nothing in the game depends on it.
- **Sleep:** above `sleep_effect_start`, the screen fades toward dark blue (same edge shape as the stress tint) and eyelids slowly close from the top and bottom. **This assumes that a higher `sleep` value means a sleepier character. R2 and R5 must confirm that direction in #35 / R5-03.**

## Invariants

1. Every displayed value is within `[0.0, 1.0]`. The percentage label shows `round(value * 100)` followed by `%`.
2. The HUD never owns state. R2 (vitals) is the single source of truth. The HUD only keeps the last value received, for display.
3. The scene opens and runs without `gameplay/`, `world/`, `content/`, or `main.tscn`.
4. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.

## Allowed dependencies

- `res://game/presentation/...` (own scenes, scripts, theme) and Godot built-ins.
- `res://game/core/...` only if a future approved schema needs it (none today).
- Test/playground helpers in `game/presentation/_stubs/` may be used by playgrounds and tests, **never** by `hud.tscn`.

## Lifecycle

1. **Creation:** R1 instantiates `hud.tscn` (via `@export var hud_scene`) and calls `mount_hud(hud)`. Every bar starts at `0.0` with no tint.
2. **Configuration / injection:** R1 performs the initial sync by calling `set_bar_value` once per canonical id, then connects the vitals change signal (`bar_changed` / `vital_changed`) so that it forwards to `set_bar_value` (`bind_vitals_to_hud`, #78).
3. **Use:** each call updates the target value, starts or retargets the animation, and re-evaluates the tint rule.
   For #136, R1 also sends `set_balance`, `set_day`, `set_time`, `set_selected_quick_slot` and the three counts once, and connects the sources:

   ```gdscript
   economy.balance_changed.connect(hud.set_balance)
   clock.hour_changed.connect(hud.set_time)
   clock.day_locked.connect(hud.set_day_locked.bind(true))
   # Waking up emits no hour_changed, so the hour and the lock are read again here.
   clock.day_changed.connect(func(day: int) -> void:
       hud.set_day(day)
       hud.set_time(clock.get_hour(), clock.get_minute())
       hud.set_day_locked(clock.is_locked()))
   hud.quick_slot_select_requested.connect(selection_owner.select)   # answers with set_selected_quick_slot
   ```
4. **Release:** freeing the HUD stops its tweens. It holds no connections to other modules (R1 owns them and disconnects them in `unbind_vitals_from_hud`).
5. **Reset:** none needed. A new game re-syncs values through step 2.

## Errors and failures

| Failure condition | HUD behavior | Consumer response |
|---|---|---|
| `value` outside `[0.0, 1.0]` | Clamped silently, then shown. No error. | None. R1 already clamps (#78). This is a second safety net. |
| `value` is NaN | Ignored. `push_warning` is called and the previous value is kept. | Fix the source in R2. |
| Unknown `bar_id` | Ignored. `push_warning` is called and no bar changes. | Check that the ids match this contract and #35. |
| `set_time` outside 00:00-23:59, `set_day` below 1 | Ignored. `push_warning` is called and the previous value is kept. | Fix the source. |
| Negative count | Shown as `x0`. | Fix the source. |
| Unknown `slot_id` | Ignored. `push_warning` is called and nothing changes. | Check that the ids match this contract. |
| Called before the node is in the tree | Value stored; shown when `_ready` runs. | None. |

## Acceptance tests

- [ ] **Normal case:** `set_bar_value(&"dopamine", 0.42)` → the dopamine bar animates to 42 % and the label reads `42%`.
- [ ] **Edge case:** `set_bar_value(&"stress", 1.0)` shows the tint; `set_bar_value(&"stress", 0.99)` removes it. Values `1.7` / `-3.0` show `100%` / `0%`. An unknown id or NaN only produces a warning.
- [ ] **Module can be reused without the main scene:** `hud.tscn` and `hud_playground.tscn` open with `--headless --quit-after 60` without errors.
- [ ] **Compatible with current consumers:** `AppRoot.bind_vitals_to_hud` (#78) finds `set_bar_value(bar_id, value)` and drives the HUD with the canonical ids.

- [ ] **Status (#136):** `set_balance(-80)` reads `−80 lucas`; `hour_changed` moves the hour; a day change shows the new day; `set_day_locked(true)` shows the notice and `false` removes it.
- [ ] **Quick access (#136):** the wheel and the keys 1 to 5 emit `quick_slot_select_requested`; the selection only changes with `set_selected_quick_slot`; hidden or with its input disabled it emits nothing.

Both are covered by `game/presentation/hud/tests/test_hud_status.gd`.

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; composition consumer (#78) | Pending PR review |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Owner of the state; confirms ids and normalized range in #35 | Pending PR review |
| R5 (Design / QA) | `@altamayo02` | Validates the tint rule and provisional display parameters | Pending PR review |
| R4 (UI) | `@GuzGuz0208` | Author and implementer (#10) | Proposed by author |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-16 | Initial proposal (#9). | #82 | Pending R1, R2, R5 |
| 2026-11-17 | Added the dopamine full-screen effect. | #82 | Pending R1, R2, R5 |
| 2026-11-17 | Config moved to the `HudStyle` resource; added display-only feedback rules (dopamine iridescence, stress pulse, sleep vignette and eyelids). | #82 | Pending R1, R2, R5 |
| 2026-11-17 | Added the progressive stress edge glow, the liquid rumination bar and the one-shot rumination sparkles (display only; tint rule unchanged). | #92 | Pending R1, R5 |
| 2026-12-01 | Added the balance, the day and hour, the 04:00 notice and the quick access with its first intent signal (#136). No existing method changed. | Closes #136 | Pending R1, R2, R5 |
