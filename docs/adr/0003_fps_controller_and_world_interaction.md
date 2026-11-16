# ADR-0003 — First-person controller ownership, shared interaction primitives, and non-autoload lifecycle

- Status: **Proposed (pending pull request review by R1, R3, and R4)**
- Date: 2026-11-16
- Owners: **R1 (`@Cruz1122`)**
- Related issues: `#31` (R1-02), `#32` (R1-03), `#44` (R1-06), `#53` (R3-04)

## Context

VibeLiving is played from a first-person perspective inside 3D environments owned by R3 (`game/world/`), starting with the freelancer apartment. The player moves with keyboard input, aims with a first-person camera, sees contextual interaction prompts on the HUD owned by R4 (`game/presentation/`), and activates 3D objects (`computer`, `phone`, `bed`, `door`) to trigger domain transitions owned by R2 (`game/gameplay/`) or diegetic interfaces owned by R4.

Before Sprint 2 implementation begins on the first-person controller (`#44`) and interactive apartment props (`#53`), the team must decide:

1. Where the first-person controller scene and scripts live.
2. Where the shared 3D interaction mechanism lives so both `game/world/` and `game/app/` can reference it without violating `tools/validate_structure.py`.
3. Why the player controller and interaction system are instantiated as regular scene nodes rather than Godot autoload singletons.

## Decision drivers

- **Enforced module boundaries (`tools/validate_structure.py`):** Non-`app` modules may only reference `res://game/<own_module>/` and `res://game/core/`. Specifically, `game/world/` cannot import scenes or scripts from `res://game/app/`, `res://game/gameplay/`, or `res://game/presentation/`.
- **Minimal `game/core/` policy (`game/core/README.md`, ADR-0001):** `game/core/` must remain empty until two or more modules genuinely require a shared mechanism, and any addition must be justified by an ADR and a contract.
- **Independent scene testing:** R1 must test the FPS controller without the full apartment (`#44`), R3 must test interactive props (`computer`, `phone`, `bed`, `door`) without gameplay or UI (`#53`), and CI must run scenes headlessly without global state leaks.
- **No domain logic in world or presentation:** Interactive 3D objects must only report *what* was interacted with; R1 routes that intent to R2 and R4.

## Considered options

### Option 1: Put both the FPS controller and interactable base in `game/app/`

- **Pros:** Keeps `game/core/` completely empty.
- **Cons:** Rejected. `tools/validate_structure.py` forbids `game/world/` from referencing `res://game/app/`. R3's interactive props in `game/world/interactables/` could not use a typed interactable script or resource owned by `game/app/`.

### Option 2: Register the FPS controller or an `InteractionManager` as a global Autoload

- **Pros:** Any node in the SceneTree could access a global `Player` or `InteractionBus` singleton without signal wiring.
- **Cons:** Rejected. Violates ADR-0001 ("Add no autoloads or generic frameworks until a real need justifies them in another ADR") and Godot's official [Autoloads versus regular nodes](https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html) guidelines. An autoloaded 3D player or interaction bus persists across 2D menus, minigames, and headless unit tests, captures mouse input globally when no 3D world is active, and hides dependencies between R3, R4, and R2.

### Option 3 (Selected): Shared interaction primitive in `game/core/interaction/` + concrete FPS controller scene in `game/app/player/` composed as regular nodes

- **Pros:** Satisfies `tools/validate_structure.py` (`world` and `app` both legally reference `core`), keeps player movement/camera assembly under R1's ownership, and preserves isolated scene testing with zero autoloads.
- **Cons:** Requires R1 to wire controller and world signals in the composition root (`game/app/`), which is already R1's primary responsibility under `docs/architecture.md`.

## Decision

1. **Shared interaction contract primitive in `game/core/interaction/` (owned by R1):**
   - Place the reusable interactable target script/component (`res://game/core/interaction/world_interactable.gd`) in `game/core/interaction/`.
   - Both `game/world/interactables/` (R3) and `game/app/player/` (R1) depend on this shared primitive, fulfilling the two-module threshold in `game/core/README.md`.
   - `game/core/interaction/` must contain only stateless or local spatial interaction primitives (target identification, prompt metadata, and interaction signal emission) — never domain state, economy rules, or global event buses.

2. **Concrete first-person controller in `game/app/player/` (owned by R1):**
   - Place the concrete first-person controller scene and script (`res://game/app/player/fps_controller.tscn` and `res://game/app/player/fps_controller.gd`) in `game/app/player/`.
   - The controller is a `CharacterBody3D` containing a `CollisionShape3D`, a head/pivot `Node3D` with a `Camera3D`, and an interaction `RayCast3D` that detects `WorldInteractable` targets and triggers them when the player presses `interact`.

3. **Regular scene node lifecycle (explicitly NOT an autoload):**
   - Neither `FpsController` nor `WorldInteractable` is registered as an autoload in `project.godot`.
   - In the integrated game, R1 instantiates `FpsController` inside `WorldMount` alongside the active R3 environment scene and connects its public signals to R4 (`PresentationMount`) and R2 (`gameplay` nodes).
   - Because its lifecycle is scoped to the active 3D scene branch, unloading the 3D world or running a standalone 2D scene cleanly frees the controller, camera, and mouse capture state.

```mermaid
flowchart LR
    subgraph World["game/world/interactables/ (R3)"]
        Prop["Interactive Prop Scene\n(computer, phone, bed, door)"]
    end

    subgraph Core["game/core/interaction/ (R1)"]
        WI["WorldInteractable\n(interactable_id, interaction_kind, prompt_text)"]
    end

    subgraph App["game/app/ (R1 Composition & Player)"]
        FPS["FpsController (game/app/player/)\nCharacterBody3D + Camera3D + RayCast3D"]
        Root["AppRoot Wiring (game/app/)"]
    end

    subgraph Presentation["game/presentation/ (R4)"]
        HUD["HUD Interaction Prompt\n& Diegetic Views"]
    end

    subgraph Gameplay["game/gameplay/ (R2)"]
        Domain["Domain Systems\n(Contracts, Well-being, Day Cycle)"]
    end

    Prop -->|attaches / extends| WI
    FPS -->|raycast detects & triggers| WI
    WI -->|emits interaction_requested| Prop
    FPS -->|emits interactable_focused / unfocused\n& interaction_triggered| Root
    Prop -->|emits interaction_requested| Root
    Root -->|updates prompt / opens view| HUD
    Root -->|dispatches domain command| Domain
```

## Consequences

- **Benefits:**
  - R3 (`#53`) can immediately build `computer`, `phone`, `bed`, and `door` scenes in `game/world/interactables/` by exporting `interactable_id` and emitting the `world_interaction.md` contract signal without waiting for R2 or R4.
  - R4 can build the HUD interaction prompt consumer (`interactable_focused` / `interactable_unfocused`) and modal view triggers against documented signal signatures.
  - R1 (`#44`) can implement and test `FpsController` in an isolated test scene in headless CI without loading full world or gameplay trees.
  - Static validation (`python3 tools/validate_structure.py`) continues to pass without exceptions.
- **Costs and risks:**
  - R1 must explicitly connect signals when assembling scenes in `game/app/` and manage input/mouse capture state transitions (`set_input_enabled(false)`) when R4 opens modal interfaces (computer, phone, pause menu).
  - Provisional parameters (walk speed, mouse sensitivity, raycast interaction reach) must be exported as configurable properties on `FpsController` rather than hardcoded constants so R5 can tune them later.
- **Rollback / supersession:**
  - If multiple distinct 3D controllers (e.g., a separate camera drone or third-person mode) later need to share movement/raycast code across modules, a follow-up ADR can promote specific sensor utilities into `game/core/interaction/` without breaking the `world_interaction.md` signal contract.
