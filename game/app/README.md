# Composition (R1)

`boot.tscn` is what the engine opens (`run/main_scene`): a light scene that plays the 3D opening (`presentation/menus/scripts/boot_intro.gd`) while it loads `main.tscn` on a worker thread, then switches the tree to it with `change_scene_to_packed`, so `reload_current_scene` reloads the game. `tools/validate_structure.py` checks that pairing. `main.tscn` is the production composition root: it keeps the Playground map and visual profile but uses a clean `AppRoot` instead of developer-playtest seeding. It opens the title menu with physical screens enabled; a new game starts at −80 lucas with no test inventory and follows normal character creation and intro. `model_playtest.tscn` preserves the separate developer setup with test money, extra products, and the intro skipped; `office_playtest.tscn` builds on it. `app_root.tscn` remains the plain composition scene; session tests use it.

- `WorldMount`: mount point for R3's 3D environments and entities.
- `PresentationMount`: mount point for R4's interfaces.
- R2 modules must not refer directly to internal paths in these two branches.
- R1 connects signals and injects dependencies published in module contracts.
- Do not add autoloads by default. Any exception requires an ADR.

## HUD & Vitals Composition Pattern (`app_root.gd`)

`AppRoot` (`res://game/app/app_root.gd`, attached to the root node of `res://game/app/app_root.tscn`) implements the canonical R1 composition and wiring pattern between the domain state (R2 vitals, [`gameplay_vitals.md`](../../docs/contracts/gameplay_vitals.md)) and presentation (R4 HUD, [`presentation_hud.md`](../../docs/contracts/presentation_hud.md)):

1. **What `app_root.tscn` assembles**:
   - `@export var hud_scene: PackedScene` points to R4's public scene `res://game/presentation/hud/hud.tscn`. `_ready()` instantiates it, mounts it, and binds it to the player's state.
   - `AppRoot` owns one `VitalsState` for the player's worker and exposes it through `get_player_vitals() -> VitalsState`. The vitals module publishes a class, not a scene, so there is nothing to instance from a `PackedScene`.
   - `SessionFlow` asks `WellbeingCycle` to initialize the bars for a new game. Continue refreshes the same HUD from the restored providers.

2. **Mounting (`mount_hud(hud_node: Node) -> Node`)**:
   - Attaches the HUD root node as a child of `PresentationMount` (`$PresentationMount`).

3. **Contract-based state injection & signal wiring (`bind_vitals_to_hud(vitals_source: Object, hud_target: Object) -> bool`)**:
   - **Canonical bars**: `&"dopamine"`, `&"sleep"`, `&"stress"`, `&"rumination"`, normalized in `[0.0, 1.0]`.
   - **Initial synchronization**: Reads each bar with `get_bar_value(bar_id)` and pushes it to `hud_target.set_bar_value(bar_id, value)`.
   - **Reactive updates**: Connects the canonical six-field `value_changed` signal and forwards `affected_bar_value` for `affected_bar_id`. Events with an empty `affected_bar_id` (attribute changes) do not reach the HUD.
   - **Effective capacity**: When the provider has `get_bar_capacity(bar_id)`, values are clamped to `[0.0, capacity]`. The capacity itself is forwarded through `set_bar_capacity(bar_id, capacity)` only to a HUD that has that method. R4's HUD has it (`Hud.set_bar_capacity`, which shows the padlock and the capped segment), so it receives both values and capacity.
   - **Stub compatibility**: A provider without `value_changed` may still emit the two-argument `bar_changed(bar_id, new_value)` or `vital_changed(bar_id, new_value)` (and expose `get_vital(bar_id)` instead of `get_bar_value`). R4's `BarStateStub` uses `bar_changed`.
   - **Clean teardown (`unbind_vitals_from_hud()`)**: Disconnects the bound signal when unbinding, rebinding, or exiting the scene tree.

4. **Zero internal SceneTree path rule**:
   - `AppRoot` interacts only with the root contract of `vitals_source` and `hud_target`.
   - Neither `AppRoot`, `R2`, nor `R4` may call `get_node()` into another module's internal children.


## Playable session

`SessionFlow` mounts the Freelancer street, the FPS player, and the title,
phone, timing, shop, and cinematic scenes. `GameSession` owns the clock and
autosave. The domain owns the rules for contracts, balance, staff, tools, and
progression.

Use WASD and the mouse to explore, Shift to run, Space to jump, and E to
interact. Use the selected object with F. Open the phone with P and the inventory
with Tab. Accept and deliver contracts in
Mensajes. Use the laptop and press Enter inside the timing zone to add work.
Sleep in the bed to save. Esc opens the pause menu in exploration.

Startup and Enterprise unlock at their street doors. Buy a computer in
Ntronix, place it at a marked office position with F, and configure the tool and
employee in Crews. The office positions come from the world scenes.

`SessionFlow` also plays the narrative scenes of
`game/content/narrative/scene_triggers.md` (#154). The intro (S01) and El
Aserrador (S04) share the story cinematic; S04 plays at the first contract
acceptance after a night's sleep and leads into the first negotiation (S05) in
the same meeting. One sequence plays at a time and blocks the player; closes
from screens that are no longer on top are ignored. `RunMilestones` saves the
scenes and helps in the `milestones` section.

Run the integrated path with:

```bash
godot --headless --path . -s res://tests/integration/test_freelancer_run.gd
```

## Office work playtest

`office_playtest.tscn` is the model playtest with Startup already owned. One employee is hired, seated at a desk with its chair and laptop, paid for the current day, and one active contract is waiting in Crews. Open the phone, Crews, the team row, and Asignar on that employee.

```bash
tools/run_game.sh res://game/app/office_playtest.tscn
godot --headless --path . -s res://tests/integration/test_office_playtest_scene.gd
```
