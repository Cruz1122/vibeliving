# Module contract: world_interaction

- Status: **approved**
- Implementation owner: **R1 (`@Cruz1122`) for `game/core/interaction/` and `game/app/player/`; R3 (`@juanDiegoR63`) for `game/world/interactables/`**
- Known consumers: **R3 (`game/world/interactables/`), R4 (`game/presentation/` HUD interaction prompt and diegetic views via R1), R2 (`game/gameplay/` domain systems via R1)**
- Technical approval: **R1 (`@Cruz1122`) + R3 (`@juanDiegoR63`) + R4 (`@GuzGuz0208`) (with R2 `@joseDanielRestrepoOrozco` as downstream domain consumer)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("Interaction and world"), `docs/adr/0003_fps_controller_and_world_interaction.md`**

## Single responsibility

This contract defines how the first-person player controller (`game/app/player/`) and interactive 3D world objects (`game/world/interactables/` using `game/core/interaction/`) identify interactive targets, report focus changes for HUD prompts, and emit generic interaction intents when activated by the player.

**In scope:**
- First-person spatial movement, camera look, and short-range interaction raycast (`FpsController`, owned by R1 in `game/app/player/`).
- Standard interactable identification, prompt metadata, and interaction request API (`WorldInteractable`, owned by R1 in `game/core/interaction/` and attached to or extended by R3 props in `game/world/interactables/`).
- Signal emission for focus/unfocus and interaction triggers, and composition wiring owned by R1 in `game/app/`.

**Out of scope:**
- Domain state mutations, well-being bar calculations, money, contract progression, or day/sleep rules (owned by R2 in `game/gameplay/`).
- Rendering HUD prompt widgets, computer/phone screens, or minigame UIs (owned by R4 in `game/presentation/`).
- 3D mesh modeling, materials, lighting, and local prop animations (owned by R3 in `game/world/`).
- Final balance values (movement speed, interaction distance, and final localized prompt copy remain provisional parameters until approved by R5 in `docs/design/`).

## Inputs

### 1. Interactable object configuration (`WorldInteractable` in `game/core/interaction/world_interactable.gd`)

Attached to or extended by a `CollisionObject3D` (`StaticBody3D`, `Area3D`, or `CharacterBody3D`) inside `game/world/interactables/`:

| Name | Type | Owner | Required / Optional | Default | Description |
|---|---|---|---|---|---|
| `interactable_id` | `StringName` | R3 (configured per prop scene) | **Required** (non-empty) | `&""` | Stable semantic identifier of the world object (e.g., `&"computer"`, `&"phone"`, `&"bed"`, `&"door"`). |
| `interaction_kind` | `StringName` | R3 (configured per prop scene) | Optional | `&"default"` | Optional interaction category tag (e.g., `&"workstation"`, `&"device"`, `&"sleep"`, `&"portal"`). |
| `prompt_text` | `String` | R3 / R5 (provisional label) | Optional | `""` | Provisional human-readable action prompt displayed by R4's HUD when focused (e.g., `"Usar el computador"`, `"Dormir"`). It never falls back to `interactable_id`: an empty prompt hides the HUD prompt and logs one warning per id, so a snake_case id never reaches the player (T-325, A04-013). Silent hold targets (furniture storage) rely on the hold bar and stay empty on purpose. |
| `prompt_price` | `int` | R3 / R1 | Optional | `0` | Optional price in lucas shown after the prompt text with the money icon; `0` shows none. |
| `interaction_enabled` | `bool` | R3 (initial) / R1 (runtime toggle) | Optional | `true` | Whether the object can currently be focused and activated by the interaction raycast. |
| `interaction_max_distance` (metadata) | `float` (`get_meta(&"interaction_max_distance")`) | R1 (`game/app/`) | Optional | `0.0` (uses `interaction_distance`) | Per-target reach override in meters (e.g., `8.0` for meeting tables and seated meeting clients). Only targets declaring this metadata receive extended reach; every other target uses `FpsController.interaction_distance`. |

### 2. Interactable public methods (`WorldInteractable`)

| Method signature | Caller | Description |
|---|---|---|
| `can_interact() -> bool` | `FpsController` (R1) | Returns `true` when `interaction_enabled == true` and `not interactable_id.is_empty()`. |
| `get_prompt_text() -> String` | `FpsController` (R1) | Returns `prompt_text` if non-empty; otherwise returns `""` and warns once per `interactable_id`. The raw id is never a prompt. |
| `request_interaction(interactor: Node = null) -> bool` | `FpsController` (R1) or isolated test runner | Validates `can_interact()`. If valid, emits `interaction_requested(interactable_id, interactor)` and returns `true`; otherwise returns `false` without emitting. |

### 2.1 Telling the player apart from NPCs

`WorldInteractable.PLAYER_GROUP` (`&"player"`) is the group the first-person body joins on `_ready`. Employees, clients and pedestrians are `CharacterBody3D` too, so a world prop that reacts to the body itself must test the group, never the class: a door counts only the player's body in its passage (T-325, A20-010), and an NPC walking through never opens, closes or blocks it. The same group test applies to office room volumes (`player_entered_room` / `player_left_room`), the canyon kill plane (only the player returns to the mounting world's `Spawn`) and a hinged leaf's sweep (T-128).

Hinged doors keep their two prompts in `game/world/environment/model_playtest_door.gd`: `"Abrir o cerrar puerta"` normally, `"Sal del marco para cerrar"` while the door is open and the player stands in its passage, so a door that refuses to close says why. A locked door shows its purchase prompt instead of both. A hinged door never starts swinging through the player: while the player stands in a leaf's sweep it refuses to move, and `"Apártate de la puerta"` shows for 1.5 s. A door that `open_for_staff()` opened closes again `STAFF_CLOSE_DELAY` (1.5 s) after the last call, once the player is out of the passage and the sweep; a door the player opened stays as the player left it.

### 3. First-person controller inputs (`FpsController` in `game/app/player/fps_controller.gd`)

#### InputMap actions consumed (defined in `project.godot` by `#31` / R1-02)

| Action / Event | Type | Owner | Required / Optional | Description |
|---|---|---|---|---|
| `move_forward`, `move_backward`, `move_left`, `move_right` | `InputEventAction` | R1 (`project.godot`) | **Required** | Horizontal movement plane input relative to controller yaw. |
| `run` | `InputEventAction` | R1 (`project.godot`) | Optional | Sprints at `run_speed` while grounded and not moving backward. With `set_hold_toggle(true)` one press starts the sprint and the next (or stopping) ends it. |
| `jump` | `InputEventAction` | R1 (`project.godot`) | Optional | Starts a jump from the ground at `jump_speed` and emits `jumped`. A press up to `0.1` s after leaving the floor (coyote time) or `0.1` s before landing (jump buffer) still jumps; one jump spends both. In the air the run or walk speed chosen at takeoff is kept and horizontal velocity changes at most `12` m/s² (`AIR_ACCELERATION`). |
| `InputEventMouseMotion` / `look_left`, `look_right`, `look_up`, `look_down` | Mouse motion / `InputEventAction` | R1 (`project.godot`) | **Required** | Yaw rotation on the `CharacterBody3D` and clamped pitch rotation on the camera pivot. The stick/keys turn in `_process` (frame delta) at `key_look_speed * pad sensitivity * strength^2` rad/s, so a full tilt keeps `key_look_speed`. |
| `interact` | `InputEventAction` | R1 (`project.godot`) | **Required** | Triggers `request_interaction(self)` on the currently focused `WorldInteractable`, or starts a hold interaction when the target defines `hold_seconds > 0`. |
| `use_item` | `InputEventAction` | R1 (`project.godot`) | Optional (forwarded/handled at composition level) | Uses or activates the currently equipped quick-slot item in `game/app/session/`. |
| `open_phone`, `pause` | `InputEventAction` | R1 (`project.godot`) | Optional (forwarded/handled at composition level) | Shortcut intents routed by R1 to toggle R4 overlays and controller input state. |

#### Controller configuration & runtime control (`FpsController`)

| Name / Method | Type | Owner | Required / Optional | Default (Provisional) | Description |
|---|---|---|---|---|---|
| `move_speed` | `float` (`@export`) | R1 / R5 | Optional | `4.5` (m/s) | Provisional horizontal walking speed until R5 specifies movement feel. |
| `run_speed` | `float` (`@export`) | R1 / R5 | Optional | `7.0` (m/s) | Provisional sprint speed while `run` is held. |
| `jump_speed` | `float` (`@export`) | R1 / R5 | Optional | `3.7` (m/s) | Provisional vertical jump impulse; about a 0.7 m apex at 9.8 m/s² gravity (was `2.7`, a 0.37 m hop). |
| `mouse_sensitivity` | `float` (`@export`) | R1 / R5 | Optional | `0.001` (rad/px) | Provisional mouse look sensitivity (`DEFAULT_MOUSE_SENSITIVITY`). |
| `key_look_speed` | `float` (`@export`) | R1 / R5 | Optional | `2.0` (rad/s) | Provisional look speed for secondary `look_*` key actions. |
| `max_pitch_degrees` | `float` (`@export`) | R1 / R5 | Optional | `85.0` (deg) | Pitch clamp above/below the horizon. |
| `invert_look_y` | `bool` (`@export`) | R1 | Optional | `false` | Inverts vertical look when `true`. |
| `interaction_distance` | `float` (`@export`) | R1 / R5 | Optional | `2.5` (m) | Default raycast reach along the camera forward axis (`-Z`). Targets without `interaction_max_distance` metadata must be within this distance; targets declaring `interaction_max_distance` (up to `MEETING_INTERACTION_DISTANCE = 8.0` m) use their per-target reach without changing `interaction_distance`. |
| `input_enabled` | `bool` (`@export`) | R1 | Optional | `true` | Controls whether movement, camera look, and raycast interaction processing are active. |
| `set_input_enabled(enabled: bool) -> void` | Method | R1 (`game/app/`) | **Required** | — | Enables or disables player locomotion/look and updates mouse capture mode (`MOUSE_MODE_CAPTURED` vs `MOUSE_MODE_VISIBLE`) when R4 modal UI opens or closes. |
| `ignore_interaction(body: CollisionObject3D, ignored: bool) -> void` | Method | R1 (`game/app/`) | Optional | — | Adds or removes a persistent ray exception tracked by ObjectID/RID. |
| `clear_interaction_exceptions() -> void` | Method | R1 (`game/app/`) | Optional | — | Removes every exception previously added via `ignore_interaction()` (even if a collider was freed) without removing the controller's own self exception. |
| `get_interaction_exception_count() -> int` | Method | R1 / tests | Optional | — | Returns the number of currently tracked interaction exceptions. |
| `sit_at(seat_pose: Transform3D, eye_height := 1.15, swivel: Node3D = null, furniture: Node3D = null) -> void` / `stand_up() -> void` | Methods | R1 (`game/app/`) | Optional | — | Places the controller in a seated pose (with optional swivel chair pivot and furniture reference) or stands up. Also exposes `is_seated()`, `is_sitting_on(furniture)`, and `get_seated_furniture()`. |
| `lie_on_bed(pose: Transform3D, eye_height := 0.16) -> void` / `wake_up() -> void` / `set_sleeping(active: bool) -> void` | Methods | R1 (`game/app/`) | Optional | — | Enters/exits bed sleep pose with look/movement disabled. Also exposes `is_lying()` and `is_sleeping()`. |
| `look_at_world(world_point: Vector3) -> void` / `turn_to_world(world_point: Vector3, seconds := 0.55) -> void` | Methods | R1 (`game/app/`) | Optional | — | Aims yaw/pitch directly or eased via tween toward a world point. |
| `set_field_of_view(degrees: float) -> void` / `set_run_fov_active(active: bool) -> void` / `set_invert_look_y(enabled: bool) -> void` | Methods | R1 (`game/app/`) | Optional | — | Applies options FOV (horizontal degrees: the player camera uses `KEEP_WIDTH`, default 90, slider 70-110), sprint FOV multiplier state, and Y-axis look inversion. Read-only getters: `get_configured_field_of_view()`, `get_field_of_view()`, `is_run_fov_active()`, `get_head_pitch()`, `is_running()`. |
| `set_pad_sensitivity(value: float) -> void` / `set_hold_toggle(enabled: bool) -> void` | Methods | R1 (`game/app/`) | Optional | `1.0` / `false` | Pad look multiplier (clamped to `0.25`-`3.0`) and the «Alternar en vez de mantener» mode: run and the interact hold start on one press and end on the next. Getters: `get_pad_sensitivity()`, `is_hold_toggle()`. |
| `try_interact() -> bool` / `has_interaction_focus() -> bool` / `get_focused_interactable() -> WorldInteractable` / `get_focused_prompt_price() -> int` / `reset_pose(spawn: Transform3D) -> void` / `snap_view_smoothing() -> void` | Methods | R1 (`game/app/`) | Optional | — | Focus queries (the focused target is limited to the interaction reach), programmatic interaction trigger, full pose reset, and clearing the head's view smoothing offset before the caller places the camera by hand. |

## Outputs, events, and signals

### 1. Signals emitted by `WorldInteractable` (`game/core/interaction/world_interactable.gd` / `game/world/interactables/`)

| Signal signature | Emission condition | Ordering guarantee | Consumers (wired by R1) |
|---|---|---|---|
| `interaction_requested(interactable_id: StringName, interactor: Node)` | Emitted synchronously inside `request_interaction(interactor)` when `can_interact()` is `true`. | Emitted immediately before `FpsController.interaction_triggered` when activated via the player raycast, or standalone when invoked directly in R3 isolated scene tests (`#53`). | R3 local visual feedback (optional), R1 composition root (`game/app/`), which routes the intent to R2 (`gameplay`) and R4 (`presentation`). |

### 2. Signals emitted by `FpsController` (`game/app/player/fps_controller.gd`)

| Signal signature | Emission condition | Ordering guarantee | Consumers (wired by R1) |
|---|---|---|---|
| `interactable_focused(interactable_id: StringName, interaction_kind: StringName, prompt_text: String)` | Emitted once when the interaction raycast transitions from no target (or a different target) to a valid `WorldInteractable` where `can_interact() == true`. | If switching directly from target `A` to target `B`, `interactable_unfocused(A)` is emitted strictly before `interactable_focused(B, ...)`. | R1 connects this to R4's HUD prompt display to show the interaction hint. |
| `interactable_unfocused(interactable_id: StringName)` | Emitted once when the previously focused `WorldInteractable` leaves the raycast, becomes disabled (`can_interact() == false`), or `FpsController.set_input_enabled(false)` is called. | Always precedes any subsequent `interactable_focused` emission. | R1 connects this to R4's HUD prompt display to hide the interaction hint. |
| `interaction_triggered(interactable_id: StringName, interaction_kind: StringName, target: Node)` | Emitted when `input_enabled == true`, the player presses `interact`, and the currently focused `WorldInteractable.request_interaction(self)` returns `true`; also emitted with `(&"stand", &"stand", seat_target)` when `stand_up()` leaves a seat. | Emitted immediately after `target`'s `interaction_requested(interactable_id, self)` signal finishes firing (or after standing up). | R1 connects this in `game/app/` to dispatch domain commands to R2, audio cues (`AudioDirector.bind_avatar`), and/or open diegetic views in R4. |
| `walked(distance: float)` | Emitted during grounded movement with horizontal distance traveled (m). | Per physics step while moving on supported ground. | R1 forwards to audio footstep cadence (`AudioDirector.notify_walked`) and mission tracking. |
| `looked(amount: Vector2)` | Emitted when view rotation changes via mouse or keyboard look (radians, yaw + pitch). | Per non-zero view rotation. | R1 forwards to mission look-around objectives. |
| `jumped` | Emitted when the player starts a jump from supported ground. | Once per jump impulse. | R1 / mission or audio consumers. |

### 3. Who connects the signals (Composition responsibility)

- **R1 (`game/app/`) owns all cross-module connections:**
  1. **Controller focus → HUD (R1 → R4):** R1 connects `FpsController.interactable_focused` and `FpsController.interactable_unfocused` to the public HUD prompt methods exposed by R4 under `PresentationMount`.
  2. **Interaction intent → Domain & Views (R1 → R2 / R4):** R1 connects `FpsController.interaction_triggered` (and/or environment-level `interaction_requested` signals registered under `WorldMount`) to the corresponding R2 domain APIs (e.g., starting a work session on `&"computer"`, sleeping on `&"bed"`) and R4 presentation screens (e.g., opening the computer desktop or phone overlay on `&"computer"` / `&"phone"`).
  3. **Modal UI state → Controller lock (R1 ↔ R4):** When R4 opens a modal screen (computer, phone, sawing minigame, pause menu), R1 calls `fps_controller.set_input_enabled(false)` so the player cannot walk or trigger background 3D objects while using a 2D interface, and restores `fps_controller.set_input_enabled(true)` when the modal closes.

## Invariants

1. **No domain logic in 3D props or controller:** Neither `WorldInteractable` nor `FpsController` may read or mutate player well-being bars, money, contracts, or progression state. They only report spatial focus and interaction intents.
2. **Non-empty identifier requirement:** Every interactive object in `game/world/interactables/` must have a non-empty `interactable_id: StringName`. Initial canonical identifiers for Sprint 2 (`#53`) are:
   - `&"computer"` (workstation desk computer)
   - `&"phone"` (player/desk smartphone pickup or trigger)
   - `&"bed"` (apartment bed to end the day / sleep)
   - `&"door"` (apartment exit/entry door)
3. **Focus pairing invariant:** Every `interactable_focused(id, ...)` emission is eventually paired with a matching `interactable_unfocused(id)` before another target can be focused or when controller input is disabled.
4. **No autoloads:** Neither `FpsController` nor `WorldInteractable` is registered as an autoload singleton (`docs/adr/0003_fps_controller_and_world_interaction.md`).
5. **No cross-module SceneTree path coupling:** `game/world/` never calls `get_node()` into `game/presentation/` or `game/gameplay/`, and `FpsController` interacts only with physics colliders implementing the `WorldInteractable` contract.

## Allowed dependencies

- `game/core/interaction/` (R1) may depend only on Godot built-in classes (`Node`, `CollisionObject3D`, `Area3D`, `RayCast3D`, `StringName`).
- `game/world/interactables/` (R3) may depend on `res://game/world/...` and `res://game/core/interaction/...`. It must **not** reference `res://game/app/`, `res://game/gameplay/`, or `res://game/presentation/`.
- `game/app/player/` (R1) may depend on `res://game/app/...` and `res://game/core/interaction/...`.
- `tools/validate_structure.py` enforces these import boundaries automatically in CI.

## Lifecycle

1. **Creation:**
   - R3 instantiates or places interactive prop scenes (`computer.tscn`, `phone.tscn`, `bed.tscn`, `door.tscn`) inside environment scenes (or standalone in R3's test scene).
   - R1 instantiates `fps_controller.tscn` inside `WorldMount` (or standalone in R1's controller test scene).
2. **Configuration / Injection:**
   - Each R3 prop exports its `interactable_id`, `interaction_kind`, and provisional `prompt_text` in the inspector.
   - R1 connects `FpsController` signals (`interactable_focused`, `interactable_unfocused`, `interaction_triggered`) and any world prop signals in the composition root (`game/app/`).
3. **Use:**
   - During `_physics_process`, when `input_enabled == true`, `FpsController` updates movement and resolves the first enabled `WorldInteractable` along its `RayCast3D` within that target's allowed reach (`maxf(interaction_distance, interaction_max_distance)` when the metadata is positive, otherwise `interaction_distance`). Non-interactable colliders and disabled interactables are skipped via temporary ray exceptions for up to `MAX_INTERACTION_RECASTS` (`3`) re-casts and restored immediately after resolution. Focus/unfocus signals emit on state changes.
   - On `interact` action press, `FpsController` calls `request_interaction(self)` on the focused `WorldInteractable`, which emits `interaction_requested` followed by `FpsController.interaction_triggered`.
4. **Release and reset:**
   - Calling `set_input_enabled(false)` immediately clears any active focus (emitting `interactable_unfocused` if a target was focused) and zeroes velocity input.
   - Freeing the active 3D world or controller node cleanly tears down all signals and camera state with zero lingering global state.

## Errors and failures

| Failure condition | Expected module behavior | Consumer response |
|---|---|---|
| `WorldInteractable` has an empty `interactable_id` (`&""`) | `push_warning()` on `_ready()` and `can_interact()` returns `false`; `request_interaction()` returns `false` and emits no signal. | `FpsController` ignores the object as non-interactable; R3 test scene catches the missing ID during verification. |
| `request_interaction()` called while `interaction_enabled == false` | Returns `false` without emitting `interaction_requested`. | `FpsController` does not emit `interaction_triggered`. |
| Raycast hits non-interactable geometry or a disabled interactable | Re-casts up to `MAX_INTERACTION_RECASTS` (`3`) times with temporary exceptions to find an enabled `WorldInteractable` within reach behind it; if none is found, clears focus and emits `interactable_unfocused(previous_id)`. | R4 HUD updates to the resolved target or hides the prompt. |
| `WorldInteractable` has no `prompt_text` | `get_prompt_text()` returns `""` and logs one warning per `interactable_id`; the raw id is never shown. | R4 HUD hides the prompt; a silent hold target still shows its hold bar. |
| Headless execution in CI (`--headless`) | `FpsController` and `WorldInteractable` initialize, process simulated calls (`request_interaction`), and exit cleanly without requiring a physical mouse device or window focus. | Automated smoke and isolated scene tests pass in CI. |

## Acceptance tests

- [ ] **Normal case (Focus & Trigger):** When `FpsController`'s raycast collides with an enabled `WorldInteractable` (`interactable_id = &"computer"`), `interactable_focused(&"computer", ...)` is emitted once; pressing `interact` (or invoking interaction) causes the target to emit `interaction_requested(&"computer", controller)` and the controller to emit `interaction_triggered(&"computer", ..., target)`.
- [ ] **Edge case (Unfocus, Disable, & Empty ID):** Moving the raycast off the target or setting `interaction_enabled = false` emits `interactable_unfocused(&"computer")` once and prevents `interaction_triggered`. A `WorldInteractable` with `interactable_id = &""` logs a warning, returns `can_interact() == false`, and never emits signals.
- [ ] **Module can be reused without the main scene:** R3's interactive props (`#53`) can be instantiated in an isolated `game/world/` test scene and emit `interaction_requested` via `request_interaction()` without `game/app/main.tscn`, `FpsController`, `gameplay`, or `presentation`. Similarly, `FpsController` (`#44`) runs in an isolated test scene without the full apartment or HUD.
- [ ] **Compatible with current consumers:** Signal signatures provide `interactable_id: StringName` and `prompt_text: String` for R4 (`presentation` HUD/views) and `interactable_id: StringName` for R2 (`gameplay` systems) via R1 composition in `game/app/`, while passing `python3 tools/validate_structure.py`.

## Review and consumer sign-off

| Role | Stakeholder | Responsibility in this contract | Review status |
|---|---|---|---|
| **R1 (Tech Lead / Arch)** | `@Cruz1122` | Author & owner of `game/core/interaction/`, `game/app/player/`, and composition wiring in `game/app/`. | Proposed by author (`#32`) |
| **R3 (3D World / Tech Art)** | `@juanDiegoR63` | Producer/consumer in `game/world/interactables/` (`#53`: `computer`, `phone`, `bed`, `door`). Validates exported properties and `interaction_requested` signal. | Pending PR review |
| **R4 (UI/UX & Minigames)** | `@GuzGuz0208` | Consumer in `game/presentation/`. Validates `interactable_focused` / `interactable_unfocused` HUD prompt payload and modal view triggers. | Pending PR review |
| **R2 (Gameplay Engineering)** | `@joseDanielRestrepoOrozco` | Downstream domain consumer in `game/gameplay/` (wired by R1). Validates that `interactable_id` intents cleanly map to domain actions without coupling. | Informed / downstream consumer |
| **R5 (Design, Content & QA)** | `@altamayo02` | Validates that provisional parameters (`move_speed`, `interaction_distance`, `prompt_text`) and canonical object IDs align with the GCD. | Informed / functional validation |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-16 | Initial contract proposal for FPS controller and generic 3D world interaction (`#32`). | TBD (branch `docs/32-fps-controller-and-interaction-contract`) | Pending `@juanDiegoR63` (R3), `@GuzGuz0208` (R4) |
| 2026-12-13 | Align contract with shipped API (`approved` status, `0.001` mouse sensitivity, run/jump/use_item, sit/bed/look/FOV APIs, bounded ray re-cast, per-target `interaction_max_distance`, and `clear_interaction_exceptions`). | `fix/t-119-interaction-ray-reach` | R1 (`@Cruz1122`) |
| 2026-12-13 | A missing `prompt_text` no longer falls back to the id (warns once per id and hides the prompt); adds `PLAYER_GROUP` and the blocked-door prompt rule. | P-32 T-325 | Pending R3, R4 |
| 2026-12-14 | Rooms, the kill plane and the hinged-door sweep test `PLAYER_GROUP`; staff-opened doors close again; adds the sweep refusal prompt. | P-16 T-128 | Pending R3 |
| 2026-12-14 | Pad look sensitivity and curve in `_process`, hold/toggle mode, and the horizontal FOV (`KEEP_WIDTH`, default 90, 1.0 vertical values converted once). | P-38 T-320 | Pending R1 |
| 2026-12-14 | `physics/common/physics_interpolation` is on; the player chain and `AppRoot` stay on live transforms and the player draws its head between the last two physics ticks (yaw/pitch are never delayed); every teleport resets it. | P-38 T-321 | Pending R1 |
| 2026-12-14 | Jump feel: `jump_speed` `3.7`, 0.1 s coyote time and jump buffer, takeoff speed kept in the air with reduced air control. | P-38 T-423 | Pending R1, R5 |
| 2026-12-14 | Per-tick cost: the scene `InteractionRay` is disabled and queried once per tick by the controller (`force_raycast_update` only); the focused collider's children are scanned once per collider; the step-up probe runs only after a wall collision in the same tick. No API change. | P-38 T-225 | Pending R1 |

## Hold interactions

Owned furniture, including the starting house furniture, exposes an optional `hold_seconds` metadata entry. When the focused `WorldInteractable` carries `hold_seconds > 0`, pressing the interaction key starts a hold. Releasing early runs the normal tap interaction. Holding until completion stores the furniture. The mouse click uses the normal tap interaction, as do shop displays.

| Signal | Payload | Meaning |
|---|---|---|
| `hold_started` | `interactable_id: StringName` | The player pressed `interact` on a target with `hold_seconds > 0`. |
| `hold_progress` | `interactable_id: StringName`, `progress: float` | Emitted every frame while holding; `progress` is clamped to `0..1`. |
| `hold_completed` | `interactable_id: StringName`, `interaction_kind: StringName`, `target: Node` | Emitted once when `progress` reaches `1.0`. No `interaction_triggered` follows. |
| `hold_cancelled` | `interactable_id: StringName` | The target lost focus, was disabled, or was removed before completion. |

`is_holding()` and `get_hold_progress()` report the current state. The session composition in `game/app/` tags mounted inventory units with `furniture_unit` and `hold_seconds`.

Options keys (`settings.cfg`, read by `game/app/session`): `pad_sensitivity` (default `1.0`),
`hold_toggle` (default `false`) and `fov` (horizontal degrees, default `90`, range 70-110). A
1.0 file without the first two reads the defaults; its vertical `fov` is converted once at 16:9
(marker key `fov_horizontal`). Menu intents: `pad_sensitivity_change_requested`,
`hold_toggle_change_requested` on the embedded OptionsMenu (Controles and Accesibilidad).

Physics interpolation (T-321): the player sets `physics_interpolation_mode = OFF` on itself and
smooths only the head position between the last two physics ticks, so mouse and stick look keep
zero latency. `reset_pose`, `sit_at`, `stand_up`, `lie_on_bed` and `wake_up` reset it, and any move
made outside a physics tick (a session teleport, the bed tween) is detected and snapped. The
viewmodel rig follows the smoothed camera. `AppRoot` keeps the rest of the world on live
transforms; a physics-driven node opts in with `physics_interpolation_mode = ON` and must call
`reset_physics_interpolation()` after teleporting.
