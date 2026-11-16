# Composition (R1)

`main.tscn` is the assembly point only. Game rules do not belong here.

- `WorldMount`: mount point for R3's 3D environments and entities.
- `PresentationMount`: mount point for R4's interfaces.
- R2 modules must not refer directly to internal paths in these two branches.
- R1 connects signals and injects dependencies published in module contracts.
- Do not add autoloads by default. Any exception requires an ADR.

## HUD & Vitals Composition Pattern (`app_root.gd`)

`AppRoot` (`res://game/app/app_root.gd`, attached to the root node of `res://game/app/main.tscn`) implements the canonical R1 composition and wiring pattern between the domain state (`R2` vitals) and presentation (`R4` HUD):

1. **Mounting (`mount_hud(hud_node: Node) -> Node`)**:
   - Attaches the HUD root node as a child of `PresentationMount` (`$PresentationMount`).
   - Supports optional `@export var hud_scene: PackedScene` and `@export var vitals_scene: PackedScene` (both defaulting to `null` until `#10` and `#36` merge into `dev`). When both scenes are assigned, `_ready()` instantiates, mounts, and binds them automatically.

2. **Contract-based state injection & signal wiring (`bind_vitals_to_hud(vitals_source: Object, hud_target: Object) -> bool`)**:
   - **Canonical bars**: `&"dopamine"`, `&"sleep"`, `&"stress"`, `&"rumination"`, normalized in `[0.0, 1.0]`.
   - **Initial synchronization**: Reads each bar from `vitals_source` using its published contract getter (`get_bar_value(bar_id: StringName) -> float` or `get_vital(bar_id: StringName) -> float`), clamps the value to `[0.0, 1.0]`, and pushes it to `hud_target.set_bar_value(bar_id: StringName, value: float)`.
   - **Reactive updates**: Connects `vitals_source`'s published change signal (`bar_changed(bar_id: StringName, new_value: float)` or `vital_changed(bar_id: StringName, new_value: float)`) to forward clamped `[0.0, 1.0]` values to `hud_target.set_bar_value(bar_id, value)`.
   - **Clean teardown (`unbind_vitals_from_hud()`)**: Safely disconnects the bound signal when unbinding or exiting the scene tree.

3. **Zero internal SceneTree path rule**:
   - `AppRoot` interacts only with the root contract of `vitals_source` and `hud_target`.
   - Neither `AppRoot`, `R2`, nor `R4` may call `get_node()` into another module's internal children.
