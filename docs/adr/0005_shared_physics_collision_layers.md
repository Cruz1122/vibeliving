# ADR-0005: Shared 3D physics collision layers

- Status: **Proposed, pending pull request review by R1 and R3**
- Date: 2026-12-14
- Owners: **R1 (`@Cruz1122`) and R3 (`@juanDiegoR63`)**
- Related issue: T-230, findings A20-005 and A20-009

## Context

Room and door areas use the default physics mask. They overlap static wall bodies even though their callbacks use character bodies. Facade and roof meshes also receive one physics body and one sun-occlusion body.

The player controller is in `game/app/`. NPC character bodies and room geometry are in `game/world/`. Both modules need the same collision bits without importing each other.

## Decision drivers

- Room and door areas must query characters without pairing with static walls.
- Character bodies must keep their existing collisions with world geometry and other characters.
- Static shell geometry must use one body for physics and sun occlusion.
- Both `app/` and `world/` must read one definition of the shared bits.
- The layer definitions must have no scene-tree lifecycle or mutable state.

## Considered options

### Repeat layer bits in each script

This avoids a shared module. It repeats values across the player, NPCs, rooms, doors, and shell collision code. A future bit change could leave one caller behind.

### Put the layer bits in `game/world/`

This keeps world configuration local. The player controller would need to import `world/`, which crosses the module boundary.

### Keep shared constants in `game/core/physics/`

Both modules can preload one stateless script. This follows the core rule for shared mechanisms and keeps layer assignments out of scene-tree wiring.

## Decision

Add `game/core/physics/collision_layers.gd` with these bit values:

- `STATIC_WORLD` has mask value 1.
- `SUN_OCCLUSION` has mask value 2.
- `CHARACTERS` has mask value 4.

Character bodies keep `STATIC_WORLD` and add `CHARACTERS`. Their collision masks stay on `STATIC_WORLD`. Room and door passage areas query `CHARACTERS` only. Wall shell bodies use `STATIC_WORLD` and `SUN_OCCLUSION` on one collision body. Existing box shapes stay box shapes. Imported wall meshes use one concave shape with backface collision disabled, preserving the previous one-sided collision behavior.

The script is not an autoload. `app/` and `world/` preload it where needed.

## Consequences

- Room and door areas no longer test static walls.
- Character-to-world and character-to-character collisions keep their existing layer 1 behavior.
- Every `CharacterBody3D` that should trigger room or door passage areas must include `CHARACTERS` in its collision layer.
- Sun occlusion and physical wall collision use one body per wall mesh.
- The layer bits are shared code and stay independent of game state.

## Risks and follow-up

- A future change to the physics layer layout must update the constants and collision tests together.
- Future room and door test fixtures must assign `STATIC_WORLD | CHARACTERS` to synthetic character bodies.
- Two-sided shell collision stays out until a headless walk covers every map door and staircase.

## Rollback

Restore the wall collision builder to separate physics and sun-occlusion bodies. Restore room and door masks to the previous world mask. Remove the shared constants after all references are gone.
