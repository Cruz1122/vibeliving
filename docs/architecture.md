# VibeLiving architecture

**Status:** reviewed foundation proposal; no gameplay is implemented. **Engine:** Godot 4.7.2 stable, GDScript, PC, 3D. **Principle:** enough architecture to isolate work without speculative systems.

## Module boundaries

| Domain | Owner | Responsibilities | Must not |
|---|---|---|---|
| `app/` | R1 | Build the root scene and connect/inject dependencies | Implement gameplay rules |
| `core/` | R1 | Provide genuinely shared infrastructure when needed | Become a monolithic `GameManager` |
| `gameplay/` | R2 | Own domain state, transitions, rules, and module unit tests | Read internal UI or world nodes |
| `world/` | R3 | Own 3D scenes, resources, collisions, and visual animation | Decide money, progression, or contract outcomes |
| `presentation/` | R4 | Own UI, menu input, state display, and visual minigames | Change domain state directly |
| `content/` | R5 | Own approved design data and content | Implement domain systems or inject visual code |

`docs/contracts/` and ADRs are integration tools, not a sixth team. R1 maintains the technical contracts, R5 validates their functional meaning, and affected module owners approve changes.

## Integration pattern

```text
             Approved design (R5)
                      |
                      v
          Configuration data (R5)
                      |
                      v
             Domain logic (R2)
          public API / signals
                      ^
                      |
       Composition and injection (R1)
            /                  \
           v                    v
    World scenes (R3)      Presentation (R4)
```

Presentation and domain code must not reach into each other through absolute SceneTree paths. R1 instantiates components and connects their published events and methods in the composition scene.

### Allowed dependencies

- **R2 → R5:** consume approved typed data when it exists.
- **R1 → R2/R3/R4:** instantiate scenes and connect public interfaces as needed for composition.
- **R3/R4 → R2:** use only calls declared in a public contract; generally, publish an intent for R1 to connect to the domain.
- **R2 → R3/R4:** no access to their scenes or internal paths; return state and results through its API.
- Dependencies between gameplay modules require explicit contracts and must not form cycles.

## Code conventions

1. Keep scenes independent. A scene may reference its own children, injected dependencies, or signals connected by R1, but not unrelated ancestors or siblings.
2. Prefer composition and small scenes to speculative inheritance hierarchies.
3. Keep definitions/configuration separate from mutable state. Use `Resource` when appropriate; do not treat a shared resource as safe per-save state.
4. Keep public APIs small and document types, events, invariants, and callers. Avoid unstructured `Dictionary` values across module boundaries as contracts grow.
5. Do not add autoloads by default. An autoload needs an ADR that explains its global scope, owner, and test strategy.
6. Organize around real capabilities rather than generic `managers` directories. Keep assets near the scenes that use them.
7. R1 owns `project.godot` and engine-version changes. Propose global changes in a separate pull request.
8. Do not edit another owner's module to bypass a dependency. Propose a contract issue or coordinate small pull requests.

## Decide when a feature is approved

For each feature, define its public scope, real dependencies, state lifecycle, isolated module tests, and assembly point. Avoid designing bar formulas, global statistics, economy, save serialization, NPC AI, multiplayer, inventory, or generic event buses before a concrete requirement calls for them.

## Verification

The current baseline includes static structure validation, a local Godot import, and a CI headless scene launch. For each new module, add an isolated scene test and contract checks, plus an integration test for its assembly. Consider broader automated domain tests as gameplay grows; choose a test plugin only when needed.

## Official references

- https://docs.godotengine.org/en/stable/tutorials/best_practices/project_organization.html
- https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html
- https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html
- https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html
