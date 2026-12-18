# Module contract: presentation_inventory

New furniture placements must fit entirely inside the Freelancer home, Startup office, or Enterprise office. The world placement preview rejects street surfaces, stores, balconies, and roofs; previously saved placements are not moved automatically.

The preview's clearance check ignores characters (the player and any NPC `CharacterBody3D`); walls, solid props and other furniture still block it, and the support probes sample the floor under the model's real footprint (its AABB centre), not its node origin.

A chair preview (`silla`, `silla_gaming`) within 1.5 m of a table (`mesa_reuniones`, `escritorio`) on the same floor turns to face that table's closest edge; the player's quarter turns apply on top. Far from any table it keeps the player's view yaw.

A red preview names its reason through `FurniturePlacement.reason` (`&"floor"`, `&"wall"`, `&"outside"`, `&"collision"`; checked in that order, a wrong surface first). The session shows it as "Suelo: …", "Pared: …", "Fuera de la habitación: …" or "Colisión: …". A confirmation on a red preview emits `rejected(reason)` and plays the `ui_error` cue.

Placed furniture that holding interact stores (0.8 s) says "Mantén E · Guardar" in its prompt. The beds are never stored by holding (UX-D8). The work computers (`computer_*`) are: a tap opens them, and holding stores them so a desk can be cleared. Releasing F on an office desk before the assign hold performs `use_item`, the action it shares F with.

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/inventory/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (the in-game inventory, `game/app/session/session_flow.gd`). State sources, always through R1: R2 (`@joseDanielRestrepoOrozco`) inventory and counts; R3 (`@juanDiegoR63`) item models.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`); functional validation R5 (`@altamayo02`)**
- Design reference: **request of the user of 7/12 (inventory in the style of Minecraft / Roblox, owned items in 3D); the quick access of `presentation_hud.md` (#136, OQ-44)**

## Single responsibility

`inventory.tscn` is the **inventory screen**: a grid of glass hexagons in the look of the HUD quick access and balance (6 columns, at least 4 rows, empty slots shown, faint) where each owned item turns slowly as a small 3D model inside a glass tinted with its colour, the HUD count chip `×4` on the lower right edge when there is more than one unit, the item name in a floating tip on hover or focus, a details pane without a box (the model in a large glass heptagon tinted with the item, name, `Cantidad: ×N`, short description) with the actions as glass buttons of different symmetric figures, **Colocar en el mundo** (green chevron) and **Guardar en inventario** (blue octagon), a hotbar row in the exact format of the HUD quick access (glass figures by distance to the marked slot, item tint, slow turn, keycaps), and **Cerrar** (neutral glass pill). Focus rings follow each figure (`inventory_shape_ring.gd`), not its box. Every key is shown as a keycap (`theme/scripts/key_cap.gd`): **F** (or **RT** on gamepad) Colocar en el mundo, **G** Guardar en inventario, **Tab** / **Esc** Cerrar, **1**-**4** assign.

It **displays** what it receives and **emits intents**. The selection inside the grid is local view state (which item the details show), not domain state.

**Out of scope:** owning the items, counts or hotbar; deciding whether an item can be placed; placing it in the world or picking it up (R1, R2, R3); opening the screen, the mouse mode, pausing, disabling the FPS controller.

## Inputs

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/inventory/inventory.tscn` |
| Root node type | `Control`, full-rect anchors, theme `vibeliving_theme.tres`. It dims the screen and blocks the mouse. |
| Dependencies required to open | None. Opens standalone, empty ("No tienes objetos."). |

Methods may be called before the node is in the tree; the state is shown on `_ready`.

| Method | Caller | Effect |
|---|---|---|
| `set_items(items: Array) -> void` | R1, from the inventory state | Items in display order. Each `Dictionary`: `id: StringName` (required), `display_name: String`, `description: String`, `count: int` (units in the inventory, not out in the world), `placeable: bool`, `placed: bool` (at least one unit is out in the world), `model: Resource` (a `Mesh` or a `PackedScene` whose root is a `Node3D`, or `null`), `stand_flat: bool` (optional: stands flat bags like Papas upright toward the camera), `color: Color` (optional: tints its hotbar glass; by default from the model). Slots show only 3D models and never draw a 2D icon or fallback letter when `model` is absent. Entries without id, repeated ids or non-dictionaries are skipped with a warning; an invalid model is ignored. More than 24 items add whole rows and the grid scrolls. The selection is kept while its item is there (including an explicit empty selection `&""` once items are loaded); when the selected item leaves or the first items arrive, it moves to the first item. |
| `set_hotbar_size(count: int) -> void` | R1, before `add_child` | Number of hotbar slots (1-9, default 4), so the hotbar mirrors the HUD quick access (the game has 4). Ignored with a warning once the screen is in the tree. Keys `1`-`count` assign. |
| `show_status(text: String) -> void` | R1 | Writes a short message in the details description (for example why an item could not be stored) until the next refresh. |
| `set_hotbar(ids: Array) -> void` | R1 | Item ids of the hotbar slots in key order; `&""` or a missing entry is an empty slot ("Vacío"). Ids not among the items show as empty. |
| `select_item(item_id: StringName) -> void` | R1 (optional), tests | Selects an item, `&""` none. Unknown ids are ignored with a warning. |
| `set_reduce_motion(on: bool) -> void` | R1, from the options | Stops the turning models. |
| `get_selected_item()`, `get_item_ids()`, `get_hotbar()` | Tests, R1 diagnostics | Current state. |
| `get_slot(i)`, `get_slot_count()`, `get_hotbar_slot(i)`, `get_detail_name()`, `get_detail_count_text()`, `get_detail_description()`, `get_detail_preview()`, `is_place_enabled()`, `is_store_enabled()`, `get_tip_text()` | Tests | Visual state exposed for headless tests. |

**Colocar en el mundo** is enabled when the selected item has `placeable` and `count > 0` (even if another unit is placed); **Guardar en inventario** when it is `placed`. R1 keeps one entry per product: storing brings back the placed unit closest to the player. Both are disabled with nothing selected.

## Outputs (intent signals)

| Signal | When |
|---|---|
| `hotbar_assign_requested(slot: int, item_id: StringName)` | The player dragged an item onto hotbar slot `slot` (0-3), pressed `1`-`4` with an item selected, or clicked a hotbar slot with an item selected. Attempting to assign with nothing selected emits nothing and shows a status hint in the details pane. Right click on a hotbar slot sends `item_id = &""` (clear). The view does not change its hotbar: R1 answers with `set_hotbar` (and, if it wants, the same in the HUD). Keeping an item on only one slot is R1's rule. |
| `place_requested(item_id: StringName)` | "Colocar en el mundo" (button, `F`, or gamepad `RT` via `use_item`, only while it is enabled) for the selected item. R1 places it and sends `set_items` again (`placed`, `count`). |
| `store_requested(item_id: StringName)` | "Guardar en inventario" (button or `G`, only while it is enabled) for the selected item. |
| `close_requested()` | "Cerrar", the `Tab` key or `ui_cancel` (Esc). R1 hides or frees the screen. |

## Input and navigation

- Keys `Tab` (`inventory`), `use_item` (`F` / gamepad `RT`), `inventory_store` (`G`), `quick_1`-`quick_4` and `ui_cancel` are read in `_input` only while the screen is visible. R1 should call `Hud.set_quick_access_input_enabled(false)` while it is open, so the HUD does not also change its slot.
- Keyboard and gamepad move the focus through the grid with the `ui_*` actions; focus selects. The selected item's slot takes the focus when the screen is shown. Every button uses the theme's single 2 px focus ring (`focus_ring.gd`).

## Look and performance

- Palette only (`palette.gd`): grid slots are glass hexagons (`hud_quick_shape.gd`) tinted like the hotbar; empty slots faint and neutral; the selected slot gets the strong glass and grows to 112 %, like the HUD selection. The panel and the plates are translucent glass with a faint light rim; labels without a plate get the HUD balance's dark outline. There is no drag hint text under «Acceso rápido». The hotbar uses the HUD glass figures (`hud_quick_shape.gd`): the slot holding the selected item is the circle and grows to 120 %, the others take the heptagon, hexagon, pentagon or rhombus of their distance to it (all neutral hexagons when none is marked), morphing when it changes; the glass is tinted with the item's `color` (optional item field), else its model's main material, else its icon; empty slots are neutral.
- Each slot with a model renders it in its own small `SubViewport` (96 px in the grid, 80 px in the hotbar, 192 px in the details), with its own 3D world, camera and lights, drawn once when the model changes; only the details preview of the selected item turns, re-rendering at most 12 times per second and only while visible: the HUD `set_slot_preview` technique (same framing for any scale or origin, furniture keeps its authored orientation, Papas is stood upright, linear light). Slots without a model have no `SubViewport`; a closed (hidden) inventory does not turn or re-render anything.
- The screen keeps one size whatever the description (three lines, then an ellipsis) and fits centered at 1920x1080, 2520x1080 and 1920x1200.

## Integration (R1)

```gdscript
var inventory: Control = preload("res://game/presentation/inventory/inventory.tscn").instantiate()
presentation_mount.add_child(inventory)
inventory.set_items(owner.items_for_view())      # models injected from game/world/
inventory.set_hotbar(owner.hotbar_ids())
inventory.hotbar_assign_requested.connect(owner.assign_hotbar)   # answers with set_hotbar
inventory.place_requested.connect(owner.place_item)              # answers with set_items
inventory.store_requested.connect(owner.store_item)
inventory.close_requested.connect(func() -> void: inventory.visible = false)
```

## Tests

`game/presentation/inventory/tests/test_inventory.gd` covers items and empty slots, invalid entries, count badge, selection (including explicit empty selection across refreshes), details, enabled actions, the four signals, drag and drop (including real drag preview), keys `1`-`4`, `F`, `G`, `Tab` and `Esc`, right click to clear hotbar slots, empty-selection hotbar hint, focus navigation and the ring, the name tip, the previews (only occupied slots render, grid previews stay still, the details preview turns slowly, reduce motion), many items, layout at three sizes and the playground. `theme/tests/test_one_style.gd` also walks the playground.

## Change log

| Date | Change | PR / branch | Sign-off |
|---|---|---|---|
| 2026-12-14 | T-314: Show a status hint when assigning to the hotbar with nothing selected; keep explicit empty selection across `set_items` refreshes; align docs/contract with `use_item` (`F` / gamepad `RT`); verify real drag preview. Session auto-assigns purchased carried items to the first free quick slot and flashes empty-slot instructions. | feat/t-314-quick-slot-auto-assign | Pending R1, R4 |
| 2026-12-07 | Motion: the opening pops the panel, then the slots and the hotbar one after another; selecting pops the big glass and fades the texts in; glass buttons lift, flash and sweep light on hover; a hotbar slot that receives an item and a changing count pop. `set_reduce_motion` stops all of it. Test helpers `is_opening`, `pop_in`/`is_popping`, `is_sweeping`. | feat/playtest-as-main | Pending R4 |
| 2026-12-07 | In-game integration: R1's session uses this screen instead of the furniture list; `set_hotbar_size` and `show_status`. One entry per product: `count` is the units in the inventory, `placed` that some unit is out; Colocar no longer requires `not placed`. Glass look: hexagon slots, heptagon details, symmetric glass buttons, shape-following focus rings; no drag hint. | feat/playtest-as-main | Pending R4 |
| 2026-12-12 | Hotbar in the new HUD quick access format (figures by distance, item tint, slow turn, keycaps); keycaps on every key; keys `F` (place) and `G` (store); "Cerrar [I]" becomes "Cerrar" with the I and Esc keycaps; optional item field `color`. | r4/hud2 | Pending R1, R5 |
| 2026-12-07 | Initial proposal: Minecraft / Roblox style inventory with 3D items and hotbar. | r4/quickbar | Pending R1, R5 |
| 2026-12-08 | Control remap: right click places, `G` stores, `Tab` / `Esc` closes and `1`-`4` assigns; the hotbar drops the fifth slot. | controls-remap | Pending R1, R5 |
