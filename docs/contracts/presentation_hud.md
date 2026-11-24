# Module contract: presentation_hud

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/hud/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (`AppRoot.mount_hud` / `bind_vitals_to_hud`, #78). State source: R2 (`@joseDanielRestrepoOrozco`) vitals module (#35 / #36), always through R1.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("always-readable four-bar HUD"; "At 100% stress, the display gains a red tint")**
- Issue: [#9](https://github.com/Cruz1122/vibeliving/issues/9) (`R4-05`). Implementation: [#10](https://github.com/Cruz1122/vibeliving/issues/10) (`R4-06`).

## Single responsibility

The HUD **displays** the four well-being bars (dopamine, sleep, stress, rumination/elucubration) as a percentage and applies the red full-screen tint when stress is at its maximum. It is **read-only**: it never computes, stores authoritatively, or changes bar values.

**Out of scope:**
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

### Bar identifiers (canonical)

| `bar_id` | GCD name (ES) | Notes |
|---|---|---|
| `&"dopamine"` | Dopamina | |
| `&"sleep"` | Sueño | |
| `&"stress"` | Estrés | Drives the red tint. |
| `&"rumination"` | Elucubración | English id matches the GCD translation used in `docs/sources/` and #78. |

These ids must be **identical** in the vitals contract (#35). If R2 changes them, this contract and #78 change in the same review round.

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
| `reduce_motion` | `false` | Turns off all movement (including the sparkles; the liquid surface stays still); tints stay so the information is still shown. |

## Outputs, events, and signals

**None.** The HUD emits no intents and no signals. Nothing in the game may depend on the HUD to know a bar's value.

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
4. **Release:** freeing the HUD stops its tweens. It holds no connections to other modules (R1 owns them and disconnects them in `unbind_vitals_from_hud`).
5. **Reset:** none needed. A new game re-syncs values through step 2.

## Errors and failures

| Failure condition | HUD behavior | Consumer response |
|---|---|---|
| `value` outside `[0.0, 1.0]` | Clamped silently, then shown. No error. | None. R1 already clamps (#78). This is a second safety net. |
| `value` is NaN | Ignored. `push_warning` is called and the previous value is kept. | Fix the source in R2. |
| Unknown `bar_id` | Ignored. `push_warning` is called and no bar changes. | Check that the ids match this contract and #35. |
| Called before the node is in the tree | Value stored; shown when `_ready` runs. | None. |

## Acceptance tests

- [ ] **Normal case:** `set_bar_value(&"dopamine", 0.42)` → the dopamine bar animates to 42 % and the label reads `42%`.
- [ ] **Edge case:** `set_bar_value(&"stress", 1.0)` shows the tint; `set_bar_value(&"stress", 0.99)` removes it. Values `1.7` / `-3.0` show `100%` / `0%`. An unknown id or NaN only produces a warning.
- [ ] **Module can be reused without the main scene:** `hud.tscn` and `hud_playground.tscn` open with `--headless --quit-after 60` without errors.
- [ ] **Compatible with current consumers:** `AppRoot.bind_vitals_to_hud` (#78) finds `set_bar_value(bar_id, value)` and drives the HUD with the canonical ids.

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
