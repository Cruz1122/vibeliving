# World and 3D representation (R3)

This module owns environment scenes, props, models, materials, animations, and nearby resources. Scenes should be independently openable and testable where practical.

Physical scenes represent objects and emit interactions through a contract; they do not implement contract, economy, or player progression rules.

## Scenes

| Scene | What it is |
|---|---|
| `environment/freelancer_street.tscn` | The playable street (WLD-001): the house, D2, Ntronix and the neighborhood shop on one side; Startup, Enterprise and the parking lot on the other. The plain session (`app_root.tscn`) mounts this one. |
| `environment/model_playtest_map.tscn` | The Playground map mounted by the clean game entry (`game/app/main.tscn`) and the developer scene (`game/app/model_playtest.tscn`): the model-playtest map with the procedural, collision-closed canyon rim, distant mesa layers, a closure at the end of every road (`road_works.gd`: north work zone, south landslide, east bridge with a missing chunk, west broken-down moving truck, each with its own Spanish sign and solid collision) and a deterministic meadow forest (`meadow_forest.gd`, ~370 batched trees with trunk colliders that avoid roads, buildings, spawn, targets and door paths). |
| `buildings/startup_office.tscn` | Empty two-floor office (#127), instanced by the street and openable alone. |
| `buildings/enterprise_office.tscn` | Empty three-floor office (#130), instanced by the street and openable alone. |

## Mounting interface for `game/app/`

The world references only `res://game/world/` paths. The composition root mounts the street and attaches the shared `WorldInteractable` itself.

1. **Spawn.** The street root has a direct `Marker3D` child named `Spawn`. Its origin is at the player's feet on the house floor and its -Z axis faces the door. Copy its global transform to the player.
2. **Interaction targets.** Each node in the group `world_interaction_target` is the `StaticBody3D` the interaction ray reports, on collision layer 1, with three metadata entries. Add a `WorldInteractable` as its direct child with the same values; `WorldInteractable.find_for_collider` resolves a direct child.

| `interactable_id` | `interaction_kind` | `prompt_text` (provisional, R5) | Object |
|---|---|---|---|
| `&"bed"` | `&"sleep"` | `Dormir` | Bed in the house |
| `&"computer"` | `&"workstation"` | `Usar el computador` | Desk with the laptop |
| `&"door_startup"` | `&"portal"` | `Entrar a Startup` | Sliding door of the Startup building |
| `&"door_enterprise"` | `&"portal"` | `Entrar a Enterprise` | Sliding door of the Enterprise building |
| `&"shop_d2"` | `&"shop"` | `Vender en D2` | D2 entrance |
| `&"shop_ntronix"` | `&"shop"` | `Vender en Ntronix` | Ntronix entrance |
| `&"shop_barrio"` | `&"shop"` | `Tienda de barrio` (says it only sells papas; no sell panel) | Counter of the tienda de barrio stand (playtest map only; `neighborhood_shop.gd`). Papas on display at the D2 price (WLD-015, OQ-42) |

3. **Company doors.** `door_startup` and `door_enterprise` are solid until the caller runs `set_open(true)` on the target node (`modules/sliding_door.gd`). The world never decides whether a building was bought (PRG-019).
4. **Rooms.** Each office room is an `Area3D` in the group `world_room` (`buildings/building_room.gd`) with a `room_id`. It emits `player_entered_room(room_id)` and `player_left_room(room_id)` when a `CharacterBody3D` enters or leaves. The ids are `startup_f{0,1}_{front,back}` and `enterprise_f{0,1,2}_{front,back_west,back_east}`.
5. **Station slots.** Each `Marker3D` in the group `world_station_slot` carries a `room_id` and marks free floor for one station: 12 in Startup, 18 in Enterprise, at least one per floor. They are a placement aid for #128, not a rule.
6. **Other spawns.** Markers in the group `world_spawn` carry a `spawn_id` (`&"house"`, `&"startup"`, `&"enterprise"`) for anyone who needs to place the player inside a building.
7. **Environment.** The street owns the only `WorldEnvironment` and the sun. No world scene has a `Camera3D`; the player's camera stays current.

## Kit

- `modules/box_block.gd` draws a box with matching collision. It builds walls, floors, ceilings, facades and blocky props. Set `solid = false` for decoration.
- `modules/stairs_block.gd` draws a flight of steps over one smooth ramp. The first-person controller has no step-up, so every walkable surface is either flush or a ramp under 45 degrees.
- `modules/sliding_door.gd` is a `box_block` whose panel and collision slide aside when open.
- `materials/` is the single material set shared by every scene.

Primitive geometry stands in until the Blender sources (#234) are exported to runtime formats inside this module.

## Verification

```sh
godot --headless --path . -s res://game/world/tests/test_world_scenes.gd
godot --headless --path . -s res://game/world/tests/test_canyon_rim.gd
godot --headless --path . -s res://game/world/tests/test_road_works.gd
godot --headless --path . -s res://game/world/tests/test_meadow_forest.gd
```

The test walks a capsule of the player's size from `Spawn` to every target, casts the 2.5 m interaction ray, pushes into walls, locked doors and the map edge, climbs every staircase, and checks the room signals.
The flat canyon meadow uses the shared lawn palette. Volumetric grass covers the walkable apron, which slopes from 22 to 42 degrees. The rock face exceeds the controller's 45-degree climbing limit.
The canyon test checks apron slopes, closed collision, deterministic terrain and forest, and both mesa layers. It also checks push-and-jump behavior at eight octants and collision coverage at 192 angles.
Procedural meshes must wind triangles clockwise around their outward normal, because Godot draws clockwise triangles as front faces. With the opposite winding, the terrain renders its back faces: it is lit from below, and the slope blend reads flat meadow as dark rock. Both tests enforce this rule.
