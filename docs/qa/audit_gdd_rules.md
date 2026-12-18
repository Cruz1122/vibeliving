# GDD rules audit

This file is the deliverable of [#199](https://github.com/Cruz1122/vibeliving/issues/199),
[#200](https://github.com/Cruz1122/vibeliving/issues/200) and
[#201](https://github.com/Cruz1122/vibeliving/issues/201): one row per requirement of the
three cards, with a result and the evidence that supports it.

- **Result values.** `Pasa` is backed by static evidence (`path:line`) and/or an existing
  test that I ran. `No probado: requiere export` marks a row whose acceptance can only be
  exercised on the real exported build of #114; those rows are deferred to T-606. `Falla`
  marks a row that breaks a rule today; each failure opens its own card.
- **Evidence rule.** Every `Pasa` cites code (`path:line`) or a test. Code, tests and config
  are the source of truth; this document is not.
- **Static sweep.** `ripgrep` over `game/` (excluding tests) finds no `HTTPRequest`,
  `WebSocket*Peer`, `HTTPClient`, `TCP*`, `UDP*` or multiplayer class, no payment/ads flow,
  and no difficulty or Game Over string. The only `purchase`/`payment` terms are the fictional
  in-game currency (lucas).
- **Automated coverage that existed before this audit** (and now mapped here):
  `tests/integration/test_boundary_rules.gd`, `tests/integration/test_balance_abuses.gd`,
  `tests/integration/test_export_smoke_offline.gd`.

---

## #199 — The player never loses and is never obliged

| Requirement | Result | Evidence |
|---|---|---|
| **PRG-007** One difficulty and recoverable errors | Pasa | The options hub has no difficulty submenu (`game/presentation/menus/README.md:9` "Sin modos de dificultad"); no Game Over string or death state exists in `game/`. `test_boundary_rules.gd` proves a negative balance recovers by hand; `test_balance_abuses.gd` (`_test_debt`) proves debt never becomes bankruptcy or purchasing power. |
| **PRG-009** Primary objective of each stage | No probado: requiere export | Partial: five seeded Linux export runs displayed the first tutorial objective and the −80 lucas starting balance (`/tmp/p52a/sessions-five/session-1/04-first-mission-objective.png`; runs 2–5 use the same filename in their directories). No stage was completed. Full playthroughs of every stage remain required (T-606; see `acceptance_T01_T11.md`). |
| **PRG-010** Secondary objectives are optional | No probado: requiere export | Partial: the five fresh Linux export runs opened the first tutorial and phone (`/tmp/p52a/sessions-five/session-1/06-phone.png`); none reached the credits or tested completion without a recreational purchase. Full acceptance remains required (T-606; see `acceptance_T01_T11.md`). |
| **PRG-013** No health attribute and no death | No probado: requiere export | Static: there is no health bar — `game/gameplay/vitals/vitals_state.gd:25` `BAR_IDS = [dopamine, sleep, stress, rumination]`. The Linux export started, but the "worst bars, no food, no death" day was not run (T-606; see `acceptance_T01_T11.md`). |
| **EMP-019** No explicit moral choice | No probado: requiere export | Static: no dialogue asks the player to choose a management morality. No two exported playthroughs with different management styles reached the ending (T-606; see `acceptance_T01_T11.md`). |
| **AUT-005** No Enterprise-only activity | Pasa | `game/content/missions/mission_chain.tres` adds no Enterprise-only mandatory activity beyond the Startup systems and the policies; covered by `tests/integration/test_mission_flow.gd`. |
| **NAR-001** Linear opening and ending around a systemic middle | No probado: requiere export | Partial: five seeded Linux export runs displayed the opening tutorial (`/tmp/p52a/sessions-five/session-1/04-first-mission-objective.png`). No two playthroughs with different strategies reached the same ending (T-606; see `acceptance_T01_T11.md`). |

## #200 — The satire is a mechanic and nothing advances while the game is closed

| Requirement | Result | Evidence |
|---|---|---|
| **PRG-008** Objectives by horizon | Pasa | Seconds/minutes feedback is the HUD bars and balance (`game/presentation/hud/`); the stage purchase is `test_boundary_rules.gd`; the ending sequence is `game/presentation/cinematics/tests/test_ending_sequence.gd`. |
| **NAR-023** Satire carried by rules | Pasa | The four systems exist as mechanics: useless LinkedOut (`game/presentation/phone/apps/linkedout/scripts/linkedout_app.gd:2` "deliberately useless", `:5` "No reward logic, no game effect"), Crews notifications charge stress (`game/app/session/session_flow.gd:525`, `:5518`), and the office/dashboard satire (one dashboard structure, four looks, `VIB-020`). Tests: `test_linkedout_app.gd`, `game/presentation/phone/tests/test_phone.gd`. |
| **APP-007** LinkedOut never produces an opportunity | Pasa | `linkedout_app.gd` emits only the profile form and no offer; the offer generator `game/gameplay/contracts/offer_board.gd:57` has no LinkedOut source. Test: `game/presentation/phone/tests/test_linkedout_app.gd`. |
| **APP-012** Upgrades never make a useless application useful | Pasa | `offer_board.gd:57` `_init(clients, relations, config)` and `:104` `roll_day(day, active_projects, seed)` take no phone level. Test: `tests/integration/test_offer_supply.gd`. |
| **TIM-011** No progress outside the session | Pasa | The day advances only through `game/core/clock/game_clock.gd:89` `begin_day()`; the save restores day and balance. Tests: `test_boundary_rules.gd` (50-day save/load), `test_export_smoke_offline.gd` (close and reload). |

## #201 — Offline, free, and Spanish

| Requirement | Result | Evidence |
|---|---|---|
| **PRG-001** Single-player experience | Pasa | No multiplayer/network class in `game/` (static sweep). Test: `test_export_smoke_offline.gd` plays day 1 with no network. |
| **NPC-001** NPC behavior is local simulation | Pasa | NPC logic runs locally; no external model call in `game/`. Test: `tests/integration/test_npc_dialogue.gd`. |
| **AST-002** Local content only | Pasa | `game/presentation/phone/tests/test_scrolltok_clips.gd:125` checks every clip contains no `http`/`HTTPRequest`. |
| **TEC-007** Zero budget | Pasa | `docs/qa/rights_and_licenses_registry.md` §1/§4 pin 0 COP and no paid dependency; no payment flow in `game/`. |
| **TEC-008** Spanish first | Pasa | Player-facing strings are Spanish, linted by `game/content/tests/test_player_copy.gd` and `tests/integration/test_control_copy.gd`. |
| **REL-001** Free distribution on itch.io | Pasa | No payment flow, advertisement, or real-money unlock in `game/`; in-game "purchases" use fictional lucas. |
| **REL-009** Out of scope | Pasa | No monetization, no multiplayer support, and no new worlds (static sweep). |

## Failures

None today. Any row that breaks its rule moves to `Falla` and opens its own card.

## Deferred to T-606 (exported build)

- PRG-009, PRG-010, PRG-013, EMP-019, NAR-001.
