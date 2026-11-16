# ADR-0002 — Data `Resource` schema location and cross-module ownership

- Status: **Proposed (pending approval from R2 and R5); revisable through a pull request**
- Date: 2026-11-16
- Issue: [#34](https://github.com/Cruz1122/vibeliving/issues/34) (`R1-05`)
- Technical owner: **R1 (`@Cruz1122`)**
- Dependent issues: [#36](https://github.com/Cruz1122/vibeliving/issues/36) (`R2-02` — character vitals state), [#56](https://github.com/Cruz1122/vibeliving/issues/56) (`R5-06` — example contracts and provisional balance data)

## Context

In VibeLiving, R5 (`@altamayo02`) authors design content, balance tables, contract offers, and narrative text as Godot `.tres` resource instances under `game/content/`. R2 (`@joseDanielRestrepoOrozco`) consumes those resources in `game/gameplay/` to initialize and drive domain state without hardcoding balance values. Occasionally, presentation (`game/presentation/`, R4) or composition (`game/app/`, R1) also reads static configuration or display metadata from typed resources.

In Godot 4, every custom `.tres` resource instance serializes an explicit path reference (`script = ExtResource("res://...")`) to the `.gd` script that defines its `Resource` subclass and `@export` properties. At the same time, [`tools/validate_structure.py`](../../tools/validate_structure.py) enforces strict module dependency rules:

- Any module `owner` (outside `game/app/`) may only reference `res://game/<owner>/` and `res://game/core/`.
- As a single explicit exception, `gameplay` may also reference `res://game/content/` (`if owner == 'gameplay': allowed.add('content')`).
- Consequently, `.tres` files in `game/content/` **cannot** reference `.gd` scripts in `game/gameplay/`. If a `Resource` schema lived in `game/gameplay/`, every `.tres` file created by R5 in `game/content/` would fail CI validation with:
  `Hard reference from content to gameplay in game/content/...; use a contract/injection`.

Furthermore, [`docs/roles_and_ownership.md`](../roles_and_ownership.md) and [`.github/CODEOWNERS`](../../.github/CODEOWNERS) enforce a strict single-owner-per-directory rule so each developer can open and merge pull requests within their own module without editing another owner's directory:

- `game/core/` is owned by **R1 (`@Cruz1122`)**.
- `game/gameplay/` is owned by **R2 (`@joseDanielRestrepoOrozco`)**.
- `game/content/` is owned by **R5 (`@altamayo02`)**.

We must decide where custom `Resource` schema scripts (`.gd`) live so that `tools/validate_structure.py` passes, module ownership in `CODEOWNERS` is respected, and neither R2 nor R5 is forced to edit the other's files.

## Decision Drivers

1. **Static dependency validation (`tools/validate_structure.py`):** `.tres` files in `game/content/` and consumer scripts in `game/gameplay/` (and, when needed, `game/presentation/` or `game/world/`) must pass `validate_structure.py` without weakening module isolation.
2. **File ownership & `CODEOWNERS` isolation:** Avoid forcing R2 (Gameplay) to commit `.gd` code inside R5's `game/content/`, or forcing R5 (Design/Content) to maintain GDScript class definitions when authoring `.tres` data.
3. **Godot Inspector ergonomics & type safety:** R5 needs `@export` hints (`@export_range`, typed arrays, enums) in the Godot Inspector to author and validate `.tres` files safely, and R2 needs static GDScript types (`class_name`) rather than untyped dictionaries.
4. **Pure data separation:** Schema scripts must remain pure data containers with zero domain logic or gameplay formulas, and provisional balance values must be explicitly flagged until approved by R5.

## Considered Options

### Option 1: Typed `Resource` schema classes (`*.gd`) in `game/core/schemas/` (with `.tres` instances in `game/content/`)

- **How it works:**
  - R1 maintains pure data schema scripts (`extends Resource`, `class_name <Domain>Data` or `<Entity>Config`) under `game/core/schemas/<domain>/` (owned by R1, technical contract steward).
  - R5 creates and edits `.tres` instances under `game/content/<domain>/` referencing `res://game/core/schemas/...`.
  - R2 consumes the typed `Resource` classes and `.tres` files in `game/gameplay/<domain>/` (or receives them via R1 composition injection).
- **Pros:**
  - **Passes `tools/validate_structure.py` universally:** `content` is allowed to reference `core` (`.tres` → `res://game/core/schemas/...`), and `gameplay`, `presentation`, `world`, and `app` are all allowed to reference `core` without adding cross-module exceptions.
  - **Clean `CODEOWNERS` boundaries:** R1 already owns technical contracts (`docs/contracts/`) and `game/core/`. A `Resource` schema *is* an executable data contract between two or more modules (`content` + `gameplay`, and optionally `presentation`/`world`). R1 publishes the small `.gd` schema PR (approved by R2 and R5); thereafter, R5 modifies only `game/content/*.tres` and R2 modifies only `game/gameplay/*.gd` in completely independent PRs.
  - **Satisfies `game/core/README.md`:** A data schema shared between `game/content/` (R5) and `game/gameplay/` (R2)—and potentially read by `game/presentation/` (R4) for UI display—is genuinely needed by two or more modules as a stable shared mechanism.
- **Cons:**
  - Introducing or changing a schema field requires a small contract PR in `game/core/schemas/` owned by R1 before R5 and R2 update their modules (which matches the existing contract workflow in `docs/roles_and_ownership.md`).

### Option 2: Typed `Resource` schema classes (`*.gd`) in `game/content/` alongside `.tres` instances

- **How it works:**
  - Both the `.gd` `Resource` script and the `.tres` data files live under `game/content/<domain>/`.
  - Since `validate_structure.py` grants `gameplay` permission to reference `content` (`if owner == 'gameplay': allowed.add('content')`), `content` references itself (`content` → `content`) and `gameplay` references `content` (`gameplay` → `content`).
- **Pros:**
  - Keeps `game/core/` completely empty when only `content` and `gameplay` touch the schema.
  - Co-locates `.gd` definitions and `.tres` data in a single folder.
- **Cons:**
  - **Ownership friction (`CODEOWNERS`):** `game/content/` is owned exclusively by R5 (Game Design, Content, and QA), whose scope in `docs/roles_and_ownership.md` and `#56` (`R5-06`) focuses on design specifications, narrative text, and `.tres` balance values rather than maintaining GDScript classes. Either R5 would have to write/maintain GDScript schema classes, or R2/R1 would have to open cross-owner PRs into `game/content/`.
  - **Blocks non-gameplay consumers:** Under `tools/validate_structure.py`, `presentation` (R4) and `world` (R3) are **not** allowed to reference `res://game/content/`. If UI (R4) needs to type-check a contract offer or notification resource passed through a signal, referencing a schema in `game/content/` fails static validation (`Hard reference from presentation to content`), whereas a schema in `game/core/` works across all modules.

### Option 3: Untyped data (`Dictionary`, JSON, or generic `Resource` metadata without `.gd` schema classes)

- **How it works:**
  - Store configuration in raw `Dictionary` literals, JSON files, or generic `Resource` instances using `set_meta()` without custom `.gd` scripts.
- **Pros:**
  - No `.gd` schema files to place or review.
- **Cons:**
  - **Violates `docs/architecture.md` Rule #4:** *"Avoid unstructured `Dictionary` values across module boundaries as contracts grow."*
  - **Poor editor workflow for R5:** Removes Godot Inspector property fields, `@export_range` clamping, type validation, and default value resets when R5 edits `.tres` files.
  - **Fragile runtime code for R2:** Forces defensive key-string lookups and manual type casting in `game/gameplay/`, hiding typos until runtime.

### Comparison Summary

| Criterion | Option 1: Schema `.gd` in `game/core/schemas/` | Option 2: Schema `.gd` in `game/content/` | Option 3: Untyped `Dictionary` / JSON |
|---|---|---|---|
| **`validate_structure.py` (`content` -> schema)** | Passes (`content` -> `core`) | Passes (`content` -> `content`) | Passes |
| **`validate_structure.py` (`gameplay` -> schema)** | Passes (`gameplay` -> `core`) | Passes (`gameplay` -> `content`) | Passes |
| **`validate_structure.py` (`presentation`/`world` -> schema)** | Passes (`*` -> `core`) | **Fails** (`presentation`/`world` cannot import `content`) | Passes (untyped) |
| **Respects single-owner PRs (`CODEOWNERS`)** | **Yes** — R1 owns schema contract (`core/`), R5 owns `.tres` (`content/`), R2 owns logic (`gameplay/`) | **Mixed** — mixes GDScript code and `.tres` data inside R5's `game/content/` | **Yes**, at the cost of no schema |
| **Godot Inspector validation (`@export`)** | **Full support** | **Full support** | **None** |
| **Static type safety in GDScript** | **Full support** | **Full support** | **None** |

## Decision

We choose **Option 1**:

1. **Schema scripts (`*.gd`) live in `game/core/schemas/<domain>/` (owned by R1):**
   - Every shared `Resource` class definition (`extends Resource`) that acts as a data contract between `game/content/` (R5) and `game/gameplay/` (R2)—or any other module—is defined as a `.gd` script in `game/core/schemas/<domain>/`.
   - Keeping schemas in `game/core/schemas/` satisfies [`game/core/README.md`](../../game/core/README.md) because every such schema is shared by at least two modules (`content` that instantiates it and `gameplay` that consumes it) and documented under this ADR.
2. **Resource instances (`*.tres`) live in `game/content/<domain>/` (owned by R5):**
   - R5 creates and maintains `.tres` data files exclusively in `game/content/<domain>/`, referencing the approved schema script in `res://game/core/schemas/<domain>/`.
   - Only `gameplay` (and the composition root `game/app/`) may load `.tres` files from `res://game/content/`, preserving the current `tools/validate_structure.py` rules without modification.
3. **Module-private resources stay in their owning module:**
   - If a `Resource` script is strictly internal to a single module and **never** instantiated in `game/content/` or shared across modules (for example, an internal UI theme helper in `game/presentation/` or a private state snapshot inside `game/gameplay/`), it stays inside that owner's directory.

## Rules for Current and Future Data Types

To keep schemas consistent and prevent domain logic from leaking into `game/core/` or `game/content/`, all current and future `Resource` schemas must follow these rules:

1. **Directory and file naming (`validate_structure.py` compliance):**
   - Schema scripts: `game/core/schemas/<domain>/<name>_data.gd` or `<name>_config.gd` (all lowercase `snake_case`, no spaces, matching `path.stem == path.stem.lower()`).
   - Global class name: `class_name <PascalCaseName>Data` or `<PascalCaseName>Config` extending `Resource`.
   - Content instances: `game/content/<domain>/<instance_name>.tres` (all lowercase `snake_case`, no spaces).
2. **Pure data only — zero gameplay formulas:**
   - Schema scripts in `game/core/schemas/` may only declare `@export` properties, constants for structural bounds (such as normalized `0.0` to `1.0` limits via `@export_range`), and data-shape annotations.
   - Schema scripts **must not** contain gameplay formulas, state mutation methods, timers, `SceneTree` access, or autoload references. Domain rules and calculations belong exclusively in `game/gameplay/` (R2).
3. **Immutability at runtime:**
   - Per [`docs/architecture.md`](../architecture.md) Rule #3, `.tres` files in `game/content/` are read-only configuration definitions. `game/gameplay/` must copy or read their initial values into runtime state rather than mutating shared `Resource` instances in place.
4. **Provisional balance values (`is_provisional` convention):**
   - When the Game Concept Document (GCD) leaves exact balance numbers open, schema scripts must expose parameterized `@export` fields with neutral defaults and include `@export var is_provisional: bool = true` (or document provisional status in the `.tres` / design doc) until R5 formally approves final balance values (e.g., in `#42` / `#56`).
5. **Workflow for adding or modifying a data schema:**
   - **Step 1 (Proposal):** Open or reference a contract/feature issue specifying the fields needed by R2 (Gameplay) and R5 (Design/Content).
   - **Step 2 (Schema PR — R1):** R1 opens a small PR adding or updating `game/core/schemas/<domain>/*_data.gd` (and updating `docs/contracts/<module>.md` if part of a module contract), requesting review from R2 and R5.
   - **Step 3 (Parallel implementation — R2 & R5):** Once the schema PR merges into `dev`, R5 populates `.tres` files in `game/content/<domain>/` (e.g., `#56` `R5-06`) and R2 consumes the schema in `game/gameplay/<domain>/` (e.g., `#36` `R2-02`) without either developer touching the other's owned directories.

## Stakeholder Approval (R1, R2, R5)

Per the acceptance criteria of [#34](https://github.com/Cruz1122/vibeliving/issues/34), this architectural contract coordinates R1 (Architecture/Core), R2 (Gameplay consumer), and R5 (Content/Design author). Approvals are recorded via Pull Request review on the `dev` integration PR and tracked below:

| Role | Stakeholder | Responsibility in this Contract | Status |
|---|---|---|---|
| **R1 — Tech Lead / Architecture** | `@Cruz1122` | Authors ADR-0002; maintains `game/core/schemas/` and `tools/validate_structure.py` | **Approved** (Author, 2026-11-16) |
| **R2 — Gameplay Engineering** | `@joseDanielRestrepoOrozco` | Consumes typed `Resource` schemas in `game/gameplay/` (starting with `#36` `R2-02`) | **Pending PR review** (`#34`) |
| **R5 — Game Design, Content & QA** | `@altamayo02` | Populates `.tres` instances and provisional balance data in `game/content/` (`#56` `R5-06`) | **Pending PR review** (`#34`) |

## Consequences

- **Benefits:**
  - Eliminates any risk of `game/content/` referencing `game/gameplay/` while keeping `tools/validate_structure.py` strict and unmodified.
  - Preserves 100% single-owner PR isolation under `.github/CODEOWNERS`: R1 owns `game/core/schemas/`, R5 owns `game/content/`, and R2 owns `game/gameplay/`.
  - Gives R5 full Godot 4 Inspector support (`@export`, `@export_range`) and gives R2 compile-time GDScript type checking.
  - Allows `game/presentation/` (R4) or `game/world/` (R3) to read shared data types from `game/core/schemas/` when a contract requires it, without opening `game/content/` to direct imports from UI or 3D scenes.
- **Costs:**
  - Adding a new cross-module `Resource` schema requires a lightweight schema PR in `game/core/schemas/` reviewed by R1, R2, and R5 before `.tres` files are committed in `game/content/`.
- **Risks & Mitigations:**
  - *Risk:* Developers might be tempted to put helper methods or domain calculations inside `Resource` scripts in `game/core/schemas/`.
  - *Mitigation:* Code review by R1 enforces the **Pure data only** rule above; domain calculations are rejected from `game/core/schemas/` and kept in `game/gameplay/`.
