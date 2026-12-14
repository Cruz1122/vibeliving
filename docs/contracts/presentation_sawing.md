# Module contract: presentation_sawing ("El Aserrador")

- Status: **agreed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/sawing/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (starts a meeting, forwards the result). R2 (`@joseDanielRestrepoOrozco`) decides the time allowance and every consequence of the result (project price, losing the project, project quality, client relationship), always through R1. R5 (`@altamayo02`) writes the meeting lines.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("Sawing meetings", GCD Figure 5: pixel-art strip at the bottom of the screen) and the team's 2026-11-18 redesign: the minigame is renamed "El Aserrador"; it no longer races to saw more wood but is a typing interruption game, while it still *looks* like first-person sawing (mockup: 3D gameplay stays visible, the sawing strip appears at the bottom).**
- Issue: [#23](https://github.com/Cruz1122/vibeliving/issues/23) (`R4-18`). Implementation: [#24](https://github.com/Cruz1122/vibeliving/issues/24) (`R4-19`).

## Single responsibility

During a meeting, characters at the table say sentences that end in "…" with the last word missing (always a software word). The letters of the missing word appear one at a time, scattered over the screen (the first one when the phrase starts; typing a letter reveals the next and the typed ones fade out); the player interrupts the speaker by typing them before the time runs out. Team decision of 2026-12-01: no letter boxes; this replaces ASE-006 / GDD Figure 14. A wrong letter or running out of time is a miss: the player blurts an unrelated word instead. Each letter moves the saw; each hit cuts one wood.

The minigame **shows the lines it receives, reads the typing, times each word and reports hits and misses**. It never decides what they mean.

### Who computes what

| Concern | Owner |
|---|---|
| Meeting lines (speaker, sentence, missing word, optional blurt) | **R5** writes; R1 passes them in `start_meeting` |
| Number of phrases and seconds per phrase (GDD 1.1.0, Tabla 15: normal meeting 3 phrases × 8 s, recovery 5 × 5 s; modifiers such as elucubración or communication are added before the call) | **R2** computes; R5 balances; R1 passes them |
| Who wins the meeting (normal: at least 2 hits; recovery: at least 3; perfect: all) | **R2**, from `meeting_finished` hits and misses |
| Showing lines and bubbles, reading the keys, timing each word, the sawing animation, counting hits and misses | **R4** |
| Consequences. Project meeting: hits inflate the price, misses reduce it or lose the project. Daily: hits raise project quality, misses lower it; quality affects the client relationship | **R2** |
| Starting and closing the minigame, pausing the world, the 3D characters at the table (shareholders/stakeholders or employees) | **R1** (R3 for the 3D scene) |
| Which reaction the interlocutors play after each answer and its animation (`play_reaction(reaction_id)`, #173) | **R3** plays it, **R1** forwards `reaction_requested` and sends the subtitle back with `show_reaction`; R5 writes the reaction lines |

**Out of scope:** project price, quality and relationship rules; which characters sit at the table; audio (blocked by #16 / #25).

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/sawing/sawing_minigame.tscn` |
| Root node type | `Control`, full-screen overlay that only blocks input in the strip. The pixel-art **strip** sits at the bottom, full width, **26.7 %** of the screen height (240/901 as in the mock; `strip_height_ratio`) `# PROVISIONAL (R5: strip height)`. The strip art fills its whole area at any aspect (the mock composition stays centred). Just above the strip, over the 3D view (minimal screen): the subtitle of every spoken line (speaker and the unfinished sentence, completed with the typed letters; replaced during the pause by the interlocutors' reaction subtitle) and one thin time bar underneath (no interlocutor chips, no seconds counter, no player-answer bubble — interlocutors are the 3D characters at the table and remain readable as data via `get_interlocutors()` / `get_active_speaker()`). The letters of the word appear scattered above. Text is at least 28 px at 1080p (18.7 px at 1280x720, the assumed lowest resolution). |
| Rendering | Pixel art drawn at low resolution in a `SubViewport` and scaled by an integer factor with `texture_filter = Nearest`. First-person view: two hands on a two-handled saw, a log in the middle, background by context, pile of cut woods. |
| Dependencies required to open | None. Opens standalone, idle ("waiting for a meeting"). |

### Public methods (root node)

| Method signature | Caller | Description |
|---|---|---|
| `start_meeting(meeting_id: StringName, context: StringName, lines: Array, phrase_count: int, seconds_per_phrase: float) -> void` | R1 (lines from R5, phrase count and times from R2) | Starts a meeting. Starting while one runs cancels the old one first (`meeting_cancelled(old_id, &"system")`). |
| `set_player_can_leave(enabled: bool) -> void` | R1 | Controls whether `ui_cancel` cancels the running meeting with `meeting_cancelled(id, &"player")` (default `false` per ASE-002 / GDD-D2; R1 enables it explicitly for meeting types that allow leaving). When `false`, `ui_cancel` is still consumed while a meeting runs. |
| `set_first_time_hint(enabled: bool) -> void` | R1 | Shows `'Escribe la palabra que falta (N letras)'` during `TYPING` for first-time negotiations until `tutorial_hint_hits` (default `2`) phrases succeed (T-307 / A15-008). Off by default so returning meetings keep the minimal screen. |
| `cancel_meeting() -> void` | R1 | Stops the running meeting and emits `meeting_cancelled(id, &"system")`. No effect when idle. |
| `is_running() -> bool` | R1, tests | `true` between `start_meeting` and the final signal. |
| `type_letter(letter: String) -> void` | Input handling, tests | One typed character (see "Typing rules"). Ignored outside the typing phase. |
| `show_reaction(meeting_id: StringName, line_index: int, reaction_id: StringName, text: String = "") -> void` | R1, after `reaction_requested` | Subtitle of the interlocutors' reaction to that answer: `text` if given, else a caption for `reaction_id` (`&"awkward_silence"`, `&"looks"`, `&"question"`, `&"indifferent"`, as in #173). Shown during the pause, after `reaction_delay_seconds`. Ignored unless it is about the answer on screen. |

### `start_meeting` parameters

| Parameter | Type / range | Meaning | Default / status |
|---|---|---|---|
| `meeting_id` | `StringName`, non-empty | Echoed in every output. | Required |
| `context` | `&"project_meeting"` \| `&"daily"` | Visual setting and labels only. | Required |
| `lines` | `Array` of `Dictionary`, ≥ 1 (an `Array[Dictionary]` works too; non-dictionary items are skipped with a warning) | One per sentence, in order. Keys: `speaker: String`, `text: String` (the sentence **without** the missing word; the minigame adds "…"), `word: String` (the missing word, letters only), `blurt: String` (optional: what the player says on a miss; if empty, one is picked from a placeholder list). | Required (content from R5) |
| `phrase_count` | `int` ≥ 1 | How many phrases the meeting presents: the first `phrase_count` valid lines are played, the rest are ignored. | Required, no default. GDD: normal `3`, recovery `5` |
| `seconds_per_phrase` | `float` > 0 | The clock of every phrase, whatever the length of its word. | Required, no default. GDD: normal `8`, recovery `5` |

The wood goal shown as "Maderas: n/meta" is the number of phrases played. The view holds no time constant and no per-letter formula (#140).

### Typing rules (provisional, open in the design)

| Topic | Provisional default | Status |
|---|---|---|
| Matching | Case-insensitive; accents ignored (`á` = `a`); only letters and digits count, other keys are ignored. | `# PROVISIONAL (R5)` |
| Wrong letter | Immediate miss. | From the design |
| Time | Each phrase gets `seconds_per_phrase` with no per-letter time bonus (BUG-D1 / X-D4 / #140). The clock starts when the first letter appears (after the sentence is shown). Letters typed after the deadline do not count, whatever the frame rate. | GDD 1.1.0, Tabla 15 (ASE-015 / ASE-016) |
| Hint | Each phrase starts with its first letter on screen; the player types it too. | ASE-009 (OQ-22, provisional) |
| Keys | During a meeting every key event is marked handled (`set_input_as_handled`) so Space, Enter, Tab, WASD and E never reach the game. Printable characters go to the word; one press is one evaluation and held-key echoes are not evaluated. | ASE-011 |
| Pacing | Intro 2 s, each sentence types in for 1.2 s, pause of 2 s after each answer (the reaction's subtitle replaces the completed sentence at 0.8 s), summary 2 s. | `# PROVISIONAL (R5)` |
| Leaving | `ui_cancel` is blocked (and still consumed) by default (`_player_can_leave = false`, ASE-002 / GDD-D2); R1 enables leaving explicitly with `set_player_can_leave(true)` for meeting types that allow it. | Resolved (ASE-002 / GDD-D2, T-517) |

## Outputs, events, and signals

| Signal | Emitted when | Notes |
|---|---|---|
| `word_resolved(meeting_id: StringName, line_index: int, hit: bool)` | Each word ends (typed, wrong letter or time out). | For live reactions (R1/R2 may update the price or the speaker's mood). |
| `meeting_finished(meeting_id: StringName, hits: int, misses: int)` | After the last line and the summary screen. | Exactly once per meeting. `hits + misses` = number of lines. |
| `meeting_cancelled(meeting_id: StringName, reason: StringName)` | The player leaves (`&"player"`) or R1 cancels / restarts (`&"system"`). | No `meeting_finished` follows. R2 decides what leaving means. |
| `reaction_requested(meeting_id: StringName, line_index: int, hit: bool)` | Right after each `word_resolved`, when the pause starts. | R1 asks #173 to play a reaction on the 3D characters and may answer with `show_reaction`. The pause lasts the same with or without it. |

Ordering guarantee: for each `meeting_id`, `word_resolved` is emitted in line order, each followed by its `reaction_requested` (unless a handler cancelled the meeting), and then exactly one of `meeting_finished` or `meeting_cancelled`.

## Invariants

1. The minigame never changes or reads bars, money, contracts, quality or attributes: everything arrives in `start_meeting`.
2. The same lines, times and typed letters at the same moments give the same result, regardless of frame rate; scattered letter spots and fallback blurts use a deterministic 32-bit FNV-1a hash so they are reproducible across launches.
3. Domain consequences are never computed here.
4. The scene opens and runs without `gameplay/`, `world/`, `content/`, or `main.tscn`.
5. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.

## Allowed dependencies

- `res://game/presentation/...` (own scenes, pixel-art assets, theme) and Godot built-ins.
- Stubs in `game/presentation/_stubs/` for playgrounds and tests only, never in `sawing_minigame.tscn`.

## Lifecycle

1. **Creation:** R1 instantiates `sawing_minigame.tscn` when a meeting starts and adds it above the world (2D overlay), or keeps one hidden instance.
2. **Configuration:** R1 gets the lines (R5) and times (R2), calls `start_meeting(...)` and connects the signals.
3. **Use:** intro → for each line: sentence, scattered letters and typing, pause with the answer and the reaction → summary → `meeting_finished`.
4. **Release:** R1 hides or frees the scene after the result. Freeing it mid-meeting emits nothing; call `cancel_meeting()` first.
5. **Pause:** default pausable process mode: pausing the tree freezes the timer.

## Errors and failures

| Failure condition | Behavior | Consumer response |
|---|---|---|
| Empty `meeting_id` or empty `lines` | Not started; `push_warning`. | Send an id and at least one line. |
| Unknown `context` | Uses `&"project_meeting"`; `push_warning`. | Use a canonical context. |
| A line with an empty `word` (after removing non-letters) | Line skipped with `push_warning`; it is not counted. | Fix R5 content. |
| Empty `speaker` or `text` | Shown as `"—"`. | None. |
| `phrase_count < 1` or `seconds_per_phrase <= 0` | Not started; `push_warning`. The view has no fallback time. | Send the values of the meeting type. |
| Fewer valid lines than `phrase_count` | Plays the valid lines it has; `push_warning`. | Fix R5 content. |
| `start_meeting` while running | Old meeting cancelled with `&"system"`, new one starts. | None. |

## Acceptance tests

- [x] **Normal case:** three lines, typing each word correctly → three `word_resolved(id, i, true)` and `meeting_finished(id, 3, 0)`; "Maderas: 3/3".
- [x] **GDD timing:** `start_meeting(id, ctx, lines, 3, 8.0)` presents 3 phrases whose clocks start at 8 s and time out at exactly 8 s with no per-letter time bonus; `start_meeting(id, ctx, lines, 5, 5.0)` presents 5 phrases of 5 s. Every phrase starts with its first letter shown.
- [x] **Edge case:** a wrong letter → `word_resolved(id, i, false)` at once and the blurt is shown; no letters before the deadline → miss; letters after the deadline do not count, and splitting the same time into different frame steps gives the same result; accents and case are ignored; Space/Enter/Tab are swallowed during a meeting; `ui_cancel` → `meeting_cancelled(id, &"player")` when `set_player_can_leave(true)` and is blocked when `false`; `phrase_count < 1` or `seconds_per_phrase <= 0` warn and do not start; letter spots and fallback blurts are pinned across runs.
- [x] **Screen (#180):** the subtitle with the unfinished sentence, the scattered letters, the typed letters and the thin time bar are visible, on screen and apart at 1920x1080, 2520x1080 and 1920x1200 (minimal screen: no interlocutor chips or seconds counter); every spoken line has a subtitle; after each answer `reaction_requested` is emitted and the pause lasts `feedback_seconds`.
- [x] **Module can be reused without the main scene:** `sawing_minigame.tscn` and its playground open with `--headless --quit-after 60` without errors.
- [x] **Compatible with current consumers:** R1 runs meetings via `start_meeting`, `set_player_can_leave`, `cancel_meeting`, `show_reaction`, and the signals; R2 receives hits and misses.

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; composition consumer | Agreed (1.1 hardening) |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Time allowance; price, quality and relationship consequences | Agreed (1.1 hardening) |
| R5 (Design / QA) | `@altamayo02` | Meeting lines; typing time, pacing and leaving rules | Agreed (BUG-D1 / X-D4) |
| R4 (UI) | `@GuzGuz0208` | Author and implementer | Agreed |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-17 | Initial proposal (#23): wood-sawing race. | #90 | R1 (approved), pending R2, R5 |
| 2026-11-23 | Redesign "El Aserrador": typing interruption with first-person sawing visuals; `start_meeting` / `word_resolved` / `meeting_finished` replace the race API. | #90 | Pending R1, R2, R5 |
| 2026-12-01 | GDD 1.1.0 timing (#140): `start_meeting(..., phrase_count, seconds_per_phrase)` replaces `seconds_base` / `seconds_per_letter`; no default times in the view; letter keys stay in the word (ASE-011). | #90 | Pending R1, R2, R5 |
| 2026-12-01 | Screen per GDD (#180): `reaction_requested` signal and `show_reaction` method; subtitles for every spoken line, interlocutors, time bar with seconds; letters stay scattered (team decision, replaces ASE-006 boxes); strip fills any aspect. | #90 | Pending R1, R2, R3, R5 |
| 2026-12-13 | Restore fixed `seconds_per_phrase` timing (remove `HIT_TIME_BONUS` per BUG-D1 / X-D4 / ASE-015), swallow all key events while a meeting runs (Space/Enter/Tab), switch letter spots and fallback blurts to deterministic FNV-1a hash, document `set_player_can_leave` and minimal screen, mark contract agreed. | Pending | Agreed (BUG-D1 / X-D4) |
| 2026-12-13 | Add first-time typing prompt with word length (`set_first_time_hint`), hide the strip wood counter while idle, and normalize the time bar against the full active phrase duration (T-307 / A15-008, A15-003, A15-014). | Pending | Agreed (1.1 hardening) |
| 2026-12-13 | Support optional per-line `seconds` pre-computed by R2 (`AserradorRules.get_seconds_for_phrase`) for the X-D4 word-length tier (8 s <= 8 letters, 10 s > 8 letters; 5 s / 7 s recovery), keeping the view formula-free (T-411 / A15-012). | Pending | Agreed (X-D4) |
| 2026-12-13 | Default `_player_can_leave` to `false` so Escape cannot leave meetings that forbid leaving (ASE-002 / GDD-D2, T-517 / A15-007); R5 leaving question resolved. | Pending | Agreed (GDD-D2) |
| 2026-12-13 | Add per-line `failure_response` and `get_interlocutor_reaction_text()`, display both the phrase's contextual blurt and its team-written failure response on a miss, remove random `BLURTS` fallback (T-530 / A15-009, A15-015, A17-002 / ASE-007, ASE-010). | Pending | Agreed (1.1 hardening) |
