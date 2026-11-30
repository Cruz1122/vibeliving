# Roles and file ownership

**Team size:** five people (`@Cruz1122`, `@altamayo02`, `@GuzGuz0208`, `@juanDiegoR63`, `@joseDanielRestrepoOrozco`). `@Cruz1122` also co-owns R5 alongside `@altamayo02`. **Rule:** every file has accountable ownership. Several people can design a feature together, but a single person should modify each owned area in a pull request.

| Role | Owner | Responsibility | Owned areas | Foundation deliverable |
|---|---|---|---|---|
| **R1: Tech lead / integration** | `@Cruz1122` | Engine, composition tree, technical contracts, automation, architecture, CI | `project.godot`, `game/app/`, `game/core/`, `tools/`, `.github/workflows/`, `tests/integration/`, `docs/adr/`, `docs/architecture.md` | Importable project, integration rules, checks |
| **R2: Gameplay engineering** | `@joseDanielRestrepoOrozco` | Domain rules, system state, gameplay APIs, module unit tests | `game/gameplay/` | Isolated module design and implementation after approval |
| **R3: 3D world / technical art** | `@juanDiegoR63` | Environment scenes, materials, models, lighting, visual animation, 3D performance | `game/world/` | Independent scene and reusable asset standards |
| **R4: UI/UX and minigames** | `@GuzGuz0208` | Views, feedback, UI input, interface scenes, presentation minigames | `game/presentation/` | Interface standards and integration without domain logic |
| **R5: Game design, content, and QA** | `@altamayo02`, `@Cruz1122` | Game design, functional acceptance, content, specified balance, manual tests, scope | `game/content/`, `docs/design/`, `docs/qa/`, `docs/sources/` | Verifiable specifications and evaluation process |

## Shared governance files

- `README.md` and `docs/contracts/`: R1 owns technical consistency; R5 validates functional changes. The affected module owner approves its contract.
- `.github/CODEOWNERS.example`: R1 maintains it. Activate it only after adding real GitHub users and checking plan support.
- `.gitignore`, `.gitattributes`, `.editorconfig`: R1 owns them.
- `tests/`: R1 owns integration test infrastructure. Unit tests belong beside the module implementation and to its owner. R5 defines acceptance scenarios but does not change other people's code.

## Coordinating a cross-module feature

For a feature that receives a world interaction and produces a view:

1. **R5** records the goal, observable behavior, and acceptance scenarios in `docs/design/`.
2. **R2** designs and implements the state and API under `game/gameplay/<feature>/`; it does not create UI or world scenes.
3. **R3** delivers an independent physical scene under `game/world/<feature>/` and publishes an intent through a documented event.
4. **R4** delivers the interface under `game/presentation/<feature>/`, consumes the published contract, and does not calculate domain outcomes.
5. **R1** connects dependencies in `game/app/` and adds an integration check.

These are separate deliverables connected through explicit contracts. A UI can use a temporary stub in its owned area, but the final API needs owner approval.

## API and ownership process

- Internal module changes are decided by that module's owner while they preserve the current contract.
- Public API changes require an issue, an updated `docs/contracts/<module>.md`, and approval from R1 and affected owners before consumers change.
- Split a pull request that touches two owned areas unless both owners explicitly approve the combined change and its reason is documented.
- Do not commit directly to `main` or merge without review. If GitHub's private-repository plan cannot enforce branch rules, treat them as team policy, not technical protection.
- No one approves their own pull request, including R1.

## Contract and pull request review SLA

Because `.github/CODEOWNERS` assigns one primary owner per area and no contributor may approve their own pull request, the team follows this review SLA and peer-review matrix during each one-week sprint:

- **Response SLA:** Maximum **48 hours** (target **<= 24 hours** on working days, Monday–Friday) to review and respond (`Approve`, `Request changes`, or concrete blocking questions) to any contract proposal (`docs/contracts/...`, `docs/adr/...`) or cross-module pull request against `dev`.
- **Unblocking & escalation:**
  1. While waiting for a contract approval, the consumer module may proceed within its owned directory using a local stub/mock that matches the proposed signature.
  2. If a review exceeds **24 hours**, the author highlights it in the Daily Scrum.
  3. If a review exceeds **48 hours**, the Scrum Master (`@GuzGuz0208`) flags the issue with `status:blocked` / `type:impediment` and reassigns the review to the designated backup peer reviewer so the sprint is not blocked.
- **Single-owner PR peer review matrix (when the module owner is the PR author):**

| Owned area in PR | Module owner (PR author) | Primary peer reviewer | Backup peer reviewer | Review focus |
|---|---|---|---|---|
| `game/presentation/` | R4 (`@GuzGuz0208`) | **R1 (`@Cruz1122`)** | R2 (`@joseDanielRestrepoOrozco`) or R5 (`@altamayo02`) | UI mount boundaries, no domain logic in views, signal/contract consumption, UX scenario alignment |
| `game/gameplay/` | R2 (`@joseDanielRestrepoOrozco`) | **R1 (`@Cruz1122`)** | R5 (`@altamayo02`) | Contract compliance, pure domain state, unit test coverage, design rule fidelity |
| `game/world/` | R3 (`@juanDiegoR63`) | **R1 (`@Cruz1122`)** | R4 (`@GuzGuz0208`) | Scene independence, naming/import conventions, interaction event emission |
| `game/content/`, `docs/design/`, `docs/qa/` | R5 (`@altamayo02`, `@Cruz1122`) | **R2 (`@joseDanielRestrepoOrozco`)** | Other R5 co-owner (not the PR author) or R3 (`@juanDiegoR63`) | Data schema compatibility, testable acceptance criteria, scope alignment |
| `game/app/`, `game/core/`, `tools/`, `docs/adr/`, `docs/contracts/` | R1 (`@Cruz1122`) | **Affected module owner (R2–R5)** | Any available R2–R5 peer | Composition root wiring, contract stability, CI/tooling safety |

## Team capacity

R2 could become a bottleneck if gameplay grows into many systems. Revisit ownership when that happens. Any change must preserve clear accountable ownership per file and the same contract process.

The Scrum assignment is **R5 (`@altamayo02` & `@Cruz1122`) and R3 (`@juanDiegoR63`) = Product Owners (and Developers when delivering module work)**, **R4 (`@GuzGuz0208`) = Scrum Master and Developer**, and **R1 (`@Cruz1122`) and R2 (`@joseDanielRestrepoOrozco`) = Developers**. Product, process, and implementation decisions remain distinct. See [`docs/scrum/roles_and_cadence.md`](scrum/roles_and_cadence.md) for responsibilities, authority, weekly events, and the Definition of Done.
