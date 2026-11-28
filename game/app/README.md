# Composition (R1)

`main.tscn` is the assembly point only. Game rules do not belong here.

- `WorldMount`: mount point for R3's 3D environments and entities.
- `PresentationMount`: mount point for R4's interfaces.
- R2 modules must not refer directly to internal paths in these two branches.
- R1 connects signals and injects dependencies published in module contracts.
- Do not add autoloads by default. Any exception requires an ADR.

## HUD & Vitals Composition Pattern (`app_root.gd`)

`AppRoot` (`res://game/app/app_root.gd`, attached to the root node of `res://game/app/main.tscn`) implements the canonical R1 composition and wiring pattern between the domain state (R2 vitals, [`gameplay_vitals.md`](../../docs/contracts/gameplay_vitals.md)) and presentation (R4 HUD, [`presentation_hud.md`](../../docs/contracts/presentation_hud.md)):

1. **What `main.tscn` assembles**:
   - `@export var hud_scene: PackedScene` points to R4's public scene `res://game/presentation/hud/hud.tscn`. `_ready()` instantiates it, mounts it, and binds it to the player's state.
   - `AppRoot` owns one `VitalsState` for the player's worker and exposes it through `get_player_vitals() -> VitalsState`. The vitals module publishes a class, not a scene, so there is nothing to instance from a `PackedScene`.
   - No initial bar values are set here. They are R5 balance data that the vitals module does not load yet, so every bar starts at the module default (`0.0`).

2. **Mounting (`mount_hud(hud_node: Node) -> Node`)**:
   - Attaches the HUD root node as a child of `PresentationMount` (`$PresentationMount`).

3. **Contract-based state injection & signal wiring (`bind_vitals_to_hud(vitals_source: Object, hud_target: Object) -> bool`)**:
   - **Canonical bars**: `&"dopamine"`, `&"sleep"`, `&"stress"`, `&"rumination"`, normalized in `[0.0, 1.0]`.
   - **Initial synchronization**: Reads each bar with `get_bar_value(bar_id)` and pushes it to `hud_target.set_bar_value(bar_id, value)`.
   - **Reactive updates**: Connects the canonical six-field `value_changed` signal and forwards `affected_bar_value` for `affected_bar_id`. Events with an empty `affected_bar_id` (attribute changes) do not reach the HUD.
   - **Effective capacity**: When the provider has `get_bar_capacity(bar_id)`, values are clamped to `[0.0, capacity]`. The capacity itself is forwarded through `set_bar_capacity(bar_id, capacity)` only to a HUD that has that method. R4's HUD does not have it yet, so today it receives values only.
   - **Stub compatibility**: A provider without `value_changed` may still emit the two-argument `bar_changed(bar_id, new_value)` or `vital_changed(bar_id, new_value)` (and expose `get_vital(bar_id)` instead of `get_bar_value`). R4's `BarStateStub` uses `bar_changed`.
   - **Clean teardown (`unbind_vitals_from_hud()`)**: Disconnects the bound signal when unbinding, rebinding, or exiting the scene tree.

4. **Zero internal SceneTree path rule**:
   - `AppRoot` interacts only with the root contract of `vitals_source` and `hud_target`.
   - Neither `AppRoot`, `R2`, nor `R4` may call `get_node()` into another module's internal children.
