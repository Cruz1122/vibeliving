# Shared infrastructure (R1)

Add a module here only when two or more real modules need a stable shared mechanism.

Do not create a `GameManager`, `EventBus`, service container, or generic classes preemptively. Document a real need in an ADR and define an interface before adding one.

## Modules

| Folder | Contract or decision | Purpose |
|---|---|---|
| `clock/` | [`core_clock.md`](../../docs/contracts/core_clock.md) | `GameClock`, the single source of game time. R1 composes one instance in `game/app/`. It is not an autoload. |
| `interaction/` | [`world_interaction.md`](../../docs/contracts/world_interaction.md) | `WorldInteractable`, the stateless 3D primitive shared by the world and FPS controller, introduced in [ADR-0003](../../docs/adr/0003_fps_controller_and_world_interaction.md). |
| `physics/` | [ADR-0005](../../docs/adr/0005_shared_physics_collision_layers.md) (proposed) | Collision layer bits shared by `app/` and `world/`. |
| `save/` | [`core_save.md`](../../docs/contracts/core_save.md) | `SaveService`, the single save file. Every module with state registers as a provider. R1 composes one instance in `game/app/`. It is not an autoload. |
| `phone/` | [`core_phone_app_catalog.md`](../../docs/contracts/core_phone_app_catalog.md) | `PhoneAppCatalog`, the canonical player-facing names of the phone apps, read by the phone and by the content copy lint (T-300). Constants only. |

Every `CharacterBody3D` that should be detected by room or door passage areas must include `CollisionLayers.CHARACTERS` in `collision_layer`. Keep `CollisionLayers.STATIC_WORLD` there for world collisions; character collision masks continue to query static world geometry.
