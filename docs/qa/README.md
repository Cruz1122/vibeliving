# QA and acceptance criteria (R5)

Each gameplay issue should define a precondition, action, expected result, edge case, reproducible scenario, and requested evidence. R1 owns integration tests; each developer writes unit tests alongside their module.

The initial QA round checks project import, file boundaries, and pull request review. Gameplay testing will follow when gameplay exists.

## Balance probes

- [`balance_abuse_log.md`](balance_abuse_log.md) — five abuse attempts and the Freelancer/Enterprise growth comparison (`#198`, ECO-019, ECO-021). Reproduce with `tests/integration/test_balance_abuses.gd`.

## Gameplay performance

- [B1–B5 acceptance runs and PR evidence](performance.md)
