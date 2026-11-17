# Module contract: presentation_sawing

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/sawing/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (starts a match, forwards the result). R2 (`@joseDanielRestrepoOrozco`) decides the starting advantage and every consequence of the result, always through R1.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("Sawing meetings": participants literally saw wood; whoever cuts the most wins and their ideas or terms prevail; the sawing attribute affects the starting advantage; controls, duration, difficulty, ties and opponent behavior remain unspecified). GCD Figure 5: pixel-art strip at the bottom of the screen, (a) team meeting, (b) client meeting.**
- Issue: [#23](https://github.com/Cruz1122/vibeliving/issues/23) (`R4-18`). Implementation: later R4 sawing cards.

## Single responsibility

The sawing minigame **runs the visual race**: it shows the pixel-art strip, reads the player's sawing input, moves the opponent with the pace it was given, counts the woods each side cuts and **reports the final result**. It never decides what winning or losing means.

### Who computes what

| Concern | Owner |
|---|---|
| Starting advantage (from the sawing attribute), player power (for example, low dopamine "harms sawing"), opponent pace, wood goal, duration | **R2** computes; R5 balances; R1 passes them in `start_match` |
| Running the race: input, animation, opponent movement with the given pace, wood counting, timer, tie detection | **R4** |
| Consequences: whose terms prevail, contract changes, stress/dopamine, relationships | **R2** |
| Starting and closing the minigame, pausing the world | **R1** |

**Out of scope:** contract terms and negotiation rules, bar effects, opponent AI beyond the given pace, audio (blocked by #16 / #25).

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/sawing/sawing_minigame.tscn` |
| Root node type | `Control`, full width, anchored to the **bottom strip** of the screen (GCD Figure 5). Height **40 %** of the screen `# PROVISIONAL (R5: strip height)` |
| Rendering | Pixel art rendered at low resolution in a `SubViewport` and scaled by an integer factor with `texture_filter = Nearest` |
| Dependencies required to open | None. Opens standalone in an idle state ("waiting for a match"). |

### Public methods (root node)

| Method signature | Caller | Description |
|---|---|---|
| `start_match(match_id: StringName, context: StringName, player_label: String, opponent_label: String, player_head_start: float, opponent_head_start: float, player_power: float, opponent_pace: float, wood_goal: int, duration_seconds: float) -> void` | R1 (values from R2) | Starts a race. See the parameter table. Starting while a match runs cancels the old one first (`match_cancelled(old_id, &"system")`). |
| `cancel_match() -> void` | R1 | Stops the running match (for example, the game is closed). Emits `match_cancelled(match_id, &"system")`. No effect when idle. |
| `is_running() -> bool` | R1, tests | `true` between `start_match` and the result/cancel. |
| `get_woods(side: StringName) -> float` | Tests | Woods cut so far by `&"player"` or `&"opponent"`, including the partial wood. |

### `start_match` parameters

| Parameter | Type / range | Meaning | Default / status |
|---|---|---|---|
| `match_id` | `StringName`, non-empty | Echoed in every output so R1/R2 can match the result. | Required |
| `context` | `&"team_meeting"` \| `&"client_meeting"` | Visual setting only (GCD Figure 5: sleeping employees + projected app, or the client). | Required |
| `player_label`, `opponent_label` | `String` | Names shown above each side. | Required (empty → `"—"`) |
| `player_head_start`, `opponent_head_start` | `float` ≥ 0, in **woods** | Woods already counted when the race starts. **R2 derives them from the sawing attribute.** | `0.0` |
| `player_power` | `float` > 0 | Multiplier on the wood each player stroke cuts (R2 may lower it for low dopamine). | `1.0` |
| `opponent_pace` | `float` ≥ 0, woods per second | Average speed of the opponent. | `0.25` `# PROVISIONAL (R5: opponent pace)` |
| `wood_goal` | `int` ≥ 1 | First side to reach it wins immediately. | `5` `# PROVISIONAL (R5: wood goal)` |
| `duration_seconds` | `float` ≥ 0 | Time limit; `0` = no limit (race to the goal only). | `30.0` `# PROVISIONAL (R5: match duration)` |

### Provisional decisions inside the minigame (open in the GCD)

| Topic | Provisional default | Status |
|---|---|---|
| **Controls** | Alternate two keys: each `ui_left` → `ui_right` (or right → left) alternation is one stroke; pressing the same key twice does nothing. Mouse: alternate left and right clicks. Uses existing UI actions until R1 adds dedicated `saw_*` actions. | `# PROVISIONAL (R5: sawing controls)` |
| Strokes per wood | `8` strokes × `player_power` → one wood. | `# PROVISIONAL (R5: difficulty)` |
| **Duration** | `duration_seconds` from R1 (default 30 s) plus a 3-second countdown that does not count. | `# PROVISIONAL (R5: duration)` |
| **Ties** | When time runs out with the same number of **whole** woods, the result is `&"tie"` (partial woods do not break the tie). The minigame reports it; R2/R5 decide what a tie means. | `# PROVISIONAL (R5: ties)` |
| **Opponent behavior** | Moves at `opponent_pace` with a small random wobble of ±20 % per second, seeded from `match_id` so a match is reproducible. No reaction to the player. | `# PROVISIONAL (R5: opponent behavior)` |
| Leaving | `ui_cancel` during the race asks to forfeit: emits `match_cancelled(match_id, &"player")`. | `# PROVISIONAL (R5: can the player give up?)` |

## Outputs, events, and signals

| Signal | Emitted when | Notes |
|---|---|---|
| `match_finished(match_id: StringName, winner: StringName, player_woods: int, opponent_woods: int)` | A side reaches `wood_goal`, or the time limit ends. | `winner` is `&"player"`, `&"opponent"` or `&"tie"`. Woods are **whole woods including head starts**. Emitted exactly once per match, after the final animation frame. |
| `match_cancelled(match_id: StringName, reason: StringName)` | The player forfeits (`&"player"`) or R1 cancels / restarts (`&"system"`). | No `match_finished` follows. R2 decides whether a forfeit counts as a loss. |

Ordering guarantee: for each `match_id`, exactly one of `match_finished` or `match_cancelled` is emitted.

## Invariants

1. The minigame never changes bars, money, contracts or attributes, and never reads them: everything it needs arrives in `start_match`.
2. Given the same parameters and the same inputs, the result is the same (seeded opponent wobble).
3. Head starts count toward the goal and toward the final woods.
4. The scene opens and runs without `gameplay/`, `world/`, `content/`, or `main.tscn`.
5. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.

## Allowed dependencies

- `res://game/presentation/...` (own scenes, pixel-art assets, theme) and Godot built-ins.
- Stubs in `game/presentation/_stubs/` for playgrounds and tests only, never in `sawing_minigame.tscn`.

## Lifecycle

1. **Creation:** R1 instantiates `sawing_minigame.tscn` when a meeting starts and adds it above the world (2D overlay), or keeps one hidden instance.
2. **Configuration / injection:** R1 asks R2 for the match values and calls `start_match(...)`, then connects the two signals.
3. **Use:** countdown, race, result screen (about 2 s), then the result signal.
4. **Release:** R1 hides or frees the scene after the result. Freeing it mid-match emits nothing; R1 should call `cancel_match()` first.
5. **Pause:** the scene uses the default pausable process mode, so pausing the tree freezes the race and the timer.

## Errors and failures

| Failure condition | Behavior | Consumer response |
|---|---|---|
| Empty `match_id` | Not started; `push_warning`. | Send an id. |
| Unknown `context` | Uses `&"client_meeting"` visuals; `push_warning`. | Use a canonical context. |
| `wood_goal < 1` | Clamped to `1`; `push_warning`. | Fix R2/R5 data. |
| Negative head start, pace or duration; `player_power <= 0` | Clamped (`0.0`, `0.0`, `0.0`, `0.1`); `push_warning`. | Fix R2/R5 data. |
| Head start already ≥ goal | The match ends right after the countdown with that side as the winner. | Check R2's advantage formula. |
| `start_match` while running | Old match cancelled with `&"system"`, new one starts. | None. |

## Acceptance tests

- [ ] **Normal case:** with `wood_goal = 5` and no time limit, a test that sends alternating strokes makes the player reach 5 woods → `match_finished(id, &"player", 5, n)`.
- [ ] **Edge case:** with `opponent_pace = 10` the opponent wins; equal whole woods at the time limit → `&"tie"`; `player_head_start = 5` ends the match after the countdown; `ui_cancel` → `match_cancelled(id, &"player")`; invalid values clamp with a warning.
- [ ] **Module can be reused without the main scene:** `sawing_minigame.tscn` and its playground open with `--headless --quit-after 60` without errors.
- [ ] **Compatible with current consumers:** R1 can run a meeting only with `start_match`, `cancel_match` and the two signals; R2 receives whole woods and the winner.

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; composition consumer; future `saw_*` input actions | Pending PR review |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Computes head start, power and pace; owns consequences | Pending PR review |
| R5 (Design / QA) | `@altamayo02` | Decides controls, duration, ties and opponent behavior | Pending PR review |
| R4 (UI) | `@GuzGuz0208` | Author and implementer | Proposed by author |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-17 | Initial proposal (#23). | _this PR_ | Pending R1, R2, R5 |
