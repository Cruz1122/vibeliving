# QA and acceptance criteria (R5)

Each gameplay issue should define a precondition, action, expected result, edge case, reproducible scenario, and requested evidence. R1 owns integration tests; each developer writes unit tests alongside their module.

The initial QA round checks project import, file boundaries, and pull request review. Gameplay testing will follow when gameplay exists.

## Balance probes

- [`balance_abuse_log.md`](balance_abuse_log.md) — five abuse attempts and the Freelancer/Enterprise growth comparison (`#198`, ECO-019, ECO-021). Reproduce with `tests/integration/test_balance_abuses.gd`.

## GDD rules audit

- [`audit_gdd_rules.md`](audit_gdd_rules.md) — one row per requirement of #199 (never lose / never obliged), #200 (satire as a mechanic, nothing advances while closed) and #201 (offline, free, Spanish), with static `path:line` evidence and the covering test. Rows that need the exported build are marked `No probado: requiere export` for T-606.

## Debug console and release builds

`SessionFlow` mounts `DebugConsole` and registers `DebugCommands` only when `OS.is_debug_build() or OS.has_feature("vibeliving_debug")`. A release export without that feature never creates the console, so `get_debug_console()` returns `null` and the cheat commands do not exist.

- Editor runs and debug exports keep the console (toggle with `|`).
- To give QA a release-optimised build with the console, add the custom feature tag `vibeliving_debug` to the export preset (Export > Features > Custom).
- Tests and tools that need the console must tolerate `null`, as `game/app/model_playtest.gd` does.
- Regression test: `tests/integration/test_debug_console_gate.gd` injects the gate through `SessionFlow.debug_tools_gate`.

## Gameplay performance

- [B1–B5 acceptance runs and PR evidence](performance.md)
