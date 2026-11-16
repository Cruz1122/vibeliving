# Shared infrastructure (R1)

Keep this directory minimal: add a shared mechanism only when two or more real modules need it and an ADR + contract justify it.

Do not create a `GameManager`, `EventBus`, service container, or generic classes preemptively. Document a real need in an ADR and define an interface before adding one.

## Current shared mechanisms

- `interaction/world_interactable.gd` (`WorldInteractable`): stateless 3D interactable primitive shared between `game/world/interactables/` (R3) and `game/app/player/` (R1), justified by [ADR-0003](../../docs/adr/0003_fps_controller_and_world_interaction.md) and defined in [`docs/contracts/world_interaction.md`](../../docs/contracts/world_interaction.md).

