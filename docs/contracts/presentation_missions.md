# Module contract: presentation_missions

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/missions/`**
- Composition: **R1 (`@Cruz1122`) — `SessionFlow` mounts the tracker and injects the manager and the model library**
- Data: **R5 (`@altamayo02`) — `game/content/missions/mission_chain.tres`; schemas in `game/core/schemas/missions/`**
- Known consumers: `SessionFlow`, `MissionManager`

## Single responsibility

`MissionTracker` shows **one active mission** at the top-right, under the balance,
with its title and tasks. While the phone is open it moves to the top-left with a
fade so the objectives remain visible without covering the phone. It has no panel,
background or input: `mouse_filter` is `IGNORE` on the whole tree, it never pauses,
grabs focus or consumes an event. `MissionManager` owns the state and translates
session signals/facts into mission progress; the view only paints what it receives.

## Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/missions/mission_tracker.tscn` |
| Root | `CanvasLayer` (`layer = 2`) with a full-rect `Control` named `Root` |
| Placement | top-right under the balance in `View.WORLD`; top-left with a fade in `View.PHONE` |
| Hidden | other views, employee panel open, or debug console open |

## Public API (root node)

| Method | Description |
|---|---|
| `bind(manager: MissionManager)` | Connects `mission_started`, `task_changed`, `mission_finished`, `chain_finished`. Safe before/after `_ready`. |
| `set_model_library(library: Dictionary)` | `StringName → PackedScene/Mesh`; injected by R1 because presentation cannot load `world/` or `content/`. |
| `set_ui_scale(scale: float)` | 0.8–1.25, same range as the HUD. Rebuilds fonts and offsets. |
| `set_reduce_motion(enabled: bool)` | No fades or slide. The mission model never turns: it is drawn once when it changes (A22-008), so there is nothing to stop. |
| `set_blocked(blocked: bool)` | Hides/shows the whole list without touching the manager. |
| `set_phone_open(open: bool)` | Moves the list left and fades it while the phone is open; restores its world placement when closed. |
| `set_overlay_open(open: bool, free_width: float = 0.0)` | Same placement for any view that opens over the world (the session uses it for the phone, the inventory and the computer). `free_width` is the room in pixels between the screen edge and a centered view (0 = no limit): the tracker narrows to it and drops its 3D model; below `MIN_DOCKED_WIDTH` × scale it collapses to its title and the current task (`is_compact()`), and below `MIN_COMPACT_WIDTH` × scale it hides (`is_hidden_for_lack_of_room()`), so it never overlaps the view. At 1920x1080 the 1600 px computer monitor leaves 160 px per side, so the computer view shows the compact form. `set_phone_open` is an alias. |
| `set_glyph_provider(provider: Callable)`, `refresh_glyphs()` | `provider(action: StringName) -> String` gives the key cap text for the device in use (`""` skips the cap); without one the keyboard/mouse bindings of the InputMap show. The session passes its `action_glyph` and calls `refresh_glyphs()` on `input_device_changed`. |
| `layout_for_size(size: Vector2)` | Test hook that lays out for a fixed viewport (headless `root.size` is unreliable). |
| `get_title_text()`, `get_count_text()`, `get_task_row(id)`, `get_task_rows()`, `get_model_preview()`, `get_layout_rect()` | Read-only state for tests. |

## Data

`MissionChainData` holds `missions: Array[MissionData]`. Each mission has an
`id`, a title, an optional `model_id` and `tasks: Array[MissionTaskData]`.

A task has:
- `id`, `text` (Spanish copy, no key names);
- `key_actions: Array[StringName]`, resolved against the **real InputMap** at
  draw time (remapping the key changes the keycap);
- `fact` (`event:<name>` or `state:<name>`), `target`, optional `unit`;
- optional `model_id` that overrides the mission model while it is active;
- optional `target_anchor` (StringName, default empty): the interactable the
  objective marker points at while the task is the next one to do. Ids are the
  `World.interaction_points()` ids (`shop_d2`, `shop_ntronix`, `door_startup`,
  `door_enterprise`, `computer`, `bed`, ...) plus the aliases `meeting_table`
  (office `daily_table`) and `pay_box` (`office_pay_box`). Not saved;
- `latch` (default `true`, v1.0 behaviour): progress only grows and later
  missions record it ahead of time. With `false` the active task shows the live
  value (it may drop, clamped at 0) until it first reaches `target`, then stays
  complete; it is never captured ahead of its mission.

`event:*` counters live in `MissionState`; `state:*` facts are read from the
session by `MissionManager` (phone/inventory/computer views, app id, focused
shop product, owned/placed items, day, stage, contract status, meeting
readiness, staff, tools, policy, ending...). Quick slots: `state:quick_item:<product>` is 1
while any `ShopInventory.quick_items()` entry is that product, and
`state:selected_quick_item:<product>` is 1 while the selected HUD slot's index
maps to it. HUD slot ids name positions, not products.

Facts for actionable objectives (T-302):
- `state:balance`: current balance in lucas (may be negative; tasks clamp at 0).
- `state:stage_at_least:<freelancer|startup|enterprise>` and
  `state:tool_tier_at_least:<n>`: 0/1 milestones, so a task with target 1 shows
  no counter (never a stage index such as "1/2").
- `state:team_view_open`: 1 while the phone shows the Equipo view of the team
  app (`Phone.is_team_open()`), not merely the app.
- `state:seated_employees`: employees seated at a ready desk.
- `state:pay_box_funded`: 1 while a seated employee's pay box covers today's
  salary (`CompanyState.has_funded_pay_box()`).
- `state:stage_funds:<startup|enterprise>`: lucas saved toward that building
  (balance, never below 0) until it is bought, then its full fee, so a savings
  task met by an early purchase never asks for the money again (T-304).
- `state:development_projects`: contracts that still need development work
  (`ContractsState.count_development_projects()`) (T-304).
- An unknown `state:*` name reads 0 and logs one warning per name.
  `MissionManager.get_fact(fact)` returns the live value of a `state:*` fact.

## Objective marker (TUT-001, T-305)

- `ObjectiveAnchors` (`game/app/missions/objective_anchors.gd`, RefCounted):
  `configure(world)`, `select(anchor_id, from) -> bool`,
  `select_task(task, from) -> bool`, `clear()`, `has_target()`,
  `get_target_position()`, `get_anchor_id()`, and
  `static project(camera, target) -> {position, on_screen, distance}`. It scans
  `world.interaction_points()` once per selection and keeps the nearest match
  to `from`; an id missing from the world gives no target and warns once.
  A point behind the camera is mirrored off screen so the edge arrow still
  points the way to turn.
- `objective_marker.gd` (`game/presentation/missions/scripts/`, full-rect
  Control, ignores the mouse): `set_target(screen_position, on_screen,
  distance)`, `clear_target()`, `set_ui_scale(factor)`,
  `set_reduce_motion(enabled)`; read-only `is_showing()`, `is_edge_arrow()`,
  `get_marker_position()`, `get_arrow_angle()`, `get_distance_text()` ("12 m"),
  `get_marker_radius()`, `get_pulse_scale()` (1.0 with reduce_motion). It draws
  a ring with the distance on screen, or an arrow clamped to the nearest edge.

### Session wiring (T-306, UX-D6)

- `ObjectiveMarkerDriver` (`game/app/missions/objective_marker_driver.gd`):
  `setup(marker, world)`, `select_next(mission, current, from)` (anchor of the
  first unfinished task; rescans the world only when that task changes),
  `update(in_world, camera, focused, delta)` once per frame (`delta` paces a
  retry, about once a second, of an anchor the world has not built yet),
  `set_enabled(on)`, `get_anchor_id()`.
- `SessionFlow` mounts `ObjectiveMarker` in the presentation mount, reselects on
  `mission_started` / `task_changed` / `chain_finished`, and updates it each
  frame: it shows only in the world view, toward a resolved anchor, and hides
  while the reticle is on the anchored interactable. `get_objective_driver()`
  exposes the driver to tests.
- Preference `objective_markers` (`settings.cfg`, default on; a file without the
  key reads on). Options: «Marcadores de objetivo» in Accesibilidad
  (`objective_markers_change_requested`, `set_objective_markers`,
  `is_objective_markers`), wired straight to the embedded OptionsMenu.
- Anchored tasks: m03 `focus` → shop_d2, m04 `sit` → computer, m05 sleep → bed,
  m09 `buy_startup` → door_startup and `computer` → shop_ntronix, m10
  `daily_table` → shop_ntronix, `assign`/`fund` → pay_box, `daily` →
  meeting_table, m13 `buy_enterprise` → door_enterprise.

## Mechanic briefings (T-512)

- `briefing_steps: Array[Dictionary]` on a task: each step has `title`, `body`
  and optional `target` (`dopamine`, `sleep`, `stress`, `rumination`,
  `quick_access`, `reticle`). `SessionFlow` highlights the target's screen rect;
  an empty or unknown target falls back to a centred reticle-sized rect.
- `briefing_only` (default `false`): only the m03 `read_bars` task sets it.
  Reading that briefing completes the task. For any other task, reading the
  briefing marks it read and leaves the task's real progress untouched.
- `MissionManager.pending_briefing() -> MissionTaskData`: the first unfinished
  task of the active mission, or the one after it, whose briefing is unread;
  `null` when none is due. The lookahead lets a briefing show before its task
  becomes current without skipping the current one.
- `MissionManager.acknowledge_briefing(task)`: increments the counter
  `event:briefing_read:<mission>/<task>` in `MissionState.counters`, reports the
  task's fact only when `briefing_only`, and saves. Counters already tolerate
  unknown keys, so v1.0 saves load and show each briefing once.
- Briefed tasks: m01 `inventory`, m04 `hit`, m06 `start`, m07
  `meeting_chairs`, m09 `station` and `hire`, m10 `assign` and `daily`, m12
  `project`, m13 `policy`.

## Enterprise goal after the chain (T-546, A30-015)

- `MissionManager.get_long_term_goal() -> MissionData`: once the chain is
  finished, while the stage is Enterprise and the ending has not fired, a
  runtime mission `enterprise_goal` with one task: «Día N en Enterprise. Paga la
  nómina en la Caja de nómina y entrega los proyectos», where N counts the days
  since the purchase (`CompanyProgression.get_enterprise_day()`). Otherwise
  `null`. It is not in the chain and never saved, so `MissionState.restore()`
  accepts finished v1.0 saves unchanged.
- Signal `goal_changed(goal)`: after `chain_finished`, after restoring a
  finished chain, on each `GameClock.day_changed`, and with `null` when the
  ending fires.
- The tracker shows the goal in place of a mission, with no task count and no
  counter. TUT-010/TUT-012: it never shows the days left, the 14-day delay or
  any ending hint.

## Progress and save

- The tracker keeps all tasks of the active mission and removes each one after
  a green check and a short fade. It shows the next mission with a fade/slide.
- A mission stays visible for at least `MissionState.MIN_VISIBLE_SECONDS`
  (0.8 s), so an already-satisfied mission does not flash by.
- Progress is stored in the run's existing `milestones` section as the optional
  key `mission_state` (`active_mission`, `completed_missions`, `task_progress`,
  `counters`). **No new SaveService section is registered**, so older saves keep
  loading and no `SAVE_VERSION` bump is needed.
- Older saves without `mission_state` bootstrap to a mission derived from the
  stage/delivery/profile, with the earlier missions marked done.

## Tests

```bash
godot --headless --path . -s res://game/content/missions/tests/test_mission_chain.gd
godot --headless --path . -s res://game/app/missions/tests/test_mission_state.gd
godot --headless --path . -s res://game/presentation/missions/tests/test_mission_tracker.gd
godot --headless --path . -s res://tests/integration/test_mission_flow.gd
```
