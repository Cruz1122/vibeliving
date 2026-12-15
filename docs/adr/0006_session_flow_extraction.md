# ADR-0006: Incremental extraction of `session_flow.gd`

- Status: **Proposed, pending pull request review by R1**
- Date: 2026-12-14
- Owners: **R1 (`@Cruz1122`)**
- Related issue: T-135, findings A01-020, A27-007 and A27-008

## Context

`game/app/session/session_flow.gd` is the composition root of a run. It mounts the world, the player and every presentation scene, and it connects gameplay signals to them. It has grown to more than 6,000 lines. Most of that code is feature glue, not composition: meeting setup, the office day, client visits, furniture placement and company save data.

Several hardening workers edit this file at the same time, and its size makes those edits conflict. Reviews are slow because a change to one feature sits next to unrelated code. The file also calls private methods on the world scene (`_world._target`, `_world._bounds`). `office_layout.gd`, `office_worker.gd` and `office_playtest.gd` make the same calls. These calls cross the app/world boundary without a contract.

## Decision drivers

- Keep every v1.0.0 save loadable and every existing test green during the move.
- Keep each step small enough to review and to revert alone.
- Keep `game/app/` as the only module that wires gameplay, world and presentation (see `docs/architecture.md`).
- Give the world a public API for the app's calls, so the app no longer depends on its private methods.

## Considered options

### Rewrite the session in one pass

One pass would fix the structure at once, but the diff would touch every feature and conflict with every open branch. A regression would also be hard to trace to one change.

### Freeze the file and add new code elsewhere

This stops the growth. It leaves the existing coupling in place and splits each feature between the old file and the new files.

### Extract one feature at a time behind a line budget

Each extraction moves one feature into a `RefCounted` or `Node` helper under `game/app/session/`. The helper receives its collaborators through its constructor, as `ClientVisits`, `TeamBinding` and `MeetingFurniture` already do. `tools/validate_structure.py` warns when a `game/app` script passes 1,500 lines, so the remaining size stays visible without failing the build.

## Decision

Extract one feature at a time, behind the warn-only budget. Use this order, which starts with the most self-contained code:

1. **Meeting setup.** Meeting reach, seat counts and the meeting setup objectives. `MeetingFurniture` and the meeting setup cache are already separate.
2. **Office daily.** The office schedule, daily gathering, laptop displays, seated employees and portraits.
3. **Client visit flow.** The visitor's signals, the seat approach and the visit prompt. These sit around `ClientVisits` and `StreetClient`.
4. **Furniture glue.** Furnishing, placement hints, station installation and storage.
5. **Company save.** The company, office and milestone sections of the run save.

Each extraction is its own pull request. It moves code without changing behavior, and its tests run unchanged before and after the move.

Before step 2, `game/world/` adds public methods for the private calls the app makes: `interaction_target(...)` for `_target` and `local_bounds(...)` for `_bounds`. The app callers move to them, and then the world can rename its private helpers freely.

Renaming `model_playtest_map` to a production name is deferred. The scene is referenced by tests, benchmarks and `app_root.tscn`. The rename is a separate change after the extraction.

## Consequences

- `validate_structure.py` prints a warning for every `game/app` script over 1,500 lines. The build still passes.
- New feature code goes into the helper for its feature, not into `session_flow.gd`.
- Each helper can be tested without booting the whole session.
- While the extraction is in progress, some features live in helpers and others stay in `session_flow.gd`.

## Risks and follow-up

- An extraction can break signal wiring that tests do not cover. Each extraction must run `tests/integration` and `game/app/session/tests` before and after the move.
- Parallel branches that edit the moved code will conflict. Schedule each extraction when no open branch edits that feature.
- The budget is a warning only. If the file still grows, the warning can become an error after the extraction is complete.

## Rollback

Revert the extraction's pull request. The warning has no runtime effect. To remove it, delete `check_line_budget` from `tools/validate_structure.py`.
