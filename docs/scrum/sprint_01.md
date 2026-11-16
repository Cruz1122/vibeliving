# Sprint 01 — 2026-11-16 to 2026-11-20

**Duration:** one week. **POs:** R5 (`@altamayo02`) & R3 (`@juanDiegoR63`). **SM:** R4 (`@GuzGuz0208`).

## Related Product Goal
Establish the VibeLiving vertical slice foundation so all five modules (`app/core`, `gameplay`, `world`, `presentation`, `content`) can evolve independently via explicit contracts and automated validation.

## Sprint Goal (one, verifiable)
Any team member can clone, open, validate, and merge a change into `dev` via Pull Request with Code Owner review without modifying another module's owned files.

## Scrum Team & Board Administration

| Role | Assigned User | Scrum Accountability | Board Administration Responsibility |
|---|---|---|---|
| **R5** | `@altamayo02` | **Product Owner (PO)** + Developer | Co-owns **Product Backlog** (`status:backlog` -> `status:ready`), defines acceptance criteria, orders items by value, accepts increments in Sprint Review. |
| **R3** | `@juanDiegoR63` | **Product Owner (PO)** + Developer | Co-owns **Product Backlog** (`status:backlog` -> `status:ready`) with R5, pulls `role:R3-world` items, maintains 3D scene boundaries, opens PRs to `dev`. |
| **R4** | `@GuzGuz0208` | **Scrum Master (SM)** + Developer | Facilitates board flow (`status:in-progress`, `status:in-review`), tracks impediments (`status:blocked`, `type:impediment`), ensures ceremonies and DoD compliance. |
| **R2** | `@joseDanielRestrepoOrozco` | **Developer** (Gameplay) | Pulls `role:R2-gameplay` items into Sprint Backlog, keeps issue status updated, opens PRs to `dev`. |
| **R1** | `@Cruz1122` | **Developer** (Tech Lead / Arch) | Pulls `role:R1-arch` items, manages `dev -> main` squash integration and CI checks. |

## Available capacity

| Contributor | Role & Scrum Accountability | Estimated available hours | Time reserved for Scrum/other commitments |
|---|---|---:|---:|
| `@Cruz1122` | R1 — Developer (Arch/Integration) | TBD | Planning, Daily, Review, Retro |
| `@joseDanielRestrepoOrozco` | R2 — Developer (Gameplay) | TBD | Planning, Daily, Review, Retro |
| `@juanDiegoR63` | R3 — **Product Owner** + Developer (3D World/Tech Art) | TBD | Reserve PO backlog refinement + ceremonies |
| `@GuzGuz0208` | R4 — **Scrum Master** + Developer (UI/UX) | TBD | Reserve facilitation time + ceremonies |
| `@altamayo02` | R5 — **Product Owner** + Developer (Design/Content/QA) | TBD | Reserve PO backlog refinement + ceremonies |

## Sprint Backlog (Example Template — Administered by POs `@altamayo02`, `@juanDiegoR63` & SM `@GuzGuz0208`)

- **GitHub Scrum Board:** https://github.com/users/Cruz1122/projects/6 (linked to `Cruz1122/vibeliving`)
- *Note:* Issues `#1`–`#5` are `[EJEMPLO]` templates pre-loaded onto the board so the POs (`@altamayo02`, `@juanDiegoR63`) and SM (`@GuzGuz0208`) can edit, reorder, or replace them during Sprint Planning.

| Issue | Example Observable Outcome | Technical owner | Scrum Label | Board Column (`Status`) | PR (to `dev`) |
|---|---|---|---|---|---|
| [#1](https://github.com/Cruz1122/vibeliving/issues/1) | `[EJEMPLO — R5 / PO]` Definir el Product Goal inicial y escenarios de aceptación del Sprint 1 | R5 (`@altamayo02`) | `scrum:PO`, `role:R5-design-qa` | `Listo (Sprint Backlog)` | — |
| [#2](https://github.com/Cruz1122/vibeliving/issues/2) | `[EJEMPLO — R4 / SM]` Configurar cadencia Scrum, canal de Daily y estándares base de UI | R4 (`@GuzGuz0208`) | `scrum:SM`, `role:R4-ui` | `Listo (Sprint Backlog)` | — |
| [#3](https://github.com/Cruz1122/vibeliving/issues/3) | `[EJEMPLO — R2 / Dev]` Definir contrato inicial del módulo de Gameplay y esqueleto de estado | R2 (`@joseDanielRestrepoOrozco`) | `scrum:Developer`, `role:R2-gameplay` | `Listo (Sprint Backlog)` | — |
| [#4](https://github.com/Cruz1122/vibeliving/issues/4) | `[EJEMPLO — R1 / Dev]` Verificar flujo completo de CI, reglas de ramas y contrato de integración | R1 (`@Cruz1122`) | `scrum:Developer`, `role:R1-arch` | `En Progreso` | — |
| [#5](https://github.com/Cruz1122/vibeliving/issues/5) | `[EJEMPLO — R3 / PO & Dev]` Establecer convenciones de escenas de Mundo 3D y estructura base del entorno | R3 (`@juanDiegoR63`) | `scrum:PO`, `scrum:Developer`, `role:R3-world` | `Backlog de Producto` | — |

## Board Columns / Workflow States

1. **`status:backlog` (Backlog de Producto — POs `@altamayo02` & `@juanDiegoR63`)**: Ideas, features, and unrefined stories.
2. **`status:ready` (Listo / Sprint Backlog — POs + Developers)**: Meets Definition of Ready (clear outcome, acceptance criteria, single technical owner).
3. **`status:in-progress` (En Progreso — Developers R1–R5)**: Active work on a short-lived branch (`feat/<issue>-...` off `dev`).
4. **`status:in-review` (En Revisión — Code Owners + Peers)**: PR opened against `dev`, CI passing (`validate_structure.py`), awaiting Code Owner approval.
5. **`status:blocked` (Bloqueado / Impedimento — SM `@GuzGuz0208`)**: Waiting on an external dependency, unapproved contract (`type:contract`), or technical impediment (`type:impediment`).
6. **Closed / Hecho (Done)**: Merged into `dev` (and integrated into `main` via Squash PR at Sprint end).

## Contract & Cross-PR Review SLA Agreement (`#33`)

- **Maximum Review SLA:** **48 hours** maximum (target **<= 24 hours** on working days) to respond to any contract proposal (`docs/contracts/...`, `docs/adr/...`) or cross-module PR targeting `dev`.
- **Escalation & Unblocking:**
  - Consumers may build against a local stub inside their owned folder while waiting for contract approval.
  - Reviews pending **> 24h** are raised in the Daily Scrum; if **> 48h**, SM (`@GuzGuz0208`) marks `status:blocked` / `type:impediment` and routes review to the backup peer reviewer.
- **Single-Owner Module Peer Review (`game/presentation/` and peers):** Because no one approves their own PR and `.github/CODEOWNERS` assigns one owner per module, PRs that only touch `game/presentation/` (authored by R4 `@GuzGuz0208`) are reviewed primarily by **R1 (`@Cruz1122`)** as composition/UI-mount peer (or **R2 `@joseDanielRestrepoOrozco` / R5 `@altamayo02`** for state/UX alignment). Full single-owner peer review matrix is recorded in [`docs/roles_and_ownership.md`](../roles_and_ownership.md#contract-and-pull-request-review-sla).
- **Initial Sprint 1 Contract Review Queue (48h SLA):**

| Contract Issue | Scope | Author / Owner | Required Approvers | SLA Target |
|---|---|---|---|---|
| [#9](https://github.com/Cruz1122/vibeliving/issues/9) (`R4-05`) | HUD & status bars contract (`docs/contracts/`) | R4 (`@GuzGuz0208`) | R1 (`@Cruz1122`), R2 (`@joseDanielRestrepoOrozco`), R5 (`@altamayo02`) | <= 48h (target 24h) |
| [#35](https://github.com/Cruz1122/vibeliving/issues/35) (`R2-01`) | Character vitals state: 4 bars & attributes (`docs/contracts/`) | R2 (`@joseDanielRestrepoOrozco`) | R1 (`@Cruz1122`), R4 (`@GuzGuz0208`), R5 (`@altamayo02`) | <= 48h (target 24h) |
| [#32](https://github.com/Cruz1122/vibeliving/issues/32) (`R1-03`) | First-person controller & generic interaction ADR/contract | R1 (`@Cruz1122`) | R2 (`@joseDanielRestrepoOrozco`), R3 (`@juanDiegoR63`), R4 (`@GuzGuz0208`) | <= 48h (target 24h) |
| [#34](https://github.com/Cruz1122/vibeliving/issues/34) (`R1-05`) | ADR on `Resource` data schema ownership | R1 (`@Cruz1122`) | R2 (`@joseDanielRestrepoOrozco`), R5 (`@altamayo02`) | <= 48h (target 24h) |

## Risks and blockers
- Collaborators (`@altamayo02`, `@GuzGuz0208`, `@joseDanielRestrepoOrozco`, `@juanDiegoR63`) must accept their GitHub invitations so they can be assigned issues directly and enforce `CODEOWNERS`.

## Review: evidence of an integrated increment

## Retrospective: one verifiable change for the next sprint

**Definition of Done:** see [`docs/scrum/roles_and_cadence.md`](roles_and_cadence.md).
