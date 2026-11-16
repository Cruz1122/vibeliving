# ADR-0001 — Modular architecture, independent scenes, and explicit composition

- Status: **Accepted as an initial foundation; revisable through a pull request**
- Date: 2026-11-16

## Context

VibeLiving has a broad concept, a five-person team, and functional requirements that are still being defined. Building status bars, an economy, global managers, or large scenes too early would create coupling and conflicting work.

## Decision

1. Keep the Godot project minimal and runnable, with no gameplay yet.
2. Separate ownership across composition (R1), domain (R2), 3D world (R3), presentation (R4), and content (R5).
3. Exchange data between modules through published contracts; R1 assembles the modules.
4. Add no autoloads or generic frameworks until a real need justifies them in another ADR.
5. Keep assets near the scenes that use them.

## Consequences

- **Benefits:** less coupling, clear responsibilities, reusable scenes, and smaller pull requests.
- **Costs:** interface coordination and documentation; R1 may become an integration bottleneck and should keep changes small.
- **Review:** revisit module ownership and test automation as the project grows. This is an initial architecture, not a final design.
