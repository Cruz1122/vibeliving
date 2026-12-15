# Module contract: presentation_hud

- Status: **accepted**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/hud/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (`AppRoot.mount_hud` / `bind_vitals_to_hud`, #78). State source: R2 (`@joseDanielRestrepoOrozco`) vitals module (#35 / #36), always through R1.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("always-readable four-bar HUD"; its red tint at 100 % stress is kept: user decision of 2/12)**
- Issue: [#9](https://github.com/Cruz1122/vibeliving/issues/9) (`R4-05`). Implementation: [#10](https://github.com/Cruz1122/vibeliving/issues/10) (`R4-06`). Balance, clock and quick access: [#136](https://github.com/Cruz1122/vibeliving/issues/136) (`R4-28`). Screen effects by well-being: [#179](https://github.com/Cruz1122/vibeliving/issues/179) (`R4-39`).

## Single responsibility

The HUD **displays** the four well-being bars (dopamine, sleep, stress, rumination/elucubration) as compact bars with a reactive icon. Since 12/12 the name and percentage are not on screen by default; since UIX-010 / UX-D7 each bar shows them for 4 s after its value moved by 10 points or more, while the inventory is open, and always when «Mostrar valores de barras» is on. Sleep and stress also show a «!» on the bar above the alert threshold, so the danger does not depend on colour. It also shows the hour, the balance, the notice of the 04:00 limit, and the four-slot quick access (#136), whose slots can show a spinning 3D model. It can be scaled for the interface size option. It is **read-only**: it never computes, stores authoritatively, or changes any of these values.

> **Team decisions of 1/12 (R5 must record them against the GDD).** They change the HUD described by the GCD and GDD 1.1.0 and win where they clash:
> 1. Bar effects: the dopamine effect grows with the value; the rumination effect (motion, glow, sparkles) appears **only at 100 %** and lasts a while; sleep and stress keep **their effects of before 1/12, growing with the value** (user decision of 2/12, which replaces the «no effect» decision of 1/12). Their icons keep their first colors (sleep blue, stress orange), no badge (user decisions of 2/12).
> 2. Only the hour is shown, not the day (GDD figure 12 shows `Día 04 · 13:20`); the day stays on the phone.
> 3. The balance leaves the clock row and gets its own indicator in the top right corner (a glass hexagon with a banknote icon, like a quick access slot).
> 4. The HUD can be scaled (`set_ui_scale`), because at full size it was too invasive.
> 5. Quick access slots show a 3D model when one is given (R3 provides the models) and nothing when empty: there is no 2D icon. Only the selected slot turns its model.
>
> **Pending for R2 and R5:** whether rumination can be full while stress or sleep are high is a rule of the vitals domain (R2). The HUD does not enforce it: it paints whatever values it receives, all four at 100 % included.

**Out of scope:**
- Using the selected object (right click, CTL-006), the sixth furniture slot (OQ-44), and the owned or missing state of the vaper.
- The Enterprise deadline. The GDD (4.3) says it is never shown, so the HUD has no method for it.
- Bar formulas, rates, initial values, and effects (R2 domain, R5 balance data).
- The layout and behaviour of the center interaction prompt (`interactable_focused` / `interactable_unfocused` from `world_interaction.md`); the reticle only reads the same focus text and does not own the prompt.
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
| `set_bar_debuff(bar_id: StringName, active: bool, strength: float = 1.0) -> void` | R1, from the modifiers of R2 (12/12) | Shows that a negative modifier acts on `bar_id`: dark diagonal stripes and light chevrons flowing **backwards** (right to left) over the fill, a red-purple pulse (`#E33D85`) on the bar border, and a small down-arrow badge on the stat icon. `strength` (0-1) scales the look; it fades in and out in 0.35 s (instant with `reduce_motion`, which also freezes the stripes). Display only: the HUD never infers a debuff. Unknown ids warn. Can be called before `_ready`. |
| `is_bar_debuffed(bar_id: StringName) -> bool` | Tests, R1 diagnostics | `true` while `bar_id` shows a debuff. |
| `set_bar_capacity(bar_id: StringName, capacity: float) -> void` / `get_bar_capacity(bar_id: StringName) -> float` | R1 (`AppRoot`), from `VitalsState` | Limits `bar_id` to `capacity` (`0.0`–`1.0`, `1.0` = no limit): the end of the bar past it becomes a red-purple glass segment that slides to the new limit with a flash (a jump with `reduce_motion`), and the icon shows a padlock. A debuff drains a bar and a capacity caps it; both can be on together. `NaN` is ignored, unknown ids warn, and it can be called before `_ready`. The getter returns the capacity shown (`1.0` for unknown ids). Display only. |
| `is_stress_tint_active() -> bool` | Tests | `true` at full stress (`stress_tint_threshold`, 100 %): red tint and red bar (user decision of 2/12). |
| `get_stress_edge_strength() -> float` / `get_sleep_effect_strength() -> float` | Tests | Current strength (0-1) of the stress edge glow and of the sleep screen effect. |
| `get_stress_edge_pulse_hz() -> float` | Tests | Beats per second of the full-screen red edge pulse right now; `0` at rest or with `reduce_motion`; never above 2 (A12-012). |
| `get_sleep_extreme_strength() -> float` | Tests (#179) | Current strength (0-1) of the extreme sleep extra (from `sleep_extreme_start`). |
| `set_psychosis_active(active: bool) -> void`, `is_psychosis_active() -> bool` | R1, from `WellbeingCycle.psychosis_started` / `psychosis_ended` (state modifiers §5) | While `true` the eyelids lift (at `sleep_fade_speed`) and stay open, the doze included; the sleep tint, the extreme vignette and the doze timer stay. The HUD never infers psychosis from the bars, because the domain owns the trigger. `false` at start. |
| `is_stress_zone_marked() -> bool` | Tests (#179) | `true` while stress is at or above `stress_zone_penalty_start`. The stress bar draws a thin tick at that value (faint below it, lit from it) and the tick flashes each time stress climbs to a higher zone step (70 % and 90 %); with `reduce_motion` it stays lit and still (T-527). |
| `set_reduce_motion(reduced: bool) -> void`, `is_reduce_motion() -> bool` | R1, from the «Reducir efectos visuales» option | Turns the HUD effects, the item wheel and the quick access to still versions. The first change gives the HUD a private copy of the shared default `HudStyle`, so the `.tres` is never edited (T-312). |
| `get_dopamine_full_flash() -> float` / `get_dopamine_full_count() -> int` | Tests (#179) | Current strength (0-1) of the brief flash at 100 % dopamine, and how many times dopamine reached 100 % (once per reach). |
| `set_bar_labels_mode(mode: Hud.BarLabelsMode) -> void` / `get_bar_labels_mode()` | R1, from the `bar_values` preference (`Hud.BarLabelsMode.ALWAYS` when on, `ON_CHANGE` otherwise) | Chooses when the bars show their name and percentage. `ON_CHANGE` (default): for `bar_labels_seconds` after a bar moved `bar_labels_change` since the labels last showed (small steps add up). `ALWAYS`: shown all the time. Display only. |
| `set_bar_labels_held(held: bool) -> void` | R1, while the inventory is open | Keeps every bar's labels on while `held`; the timer takes over again when it turns off. |
| `get_notice_placement_count() -> int` | Tests | How many times the notices were laid out. The layout runs at most once per frame, however many groups resize (A12-016). |
| `set_ui_scale(ui_scale: float) -> void` | R1, from the interface size option of the menus | Scales the HUD. Each group grows or shrinks from its own corner (bars and hour top left, balance top right, notice top center, quick access bottom center). Clamped to `ui_scale_min`-`ui_scale_max`; NaN is ignored with a warning. Can be called before `_ready`. The quick slot name, count and number texts never fall under 14 px on screen: below that the font grows inside the fixed slot (T-312). The first stress value after the HUD is ready (a loaded save) seeds the stress zone mark without flashing it. |
| `get_ui_scale() -> float` | Tests, menus | Current scale; `1.0` at start. |
| `set_reticle_view_active(active: bool) -> void` | R1, on every `View` change | Shows the adaptive first-person reticle only while `View.WORLD` owns the mouse; every other view hides it and resets it to neutral, even when the HUD stays visible in the phone, computer or shop. Can be called before `_ready`. |
| `set_reticle_focus(prompt_text: String) -> void` | R1, from `FpsController.interactable_focused` | Expands the ring while a `WorldInteractable` is focused. The session's `InteractionPrompt` displays the sole hint below the ring. The HUD ignores focus text outside `View.WORLD`. |
| `clear_reticle_focus() -> void` | R1, from `FpsController.interactable_unfocused` | Returns the reticle to its neutral dot and faint ring. |
| `get_reticle() -> Control`, `is_reticle_visible() -> bool`, `get_reticle_focus_text() -> String` | Tests | Mounted reticle (or `null` before ready), whether the view allows it, and the last focus text received. |
| `set_balance(balance: int) -> void` | R1, from `EconomyState.balance_changed` (#115) | Shows the balance in lucas, with thousands grouped by a dot. A negative balance carries a minus sign (`−`, U+2212) and, beside the amount, a white down triangle and the word `deuda`, so the debt does not rest on colour (A12-014): a new game sends `-80` and the HUD shows `−80 lucas ▼ deuda`. Until the first call it shows `-- lucas`. |
| `get_balance() -> int` | Tests | Last balance received; `0` before the first one. |
| `set_day(day: int) -> void` | R1, from `GameClock` (`core_clock.md`, #109) | Stores the day. **It is not shown** (decision of 1/12: the day lives on the phone); the method stays so the wiring of step 3 does not change. Days start at `1`. |
| `get_day() -> int` | Tests | Last day received; `0` before the first one. |
| `set_time(hour: int, minute: int = 0) -> void` | R1, from `GameClock` | Shows `13:20`, alone in the clock pill below the bars. `hour_changed` can connect to it directly. Calling it every frame with `get_minute()` is allowed. When the time crosses `day_end_cue_hour` (03:00) on its way to the lock, an event notice says the time limit is near, once per night (UX-D3). The first time received (a load), a jump past 03:00 and a jump to the next morning are not a crossing. |
| `set_day_locked(locked: bool) -> void` | R1, from `GameClock` | Shows or hides the notice of the 04:00 limit. The HUD never infers it from the hour. |
| `is_lock_notice_visible() -> bool`, `get_lock_notice_text() -> String` | Tests | State and text of the notice. |
| `set_quick_slot_count(slot_id: StringName, count: int) -> void` | R1, from the inventory state | Shows the units left of a consumable (`x3`). Starts at `x0`. The HUD applies no maximum; the 9 units of OQ-44 belong to the domain. |
| `get_quick_slot_count(slot_id: StringName) -> int` | Tests | Last count received. |
| `set_selected_quick_slot(slot_id: StringName) -> void` | R1 | Marks the selected slot. `&""` marks none, which is the initial state. |
| `set_slot_preview(slot_id: StringName, model: Resource) -> void` | R1, with the models of R3 | Shows `model` spinning slowly in the slot. `model` is a `Mesh` or a `PackedScene` whose root is a `Node3D`; `null` leaves the slot empty (no 2D icon fallback). The model is centered and framed automatically at any scale or origin (its bounds are centered and scaled to the slot with a margin, so x10 models and tiny ones look the same size). It keeps its authored orientation; when the slot is configured with `stand_flat = true` (e.g. Papas), a flat bag is stood up so its printed face looks at the camera. The light shows the albedo as it is (linear tonemap, a front face gets about 1x its color, soft highlights, a rim light for dark models). Each slot with a model renders it in its own small `SubViewport` (`own_world_3d`, own camera and light, `quick_preview_resolution` px, drawn once when the model is set; only the selected slot turns, re-rendering at most 12 times per second and only while visible); slots without a model have no `SubViewport`. The number, the units, the name and the selection outline stay; the model is drawn inside the slot figure. |
| `has_slot_preview(slot_id: StringName) -> bool` | Tests | `true` while the slot shows a model. |
| `get_slot_preview(slot_id: StringName) -> Resource` | Tests | The `Mesh` or `PackedScene` shown in the slot, or `null` (empty slot or unknown id). |
| `configure_quick_slot(slot_id: StringName, title: String, show_count: bool = false, stand_flat: bool = false) -> void` | R1, when it wires the items | Sets the name under the slot, whether it shows the units of a consumable and whether a flat model (a bag) stands up facing the camera. Unknown ids are ignored. |
| `open_item_wheel(options: Array, current: StringName) -> void` | R1, while the wheel key is held | Opens the item wheel: a ring with one segment per variant the player owns. Each option is a `Dictionary` with `id`, `label` and `model` (`Mesh`, `PackedScene` or `null`); `current` starts pointed at. Display only. |
| `point_item_wheel(direction: Vector2) -> void` / `get_item_wheel_hovered() -> StringName` | R1 / Tests | Points the wheel from its center (`direction` of length `0`–`1`); the getter returns the id pointed at, or `&""` while closed. |
| `close_item_wheel() -> StringName` / `is_item_wheel_open() -> bool` | R1 | Closes the wheel and returns the id pointed at (`&""` if it was closed). |
| `set_timing_band_active(active: bool) -> void` | R1, while the computer shows the vibecoding timing bar | Keeps the band of the timing bar readable under the stress, sleep and dopamine overlays (`timing_band_*` in `HudStyle`). |
| `get_doze_progress() -> float` | Tests | Progress (`0.0`–`1.0`) of the doze at extreme sleep. |
| `set_quick_slot_color(slot_id: StringName, color: Color) -> void` | R1 (optional, 12/12) | Tints the glass figure of the slot with the item's colour. Without it the tint comes from the model's main material (albedo colour times its texture average, surfaces weighted by size and saturation, lifted to a minimum brightness), or stays neutral when the slot has no model. A transparent colour goes back to the automatic tint. Unknown ids warn. |
| `get_quick_slot_color(slot_id: StringName) -> Color` | Tests | Tint shown now; transparent for unknown ids. |
| `get_selected_quick_slot() -> StringName` | Tests, R1 diagnostics | Slot shown as selected, or `&""`. |
| `get_quick_slot_ids() -> Array[StringName]` | Tests | The four slot ids, in key order. |
| `set_quick_access_visible(shown: bool) -> void`, `is_quick_access_visible() -> bool` | R1 | Shows or hides the quick access. While hidden it also ignores the wheel and the keys. |
| `set_quick_access_input_enabled(enabled: bool) -> void` | R1 | Gives the wheel and the keys 1 to 4 to another context while the slots stay visible (CTL-009, CTL-011). |
| `set_panels_visible(shown: bool) -> void` | R1, on every `View` change | Hides or shows the panels (bars and hour, balance, quick access) while the sleep, stress and dopamine screen effects keep showing. R1 hides them around the held physical phone. A quick access hidden with `set_quick_access_visible(false)` stays hidden when the panels come back. |
| `restore_event(event_id: StringName, detail: String = "") -> void` | R1, when it replays the events that are running (load, remount) | Puts the event back under the clock with no notice (A12-010). |
| `show_event_started(event_id: StringName, detail: String = "") -> void` | R1, from the events of R2 (CON-026, OQ-13, #164) | Shows a notice at the top center for `event_notice_seconds` (title, a line and the domain's `detail`, for example who is absent) and a chip "<title> · en curso" under the clock until the end. Notices that arrive while another is on screen wait and show one after another in arrival order (A12-010). Ids: `ai_outage`, `employee_absence`, `requirements_change`, `connectivity` (proposal pending R2 in #164). An unknown id warns and shows "Suceso inesperado". The HUD decides no effect. |
| `show_event_ended(event_id: StringName) -> void` | R1 | Removes the chip and shows "Se acabó: <title>" for `event_end_seconds`. An event that is not going on only warns. |
| `get_active_events() -> Array[StringName]`, `get_event_chip_texts() -> PackedStringArray`, `is_event_notice_visible() -> bool`, `get_event_notice_text() -> String` | Tests | Events going on (start order), chip texts and notice state. |
| `show_employee_panel(employee_id: StringName, state: Dictionary) -> void` | R1, when the interact button (right click) is pressed on a hired employee (EMP-007, #189) | Opens the employee panel with the tabs Estado, Asignar tarea and Despedir, or refreshes it. A new call is the domain's answer and ends the "Enviando…" wait. `state`: `name`, `role`, `level`, `status` (the ids of the phone's team view plus `absent`), `bars` (`dopamine`, `sleep`, `stress`, `rumination`, 0-1, WEL-001), `experience` (worked hours, formatted as `"N h"` / `"N.N h"` against the 40 h bonus cap, EMP-011), `quality_effect` (int, last effect on quality, EMP-012), `salary` (lucas per day), `station_label`, `project_id`, `project_label`, `projects` (`[{id, label}]`, active projects). A missing value shows `—`. |
| `close_employee_panel() -> void` | R1 (for example after a firing) | Hides the panel without emitting anything. |
| `is_employee_panel_open() -> bool`, `get_employee_panel_id() -> StringName` | Tests, R1 | Panel state; `&""` when closed. |

### Bar identifiers (canonical)

| `bar_id` | GCD name (ES) | Notes |
|---|---|---|
| `&"dopamine"` | Dopamina | |
| `&"sleep"` | Sueño | |
| `&"stress"` | Estrés | The bar turns red at 100 %; the icon keeps its color. |
| `&"rumination"` | Elucubración | English id matches the GCD translation used in `docs/sources/` and #78. |

These ids must be **identical** in the vitals contract (#35). If R2 changes them, this contract and #78 change in the same review round.

### Quick access slot identifiers (canonical)

| Key | `slot_id` | Name (ES) | Shows units |
|---|---|---|---|
| 1 | `&"phone"` | Celular | No |
| 2 | `&"vaper"` | Vaper | No |
| 3 | `&"papas"` | Papas | Yes |
| 4 | `&"speedmin"` | Speedmin | Yes |

The three consumable ids match the shop item ids of R5 (#146).

### Configuration (display only)

All look-and-feel parameters live in one module-private `Resource`: `HudStyle` (`game/presentation/hud/scripts/hud_style.gd`, default instance `hud_style_default.tres`), assigned to the HUD root's `@export var style`. R1 may assign another `HudStyle` (for example a reduced-motion preset), but nothing outside presentation needs to know its fields.

| Field (in `HudStyle`) | Default | Status |
|---|---|---|
| `transition_duration` | `0.25` s | `# PROVISIONAL (R5: bar animation duration)` |
| `danger_alert_start` | `0.75` | `# PROVISIONAL (R5: danger level of sleep and stress)`; from it sleep and stress show a «!» at the right end of their bar (UIX-010); bars and icons keep their colors and shapes |
| `bar_labels_seconds`, `bar_labels_change`, `bar_labels_font_size` | `4.0` s, `0.10`, `16` | `# PROVISIONAL (R5: label timing)`; UX-D7: how long the name and percentage stay after a change of that size |
| `ui_scale_min`, `ui_scale_max` | `0.8`, `1.25` | `# PROVISIONAL (R5: HUD scale range)` |
| `quick_preview_resolution`, `quick_preview_spin_speed` | `96` px, `0.6` rad/s | `# PROVISIONAL (R5: preview resolution and spin)` |
| `rumination_full_glow`, `rumination_shine_speed` | `0.45`, `1.0` | `# PROVISIONAL (R5: rumination at 100 %)` |
| `rumination_sparkle_amount`, `rumination_sparkle_lifetime`, `rumination_sparkle_alpha`, `rumination_sparkle_scale_*`, `rumination_sparkle_colors` | `50`, `5` s, `0.7`, `0.4`-`1.0`, lavender / pink / gold / aqua | `# PROVISIONAL (R5: rumination sparkles)` |
| `rainbow_*` | cool iridescent colors, motion from `0.0` | `# PROVISIONAL (R5: dopamine iridescence)` |
| `dopamine_screen_start`, `dopamine_aura_*`, `dopamine_wave_*`, `dopamine_breath_period`, `dopamine_fade_speed` | `0.0` (grows with the value), alpha `0.7`, `5` s, `1.0`/s | `# PROVISIONAL (R5: dopamine border glow; the world Environment owns saturation)` |
| `sleep_extreme_start`, `sleep_extreme_edge_boost`, `sleep_extreme_slowdown` | `0.9`, `+0.3`, `+50 %` | `# PROVISIONAL (R5/R2: fictional psychosis at sleep 90, #179)` |
| `dopamine_full_flash_seconds`, `dopamine_full_flash_boost` | `1.2` s, `+60 %` | `# PROVISIONAL (R5: dopamine at 100 %, #179)` |
| `stress_zone_penalty_start`, `stress_zone_tick_dim_alpha`, `stress_zone_tick_lit_alpha` | `0.7`, `0.35`, `0.95` | `# PROVISIONAL (R2 #122: stress from which the vibecoding zone shrinks; R5)` |
| `timing_band_top`, `timing_band_bottom`, `timing_band_max_alpha` | `0.72`, `0.94`, `0.45` | `# PROVISIONAL (R4/R1: band of the vibecoding timing bar, #179)`; see the visual rules |
| `debt_color` | `TEXT_MUTED` (`#CAC3D9`) | `# PROVISIONAL (R5: debt color)`; it only reinforces the sign (shared palette of 2/12: no red) |
| `lock_notice_title`, `lock_notice_body` | `Son las {time}: se acabó el día`, `Puedes seguir trabajando, pero el reloj no avanza. Duerme en tu cama con {key} para empezar otro día.` | `# PROVISIONAL (R5: notice texts)`; `{time}` is the hour received; the body says to sleep in the bed with `{key}`, the interact key as bound in the InputMap (`E` when it has none) |
| `day_end_cue_hour`, `day_end_cue_title`, `day_end_cue_body` | `3`, `Se acerca la hora límite`, `A las 04:00 el reloj se detiene. Ve a tu cama y duerme con {key}.` | `# PROVISIONAL (R5: cue texts and hour)` |
| `stress_edge_pulse_max_hz` | `2.0` (range 0.1-2.0) | A12-012: ceiling of the full-screen edge pulse; the bar keeps `stress_pulse_max_hz` (3 Hz) |
| `event_notice_queue_max` | `6` | Notices that can wait behind the one on screen; the oldest waiting one is dropped past it |
| `lock_notice_fade` | `0.25` s | `# PROVISIONAL (R5: notice animation)`; `reduce_motion` skips it |
| `event_titles`, `event_bodies`, `event_unknown_title`, `event_end_title`, `event_end_body` | Spanish texts of the four events (`Se cayó la IA`, `Falta alguien del equipo`, `Cambio de requisitos`, `Problemas de conexión`) | `# PROVISIONAL (R5: event texts)` |
| `event_notice_seconds`, `event_end_seconds` | `6.0` s, `3.0` s | `# PROVISIONAL (R5: event notice duration)` |
| `salary_period` | `/día` | `# PROVISIONAL (R2/R5: salary period of the employee panel)` |
| `reduce_motion` | `false` | Turns off all movement (dopamine motion and waves, rumination shine and sparkles, spinning models); still tints and glows stay so the information is still shown. Read every frame, so it can be toggled live. |

The rumination threshold is not a field: the decision of 1/12 fixes it at 100 % (`Hud.RUMINATION_FULL`).

### WasteStation screen (#188, GDD tabla 17, A12)

A separate scene, `game/presentation/hud/waste_station_screen.tscn`, that R1 shows full screen when the player uses the placed console and hides on `close_requested`. It is an animated low-poly 3D activity with five arcade cartridges behind a TV catalog: Taco Express (`taco_subway_runner.gd`), Pulso Verde, Órbita Neón, Paso de Niebla and Infernal Resources (`waste_doom_game.gd`). The catalog (`tv_catalog.gd`) is a console-style home screen: a row of rounded game tiles (the focused one grows with a soft outline and its name beside it), the focused cabinet's blurred key art full-bleed behind it with a cross-fade, then kicker, title, description, a primary "Jugar" (opens the cabinet menu) and a secondary "Créditos" (opens that menu's credits; also ↓ + Enter). There is no "CABINA 0X" badge. Focus animations snap when `reduce_motion` is on. With the catalog the flow is catalog -> cabinet menu -> credits/menu -> catalog; without it the first cabinet menu is the first screen. The score is display only; the dopamine and the faster clock of a session are R2's rules (#160).

| Method or signal | Caller | Description |
|---|---|---|
| `set_model_library(models: Dictionary) -> void` | R1, with R3's model | `models[&"waste_station"]`: `PackedScene` of the console. Fitted to the stand whatever its scale or origin. Missing or `null`: a primitive stand-in. Can be called before `_ready`. The screen never loads models by itself. |
| `has_console_model() -> bool` | Tests | `true` while an injected model is shown. |
| `set_session_active(active: bool) -> void`, `is_session_active() -> bool` | R1 (from R2, #160) | The domain's answer: the game runs only while a session is on. Ends the "Cargando…" wait of "Jugar". On `false` the active cartridge stops, Doom restores the shared sun, and the same cabinet menu returns. |
| `step(delta: float) -> void`, `jump() -> void`, `slide() -> void`, `change_lane(direction: int) -> void` | Tests / debug | Forward to the active cartridge. `jump` is Taco Express and Pulso Verde/Órbita Neón; `slide` and `change_lane` are Taco Express only. |
| `get_score() -> int`, `get_bumps() -> int`, `get_runner_height() -> float`, `is_start_pending() -> bool` | Tests | Display state. For Taco Express they read the module (score, combo, height); other cartridges, and Taco Express before it is built, report zero. They never build a cartridge. |
| `get_cartridge_module() -> Node3D` | Tests / debug | The active cartridge module (`TacoRunner`, arena, orbit, fog or Doom), or `null` while that cartridge is not built. It never builds one. |
| `is_cartridge_built(index: int) -> bool` | Tests / tooling | Whether cartridge `index` (0 Taco Express to 4 Infernal Resources) has been built. Cartridges build lazily (T-233): on the first session start for that cabinet, or on the first direct access to its module property, not at boot and not when a menu opens. |
| `get_screen_state()`, `get_menu_cartridge()`, `open_menu(index)`, `open_credits()`, `back()` | Tests / UI | Catalog, menu, credits and playing navigation. |
| `ArcadeMenu.get_credits_panel_color()`, `get_credits_text_color()`, `get_credits_footer_color()`; static `ArcadeCabinet.contrast_ratio(a, b) -> float` | Tests | Credits readability: each cabinet's opaque panel and its body/footer colours, checked at AA contrast (≥ 4.5:1) at 1920x1080. |
| signal `session_start_requested()` | — | "Jugar" pressed; emitted once until the answer. |
| signal `session_end_requested()` | — | The player leaves (Salir or Esc) while a session is on; emitted before `close_requested`. R2 ends the session with `set_session_active(false)`. |
| signal `close_requested()` | — | The player leaves the activity. R1 hides the screen and gives the control back. |

Exports: `reduce_motion` only. Unlike the HUD, this screen takes the mouse and the keys while it is shown (it is a full-screen activity). In the catalog, keyboard tile and button focus stay intact until Enter and pointer hover switches tiles only on deliberate movement or click. All five cartridges restart on R; Taco Express uses A/D or arrows for lanes, Space to jump and S/Down to slide; Infernal Resources uses WASD to move, the mouse to look without holding a button (captured for the run), Space to jump, the left click or Enter to shoot, the right click or E to use doors and secrets, 1/2 for weapons and R to restart; C or Enter on the victory screen toggles the credits. Esc/Salir always asks the domain to end the session.

### Psychosis hallucinations (state modifiers §5)

`game/presentation/hud/psychosis_hallucinations.gd` is a `Node3D` that R1 adds to `world_mount` (world space, not under the camera). While active, the shadows of Paso de Niebla haunt the player as intangible ghosts. Only the shadows appear, never the woman or the child (user decision, 8/12). One to three ghosts stand on the floor, each for 5 to 9 s, with a new one every 2.5 to 5 s. Six in ten stand 3 to 6.5 m away at the left or right edge of the view (62 %-90 % of the horizontal half field of view); four in ten wait 2.5 to 5 m behind the player (within 50° of straight back), to be found on turning around. Two ghosts stand at least 1.2 m apart. They fade in over 1.6 s to 75 % opacity, hover, creep toward the player at 0.1 m/s and keep staring at it. A ghost fades out in 0.45 s when its chest is within 12° of the camera forward, or when the player comes within 1.8 m of it (walking up, or the ghost creeping in). A wall between the camera and the spot pulls the ghost 0.5 m in front of it, or skips the spawn when that leaves less than 2.3 m. The ghosts are see-through meshes with no collision and cast no shadow, so they never block the player. The shadow comes from `arcade/fog_figures.gd`, which the fog cartridge builds from too. All timings are `# PROVISIONAL (R5: psychosis hallucinations)` constants in the script.

| Method | Caller | Description |
|---|---|---|
| `set_camera(camera: Camera3D, feet: Node3D = null) -> void` | R1 | The player camera and the node at the player's feet (its y is the floor; without it, 1.6 m below the camera). A `CollisionObject3D` feet node is left out of the wall rays. |
| `set_active(active: bool) -> void`, `is_active() -> bool` | R1, from `WellbeingCycle.is_psychotic()` on `psychosis_started` / `psychosis_ended` | Idempotent. `false` stops the spawns and fades every figure out in 1.2 s. |
| `set_reduce_motion(reduced: bool) -> void` | R1, from the `reduce_motion` preference | One ghost at a time, spawning 1.8x less often, with no hovering, creeping or turning. The fades stay. Live: extra ghosts fade out. |
| `set_random(rng: RandomNumberGenerator) -> void`, `step(delta: float) -> void`, `get_apparitions() -> Array[Dictionary]` | Tests | A seeded generator repeats the spawns; `step` advances without real time; each ghost reports `position`, `aim` (chest), `front` (where its eyes look), `opacity` (0-1) and `leaving`. |

R1 (`session_flow.gd`, `_sync_psychosis`) pushes `WellbeingCycle.is_psychotic()` to this node and to the HUD on both signals and once when the world mounts, so a loaded psychotic save shows it too. Debug: `psychosis on|off` (`game/app/debug/README.md`).

## Outputs, events, and signals

| Signal | Emission condition |
|---|---|
| `quick_slot_select_requested(slot_id: StringName)` | The player turned the wheel or pressed a key from 1 to 4, and the slot is not the selected one. It is only an intent. |
| `employee_assign_requested(employee_id: StringName, project_id: StringName)` | The player chose another project in Asignar tarea (`&""` = no project). The panel waits until `show_employee_panel` answers. |
| `employee_fire_requested(employee_id: StringName)` | The player confirmed "Sí, despedir" (Despedir asks first). The panel waits; R1 answers with `close_employee_panel()` or `show_employee_panel()`. |
| `employee_panel_closed(employee_id: StringName)` | The player closed the panel with Cerrar or Esc. |

The HUD does not select the slot by itself: the owner of the selection answers with `set_selected_quick_slot(slot_id)`. Wheel down asks for the next slot and wheel up for the previous one, wrapping at the ends (`# PROVISIONAL (R5: wheel wrap)`). Nothing in the game may depend on the HUD to know a value.

The wheel and the keys are read in one replaceable node, `QuickAccess/Input`, through `_unhandled_input`, using the `quick_1`-`quick_4`, `quick_prev`/`quick_next` and `quick_wheel_up`/`quick_wheel_down` actions. R1 can turn it off with `set_quick_access_input_enabled(false)` and drive the selection itself.

## Screen layout

- The bars keep their place in the top left corner. The hour sits alone below them.
- The balance has its own indicator in the top right corner (decision of 1/12; the GDD figure 12 puts it next to the clock). Since 7/12 it follows the quick access look instead of a pill: a 64 px glass hexagon (the same `hud_quick_shape.gd` drawing as a slot, no selection) tinted green, with the banknote line icon (`hud_icon.gd`) in white inside, and the amount to its right in the `BoldLabel` font (26 px, one font family, #178) with a dark outline so it reads over bright skies. In debt the glass takes the muted tint (`debt_color`). It scales from its top right corner with `set_ui_scale`, and the text format (`CurrencyFormat`) is unchanged.
- The notice of the 04:00 limit is at the top center and does not touch the bars or the balance. If a large `set_ui_scale` makes it touch them, it moves down below them.
- `set_ui_scale` scales every group from its corner; nothing is cut or overlaps at 1920x1080, 2520x1080 and 1920x1200 for the whole range (`test_hud_scale.gd`). The full-screen dopamine effect and the sparkles do not scale.
- The adaptive reticle stays at the screen center and does not scale with `set_ui_scale`. It shows a small dot with a faint ring in its neutral state and expands the ring when focused. A dark outline (`OUTLINE_COLOR`, 1.5 px each side) sits under the dot and the ring so it stays visible on bright walls and sky (A12-011). The interaction hint appears below the ring. The reticle is hidden outside `View.WORLD`, even when the HUD stays visible in the phone, computer or shop (`test_reticle.gd`, `test_reticle_wiring.gd`).
- Quick access slots are glass figures drawn in code (team redesign, 12/12, replaces the fixed figures of 7/12). The figure depends on the **distance to the selected slot**: selected = circle ("esfera"), ±1 = heptagon, ±2 = hexagon, ±3 = pentagon, ±4 = rhombus; with no selection every slot is a neutral hexagon. When the selection changes the figures **morph** to their new type (0.32 s; instant with `reduce_motion`). The glass is see-through (fill alpha 0.2, 0.3 when selected) and takes the **colour of the item** (see `set_quick_slot_color`) for its fill, rim and glow, with a soft top sheen; an empty slot is neutral (`TEXT_MUTED`). The outlines turn **extremely slowly** (one turn per 75 s, neighbours in opposite directions; still with `reduce_motion`); the icon or model inside never turns. The icon or the spinning model stays inside the figure; the name sits below it; the key is a **keycap** (`theme/scripts/key_cap.gd`) and the units (`x3`) a badge, on the edge (top left and bottom right). The selected figure grows to 120 % (`scale` 1.2, a 0.16 s tween from its center, instant with `reduce_motion`) and its rim turns opaque with a glow (2 px). Each slot cell reserves room for the growth, so the selected figure never moves the other slots and never overlaps them, its name or the edges of the quick access (`test_hud_quick_shapes.gd`). This replaces the rule of 2/12 that the selected slot keeps its size. The 04:00 notice uses the panel color and border (`PANEL`, `PANEL_BORDER`), with no yellow.
- The quick access is at the bottom center. **It lies inside the bottom 26.7 % of the screen that the El Aserrador strip uses in meetings**, so R1 calls `set_quick_access_visible(false)` when a meeting starts and `true` when it ends. Nothing else of the HUD enters that strip.
- The event notice is at the top center too, below the 04:00 notice when both are shown. If a large scale makes it touch the bars or the event chips it slides to their right, and it moves down below the balance if it touches it. It is drawn over the open employee panel (it lasts a few seconds) and never covers the bars, the chips, the balance or the quick access. The event chips are under the clock, as wide as the bars (long texts wrap).
- The employee panel is in the top right corner, below the balance, and leaves the bars, the chips, the balance and the quick access free at every tested size and scale.
- Every HUD control ignores the mouse, except the employee panel while it is open (its background and its buttons take the clicks over it). Closed, it ignores the mouse too.

## Contexts (GDD 3.5)

The wheel and the keys belong to the active context. When the phone, a menu or another screen opens, R1 calls `set_quick_access_input_enabled(false)`, and `true` when it closes. Events already handled by another control (for example a digit typed in a text field) and events while the tree is paused never reach the quick access.

## Visual feedback rules (display only)

These effects only change how the received values look. They never feed back into gameplay. Dopamine follows the team decision of 1/12; sleep, stress and rumination follow the user decision of 2/12 (sleep and stress as before 1/12).

- **Dopamine:** the effect grows with the value from low values on (`dopamine_screen_start = 0.0`). The cool iridescent fill moves and glows more as the value rises, and the full-screen "mystical lucidity" effect fades in with it: an iridescent aurora flowing around the screen border, soft blurred waves of light rolling around the screen border (faster at higher dopamine), and a slow breathing pulse. The border glow is additive and reads no screen texture; the world visual profile owns saturation and contrast. R1 mounts the HUD above the 3D world (already the case with `PresentationMount`).
- **Rumination:** below 100 % the bar is a plain fill with no motion, no glow and no sparkles on screen. At 100 % (accepted value, once the bar animation shows 100 %) the bar shines: inner light, bubbles and a slow glow; and a single burst of ethereal sparkles appears over the screen. The shine lasts `rumination_full_seconds` (5 s, provisional) and fades even if the bar stays full (user, 2/12). When a value below 100 % arrives, the shine stops and the sparkles leave the screen at once (comment of 2/12: nothing of the effect below 100 %, not even at 90 % or 99 %). The sparkles appear again only after a value below 100 % is received and 100 % is reached again.
- **Sleep** (as before 1/12): from `sleep_effect_start` (60 %) the screen darkens to blue and the eyelids droop slowly, more as the value grows.
- **Stress** (as before 1/12): from `stress_edge_start` (40 %) a red glow creeps in from the screen edges and throbs; from `stress_pulse_start` (50 %) the bar throbs, stronger and faster as the value grows; at `stress_tint_threshold` (100 %, GCD) the whole view gets a red cast and the bar turns red. The icons keep their first colors, no badge (2/12).
- **Extreme sleep** (#179, "psicosis ficticia"): from `sleep_extreme_start` (90 %) the eyelids droop slower and hang lower, and the dark blue vignette gets darker, on top of the sleep effect.
- **Psychosis** (state modifiers §5): while R1 says `set_psychosis_active(true)` the eyelid effect stops and the hallucinations (below) take its place. The blue tint and the extreme vignette stay.
- **Dopamine at 100 %** (#179): each time dopamine reaches 100 % the aurora and its waves brighten once for `dopamine_full_flash_seconds`; it comes back only after a value below 100 % (same arming as the rumination sparkles). No particles.
- **Stress and the vibecoding zone** (#179): from `stress_zone_penalty_start` (70 %, the rule of R2 #122) `is_stress_zone_marked()` is `true`. The stress bar draws no tick, and keeps its colors and its icon, with no badge.
- **Vibecoding timing bar** (#179): no HUD overlay hides it. Assumption: while vibecoding, the computer screen (`game/presentation/computer/`, #134) is shown full screen as a 1600x1000 monitor centered on 1920x1080, with the timing bar in its bottom dock, about 77 %-90 % of the screen height. Inside the band `timing_band_top`-`timing_band_bottom` (72 %-94 %) the sleep, stress and dopamine overlays never pass `timing_band_max_alpha` (0.45), the dopamine border glow is capped, and the lower eyelid never enters (at its maximum only the upper eyelid closes). If the computer screen layout changes, the band moves with these fields. The quick access is not an effect: R1 hides it (or the whole HUD) while the computer screen is up.
- **reduce_motion:** dopamine keeps a still tint (no flash at 100 %), sleep and stress keep their still tints (no eyelids, no throb; the extreme sleep vignette and the stress tick stay), rumination at 100 % keeps a still glow without sparkles, and the quick access models stop spinning. The psychosis hallucinations show one still ghost at a time.

## Invariants

1. Every displayed value is within `[0.0, 1.0]`. HUD rows show no percentage by default (see the labels mode); the (hidden) label still holds `round(value * 100)` followed by `%`, and the employee panel rows show it.
2. The HUD never owns state. R2 (vitals) is the single source of truth. The HUD only keeps the last value received, for display.
3. The scene opens and runs without `gameplay/`, `world/`, `content/`, or `main.tscn`.
4. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.

## Allowed dependencies

- `res://game/presentation/...` (own scenes, scripts, theme) and Godot built-ins.
- `res://game/core/...` only if a future approved schema needs it (none today).
- Test/playground helpers in `game/presentation/_stubs/` may be used by playgrounds and tests, **never** by `hud.tscn`.

## Lifecycle

1. **Creation:** R1 instantiates `hud.tscn` (via `@export var hud_scene`) and calls `mount_hud(hud)`. Every bar starts at `0.0` with no effect.
2. **Configuration / injection:** R1 performs the initial sync by calling `set_bar_value` once per canonical id, then connects the vitals change signal (`bar_changed` / `vital_changed`) so that it forwards to `set_bar_value` (`bind_vitals_to_hud`, #78).
3. **Use:** each call updates the target value, starts or retargets the animation, and re-evaluates the alert level and the rumination effect.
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
- [ ] **Edge case:** values `1.7` / `-3.0` show `100%` / `0%`. An unknown id or NaN only produces a warning.
- [ ] **Effects (1/12 and 2/12):** dopamine grows with the value; rumination moves and glows only at 100 %, for a while; sleep and stress effects grow with the value; `reduce_motion` stops every motion. Covered by `test_hud.gd`.
- [ ] **Screen effects by well-being (#179):** extreme sleep (90 %), high stress and full rumination each show their effect; dopamine and rumination at 100 % each play one; the stress tick lights at 70 % without changing colors or icon; `reduce_motion` stops every motion; every overlay knows the timing bar band. Covered by `test_hud_effects.gd` (full rumination and high stress by `test_hud.gd`).
- [ ] **Module can be reused without the main scene:** `hud.tscn` and `hud_playground.tscn` open with `--headless --quit-after 60` without errors.
- [ ] **Compatible with current consumers:** `AppRoot.bind_vitals_to_hud` (#78) finds `set_bar_value(bar_id, value)` and drives the HUD with the canonical ids.

- [ ] **Status (#136, 1/12):** `set_balance(-80)` reads `−80 lucas` in the top right pill with a banknote icon; `hour_changed` moves the hour in the clock pill below the bars (UX-D3); no day is shown; the first `set_time` past 03:00 shows the time limit cue once; a negative balance shows the debt glyph and `deuda`; two event notices close together show one after the other in arrival order; `set_day_locked(true)` shows the notice and `false` removes it.
- [ ] **Quick access (#136):** the wheel and the keys 1 to 4 emit `quick_slot_select_requested`; the selection only changes with `set_selected_quick_slot`; hidden or with its input disabled it emits nothing.

Both are covered by `game/presentation/hud/tests/test_hud_status.gd`.

- [ ] **Scale (1/12):** `set_ui_scale` clamps to the range, keeps each group on its corner, and nothing is cut or overlaps at 1920x1080, 2520x1080 and 1920x1200. Covered by `test_hud_scale.gd`.
- [ ] **Events and employee panel (#189):** each of the four events shows its notice and a chip; the end and unknown ids are handled; the panel offers Estado, Asignar tarea and Despedir, shows the bars with the HUD colors and icons, waits for the domain after each intent and closes with Esc. Covered by `test_hud_events.gd`.
- [ ] **3D previews (1/12):** only slots with a model have a `SubViewport` (own world, camera, light, small); the selected slot's model turns slowly (at most 12 renders per second) and the others stay still, drawn once; without a model the slot is empty and creates no icon node; number, units, name and selection outline stay, and the model stays inside the figure. Covered by `test_hud_quick_preview.gd`.
- [ ] **Bar labels and danger glyph (UX-D7, UIX-010):** the name and percentage show after a change of 10 points, while held and when the mode is `ALWAYS`; sleep and stress show «!» above `danger_alert_start`. Covered by `test_hud_bars.gd`.
- [ ] **Compact bars and debuff (12/12):** no names or percentages by default, icon on the left end of each bar, icon level/dim/glow/agitation/droop follow the bar, approved colours kept, `set_bar_debuff` fades in/out and badges the icon. Covered by `test_hud_bars.gd`.
- [ ] **Figures by distance (12/12):** circle/heptagon/hexagon/pentagon/rhombus by distance, morph, tint from model/`set_quick_slot_color` (neutral when empty), see-through glass, very slow opposite turns, still with `reduce_motion`. Covered by `test_hud_quick_shapes.gd`.
- [ ] **Shaped slots (7/12):** four figures in key order, icon inside, name below, badges on the edge, 120 % growth from the center without moving or overlapping anything at 1920x1080, 2520x1080 and 1920x1200 for ui scales 0.6-1.25. Covered by `test_hud_quick_shapes.gd`.

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; composition consumer (#78) | Pending PR review |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Owner of the state; confirms ids and normalized range in #35 | Pending PR review |
| R5 (Design / QA) | `@altamayo02` | Records the decisions of 1/12 against the GDD; validates the provisional display parameters | Pending PR review |
| R4 (UI) | `@GuzGuz0208` | Author and implementer (#10) | Proposed by author |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-16 | Initial proposal (#9). | #82 | Pending R1, R2, R5 |
| 2026-11-17 | Added the dopamine full-screen effect. | #82 | Pending R1, R2, R5 |
| 2026-11-17 | Config moved to the `HudStyle` resource; added display-only feedback rules (dopamine iridescence, stress pulse, sleep vignette and eyelids). | #82 | Pending R1, R2, R5 |
| 2026-11-17 | Added the progressive stress edge glow, the liquid rumination bar and the one-shot rumination sparkles (display only; tint rule unchanged). | #92 | Pending R1, R5 |
| 2026-12-01 | Added the balance, the day and hour, the 04:00 notice and the quick access with its first intent signal (#136). No existing method changed. | Closes #136 | Pending R1, R2, R5 |
| 2026-12-01 | Team decisions of 1/12 (R5 must record them against the GDD): new bar effects (no red tint, no stress or sleep effect), hour without the day, balance in its own top right pill, `set_ui_scale`, `set_slot_preview` / `has_slot_preview` with spinning 3D models. `is_stress_tint_active()` now always returns `false`; `set_day` keeps the day without showing it. | #222 | Pending R1, R2, R5 |
| 2026-12-02 | Added the event notices and chips (`show_event_started`, `show_event_ended`) and the employee panel (`show_employee_panel`, `close_employee_panel`, three intent signals) with their `HudStyle` fields (#189). The open panel is the only HUD control that takes the mouse. No existing method changed. | #189 | Pending R1, R2, R5 |
| 2026-12-02 | WasteStation screen (#188): `waste_station_screen.tscn` with `set_model_library`, `set_session_active` and the signals `session_start_requested`, `session_end_requested`, `close_requested`. New scene; no HUD method changed. | #188 | Pending R1, R2, R5 |
| 2026-12-02 | Comments of 2/12: no rumination effect below 100 % (the sparkles leave at once and the shine waits for the bar to show 100 %); the selected slot keeps its size and is marked by a thin light border; 04:00 notice and debt color follow the shared palette (no yellow, no red); thinner text outlines. No public method changed. | #222 | Pending R1, R5 |
| 2026-12-02 | Comments of 2/12 on #189: event notices and chips use the panel border (no orange or yellow), the event detail is light text, and the employee panel follows the shared palette (open tab and focus with a thin light border, neutral status chip, quiet "Sí, despedir"); its bars keep the HUD colors. No public method changed. | #245 | Pending R1, R5 |
| 2026-12-02 | User decision of 2/12: sleep and stress get back their effects of before 1/12, growing with the value (sleep tint and eyelids; stress edge glow, bar pulse, red tint and red bar at 100 %); the rumination shine lasts a while at 100 % and fades. `is_stress_tint_active()` works again; `get_stress_edge_strength()` and `get_sleep_effect_strength()` are back. | #222 | Pending R1, R5 |
| 2026-12-02 | Screen effects by well-being (#179, 2/12): extreme sleep from 90 %, a brief flash at 100 % dopamine, a tick on the stress bar at 70 % (vibecoding zone, R2 #122), and a band kept readable for the vibecoding timing bar (overlays capped, no lower eyelid there). New test getters `get_sleep_extreme_strength()`, `is_stress_zone_marked()`, `get_dopamine_full_flash()`, `get_dopamine_full_count()`; no existing method changed. | #222 (closes #179) | Pending R1, R2, R5 |
| 2026-12-05 | Dopamine aura reduced to an additive border glow with no screen read; saturation and contrast moved to the world visual profile. `dopamine_saturation_boost` and `dopamine_chromatic_px` retired. | perf/144fps branch | Pending R1, R2, R5 |
| 2026-12-05 | WasteStation five-cartridge integration (#188): TV catalog of five cards, Taco Express replaces the embedded runner, Infernal Resources joins with its diegetic HUD, and the shared showroom sun is disabled while Doom runs. The obsolete `game_speed`, `jump_speed` and `gravity` exports are retired; `slide`, `change_lane`, `get_cartridge_module` and `get_runner_height` are documented. | five-cartridge integration | Pending R1, R2, R5 |
| 2026-12-05 | Adaptive first-person reticle: `set_reticle_view_active`, `set_reticle_focus` and `clear_reticle_focus`, driven by the existing interaction raycast signals and hidden outside `View.WORLD`. `set_ui_scale` does not resize it. No existing method changed. | this branch | Pending R1, R5 |
| 2026-12-12 | Team redesign: HUD bars without names or percentages, all the way left, with redesigned reactive icons on their left end (fill from the bottom, dim when low, glow near 100 %, stress agitation, sleep droop); `set_bar_debuff` / `is_bar_debuffed` (stripes and backward chevrons, red-purple pulse, icon badge). Quick access figures by distance to the selection (circle, heptagon, hexagon, pentagon, rhombus) that morph, see-through glass tinted with the item (`set_quick_slot_color` / `get_quick_slot_color`), extremely slow turn, keys as keycaps. No existing method or signal changed. | r4/hud2 | Pending R1, R2, R5 |
| 2026-12-07 | New quick access design of the user (7/12): each slot is a figure (diamond, hexagon, circle, triangle, pentagon) with the icon or model inside, the name below and the key and units as badges on its edge; the selected figure grows to 120 % from its center without moving the other slots. No public method or signal changed. | r4/quickbar | Pending R1, R5 |
| 2026-12-07 | Infernal Resources looks with the mouse without holding a button, jumps with Space, and shows the equipped weapon as a 3D model. The right click uses doors and secrets. Arrows no longer turn the camera. No public method changed. | this branch | Pending R1, R2, R5 |
| 2026-12-08 | Control remap: the quick access drops its fifth slot (placeholder with no item). Keys `1`-`4` and the wheel cover the four slots; `get_quick_slot_ids()` returns four ids. No method signature changed. | controls-remap | Pending R1, R5 |
| 2026-12-14 | Employee panel renders `experience` as worked hours (`"N h"` / `"N.N h"`, filled against the 40 h bonus cap) instead of clamping raw hours to `[0, 1]` percent (EMP-011). | T-316 | Pending R1, R2 |
| 2026-12-14 | T-140 / T-310: notice placement runs once per frame (`get_notice_placement_count`); bars show name and percentage on change, while held or always (`set_bar_labels_mode`, `set_bar_labels_held`, `Hud.BarLabelsMode`); sleep and stress show a «!» above the alert threshold; options gain «Mostrar valores de barras» (`bar_values` preference, `bar_values_change_requested`). Additive. | hardening/p-27 | Pending R1 (session wiring) |
| 2026-12-14 | T-311: the clock pill is visible again (UX-D3, A12-008); one-time «Se acerca la hora límite» cue at 03:00; the 04:00 notice says to sleep in the bed with the interact key (`{key}`); a debt carries a glyph and `deuda`; event notices queue in arrival order (`event_notice_queue_max`); `restore_event` for chip-only replays. `show_event_started` / `show_event_ended` keep their signatures. | hardening/p-27 | Pending R1 (session replay call sites) |
| 2026-12-14 | T-324: the full-screen stress edge pulse is capped at 2 Hz (`stress_edge_pulse_max_hz`, `get_stress_edge_pulse_hz`); the reticle draws a dark outline under its dot and ring. Additive. | hardening/p-27 | Pending R1, R5 |
| 2026-12-14 | T-150: status moved to `accepted`; the table lists `set_bar_capacity`/`get_bar_capacity`, `get_slot_preview`, `configure_quick_slot`, the item wheel methods, `set_timing_band_active` and `get_doze_progress`, which already existed. T-202/T-203: the HUD redraws figures and bar icons only while they change (internal; no public method changed). Documentation only. | T-150 | Pending R1 |
| 2026-12-15 | T-233: waste-station cartridges build on first use. `get_cartridge_module()` and display getters read built state without building a cartridge. | #474 | Pending R1, R5 |
