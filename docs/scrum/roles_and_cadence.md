# Weekly Scrum for VibeLiving (five contributors)

**Status:** active Scrum governance. **Cadence:** one week, Monday through Friday, with the next sprint starting the following Monday. **Scope:** product work and coordination; this document does not implement gameplay.

## Scrum accountabilities and technical roles

Scrum defines three accountabilities: Product Owner (PO), Scrum Master (SM), and Developers. R1–R5 are implementation specialties and module owners, not additional Scrum roles. A person with a Scrum accountability may also contribute technically. Scrum has no “head of Developers.”

| Technical role | Assigned user | Scrum accountability | Capacity and boundaries |
|---|---|---|---|
| R1 — Architecture/integration | `@Cruz1122` | **Developer** | Owns `game/app/`, `game/core/`, integration, and CI. Does not set priorities or assign work individually. |
| R2 — Gameplay | `@joseDanielRestrepoOrozco` | **Developer** | Owns `game/gameplay/`; decides implementation and tests with the team. |
| R3 — World/technical art | `@juanDiegoR63` | **Product Owner + Developer** | Co-owns Product Backlog ordering/vision with R5 while owning `game/world/` and its scene and resource design. |
| R4 — UI/UX | `@GuzGuz0208` | **Scrum Master + Developer** | Facilitates Scrum and improves effectiveness while owning `game/presentation/`. Is not a manager, project manager, or backlog owner. Reserve capacity for facilitation. |
| R5 — Game design/content/QA | `@altamayo02`, `@Cruz1122` | **Product Owner + Developer** | Co-owns Product Backlog ordering/vision with R3 and owns `game/content/`, `docs/design/`, and `docs/qa/`. Design and QA capacity is limited. Product review does not replace technical review or Developers' responsibility for the Definition of Done. |

R5 (`@altamayo02`, `@Cruz1122`) and R3 (`@juanDiegoR63`) must be available to make aligned product decisions and clarify requirements; R4 (`@GuzGuz0208`) must be able to facilitate and address impediments. If either condition fails, reassign Scrum accountability without changing technical ownership. Do not rotate PO or SM automatically each sprint; continuity supports their accountabilities.

## Decision authority

| Decision | Authority | Required participation | Boundary |
|---|---|---|---|
| Product vision / Product Goal | POs (R5 `@altamayo02` & `@Cruz1122`, and R3 `@juanDiegoR63`) | Team and interested users | R1 does not decide product vision by virtue of being tech lead; product decisions are made under R5/PO accountability together with R3. |
| Product Backlog order and product scope | POs (R5 & R3) | Developers advise and estimate | SM does not prioritize. |
| Sprint Goal | Scrum Team collaboratively | POs, SM, Developers | POs propose value; do not dictate workload. |
| Sprint work selection and execution plan | Developers | POs clarify; SM facilitates | POs and SM do not assign work unilaterally. |
| Cross-cutting architecture and conventions | R1 through an ADR | Affected module owners | Functional rules require agreement with R5/R2. |
| Implementation within a module | Its R1–R5 owner | Reviewers and contract consumers | No one changes another module's contract unilaterally. |
| Scrum process and impediments | SM (R4) facilitates improvement | Whole team | SM is not an individual performance supervisor. |
| Definition of Done and increment quality | Scrum Team defines it; Developers meet it | R5 & R3 contribute product criteria | QA is continuous, not a final certification phase. |
| Technical pull request approval | Another contributor and affected owners under team policy | CI and author | No author approves their own PR; PO does not replace technical review. |
| Cancel a Sprint when its goal is obsolete | POs (R5 & R3) | Consult the team | Do not cancel for a late task alone. |

Ownership is not a set of silos. Module owners preserve consistency and approve contracts, while the whole Scrum Team is accountable for an integrated increment. Split a multi-module story into coordinated deliverables with explicit contracts.

## Weekly cadence

### Monday — Sprint Planning (60–90 minutes)

1. PO presents the Product Goal and highest-value ready items.
2. Developers discuss feasibility, uncertainty, and dependencies.
3. The Scrum Team agrees on one Sprint Goal.
4. Developers select work and create a realistic plan in the Sprint Backlog.
5. Record owners, contracts, risks, and evidence needed for review.

The Sprint Backlog belongs to Developers. The PO may clarify or renegotiate scope as new information appears, but must not assign individual tasks.

### Tuesday–Thursday — Daily Scrum (15 minutes)

Developers inspect progress toward the Sprint Goal and adapt their plan. Use a shared board or async update if schedules do not overlap; retain a live conversation for complex blockers. The SM facilitates when needed, not as a status-report recipient.

### Friday — Review (45–60 minutes)

Show an integrated, working increment and its evidence. PO and stakeholders discuss the outcome, feedback, and changes to the Product Backlog. If there is no demonstrable increment, report the gap plainly; a slide deck alone is not an increment.

### Friday — Retrospective (30–45 minutes)

Discuss one concrete improvement, select an owner, and add a measurable follow-up to the next Sprint Backlog. Keep team feedback blameless and focused on the process.

### Following Monday — Next Sprint

Inspect unfinished work and new feedback, reorder the Product Backlog, then plan a new Sprint. Do not carry work forward automatically without re-estimating and reselecting it.

## Ready and Done

A backlog item is ready when its outcome is clear, acceptance criteria are observable, dependencies and owners are known, and it can reasonably fit in a Sprint. Avoid treating a particular estimate or document as a substitute for shared understanding.

An increment is Done when it meets the team's current Definition of Done: approved scope and contract, implementation within owned boundaries, relevant tests/checks passing, review by another contributor, integrated in the project, and evidence available for the Sprint Review. Incomplete work is not presented as Done.

## First Sprint

**Sprint Goal:** any team member can clone, open, validate, and propose a change without modifying another module's owned files. Candidate backlog items include testing project import on team machines, confirming CI, setting real owners, and practicing a cross-review. The review should demonstrate an integrated change.

## Risks and controls

- **R5 overloaded by PO, design, content, and QA:** reserve PO time; keep scenarios focused; let Developers own technical quality.
- **R4 overloaded as SM and UI owner:** reserve facilitation capacity; rotate event facilitation when practical without changing accountability.
- **R1 becomes an integration bottleneck:** keep `app/` limited to composition and require module owners to publish stable contracts.
- **Five separate mini-teams:** set one shared Sprint Goal and integrate during the Sprint.
- **Scope grows during the week:** PO reorders the backlog; Developers assess impact; Scrum Team revises the plan together.

## Scrum references

- The Scrum Guide (2020): https://scrumguides.org/scrum-guide.html
- Agile Manifesto: https://agilemanifesto.org/
