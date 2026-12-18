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

## Logo: grayscale and polarity (#178, T-617)

Checked on 2026-12-14 with `python3 tools/check_logo_contrast.py game/presentation/menus/assets/vibeliving_logo.png` (Pillow). The script converts `vibeliving_logo.png` (1600 × 780, RGBA) to grayscale, composites it on a light plate and two dark plates, and reports WCAG 2.x contrast (threshold 3:1 for non-text graphics) for the 8 px outer band of the silhouette and for the light fill (luma ≥ 128).

| Plate | Outer band (dark ink outline) | Light fill | Result |
|---|---|---|---|
| Light `#FFFFFF` | 16.86:1 | 1.73:1 | PASS: the outline carries the shape |
| Theme background `#2E2340` | 1.15:1 | 8.50:1 | PASS: the fill carries the shape |
| Dark `#101010` | 1.13:1 | 11.02:1 | PASS: the fill carries the shape |

Inside the logo, the brightest 5 % and the darkest 5 % of the grayscale pixels differ by 16.01:1, so letters and outline stay separate without color. The logo reads on both polarities, but through different parts: on a light plate only the outline separates it, and on a dark plate the outline merges into the plate and only the fill does.

Scope and limits:

- This measures pixels, not legibility to a person. It does not replace a visual check of a grayscale screenshot.
- The file is in the repository and the loading screen shows it (`loading_screen.tscn`). The title menu draws the same logo in code (`title_logo.gd`), which was not measured.
- The rest of #178 (one typeface family, one selection style, HUD bars readable in grayscale) is **not** covered here; the issue stays open.
- No follow-up issue is needed: nothing failed.

## Gameplay performance

- [B1–B5 acceptance runs and PR evidence](performance.md)
