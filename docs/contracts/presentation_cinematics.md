# Module contract: presentation_cinematics

- Status: **approved**
- Implementation owner: **R4 (`@GuzGuz0208`): `game/presentation/cinematics/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (ending orchestration, return to the title menu, #113). Script data: R5 (`@altamayo02`) `EndingScriptData` / `ending_admiria_d2.tres` (#148, PR #211), always passed in by R1.**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R5 (`@altamayo02`) for the script fields**
- Design reference: **GDD 1.1.0 §3.2.1, §3.2.3, Tabla 25 (S10, S11), Figura 8, p. 29-30; art p. 40-42. Requirements NAR-003, NAR-013, NAR-014, NAR-020, UIX-008, PRG-023, AST-044.**
- Issues: [#139](https://github.com/Cruz1122/vibeliving/issues/139) (`R4-31`, ending), [#183](https://github.com/Cruz1122/vibeliving/issues/183) (`R4-43`, intro S01; NAR-004, NAR-015, NAR-016, AST-043), [#184](https://github.com/Cruz1122/vibeliving/issues/184) (tale S04; NAR-007; tale rights recorded by #150 as pending verification).

## Single responsibility

`ending_sequence.tscn` **plays** the ending of the game from a script it receives: S10, a fictional newscast with the Admiria headline; S11, a montage with subtitles, from the stalled office to the protagonist working at D2; then the credits with the five team members and the fiction disclaimer. Every moment is an animated low-poly 3D set made with R3's models, injected with `set_model_library` (props fall back to primitives when missing; people are never drawn with primitives and require injected mannequins or an avatar factory), rendered in its own `SubViewport`; the texts are a 2D layer on top. It blocks input while it plays and reports when it starts and ends.

**Out of scope:**
- When the ending fires (day 14 after Enterprise), the completion flag in the save, and the return to the title menu (R1/R2, PRG-023).
- The text of the script (R5, #148). The view shows what it receives.
- The El Aserrador unlock cinematic (#184). The real game world of R3 (the ending sets are module-private backdrops).
- Music and voice (no audio in this scene; R1 can react to `beat_changed`).

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/cinematics/ending_sequence.tscn` |
| Root node type | `Control`, full-rect anchors, `process_mode = ALWAYS` (it runs even if R1 pauses the tree). Hidden while idle. |
| Mounting | R1 adds it **last** inside `PresentationMount` (`CanvasLayer`), so it is drawn on top and receives `_input()` first. |
| Dependencies required to open | None (opens standalone, idle and hidden). |

### Script data (`play_ending(script)`)

`script` is an `EndingScriptData` resource (#148) **or** any `Object` / `Dictionary` with the same field names. Fields are read by name; the view never loads `game/core/` or `game/content/`.

| Field | Type | Required | Use |
|---|---|---|---|
| `news_headline` | `String` | **yes** | Headline of the newscast (lower third + ticker). Empty → `play_ending` returns `false`. |
| `news_lines` | `PackedStringArray` / `Array` | no | One news beat each, shown as its subtitle. Empty → one beat with the headline as subtitle. |
| `montage_lines` | `PackedStringArray` / `Array` | no | One montage beat each (3D set + subtitle). Empty → the montage is skipped with a warning. |
| `epilogue_location` | `String` | no | Shop sign in the D2 sets and location chip on the D2 beats. |
| `credits_entries` | `Array[Dictionary]` with `handle`, `role`, `area` | no | One credits row each. Entries without `handle` are skipped. |
| `disclaimer` | `String` | no | Subtitle of the credits (NAR-020). |
| `estimated_duration_seconds` | `int` | no | If `> 0` and `fit_to_script_duration`, the beat durations are scaled so the whole sequence lasts this long. |

### Public methods (root node)

| Method signature | Caller | Description |
|---|---|---|
| `play_ending(script: Variant) -> bool` | R1 | Shows the scene and plays news → montage → credits. Returns `false` (and changes nothing) if a sequence is already playing or `news_headline` is empty. Can be called again after `ending_finished`. |
| `is_playing() -> bool` | R1, tests | `true` from `ending_started` until `ending_finished`. Input is consumed meanwhile. |
| `skip_beat() -> void` | R1 (optional), tests | Next beat; on the last one it finishes. Same as Enter / Space when `allow_advance` is on. |
| `get_current_screen() -> StringName` | Tests | `&"news"`, `&"montage"`, `&"credits"`, or `&""` when idle. |
| `get_beat_index() -> int`, `get_beat_count() -> int` | Tests | Beat on screen and beats of the current script (news lines + montage lines + 1). |
| `get_subtitle_text() -> String` | Tests | Subtitle on screen. |
| `get_current_still() -> StringName` | Tests | Id of the 3D set of the current montage beat (`office_error`, `office_no_code`, `building_silent`, `d2_storefront`, `d2_register`); `&""` outside the montage. |
| `get_total_duration() -> float` | Tests, R1 | Seconds of the current script, final fade included. |
| `set_reduce_motion(enabled: bool) -> void` | R1 (from the options menu) | Still camera, no strong flicker, static ticker. |
| `set_render_quality(msaa: int, render_scale: float) -> void` | R1 (from the graphics options), before playing | Antialiasing and 3D scale (0.5 to 1.0) of the stage's `SubViewport`, which does not inherit them from the main view. The stage itself renders at full resolution. |
| `set_model_library(models: Dictionary) -> void` | R1 (composition), playground, tests | Injects R3's 3D models: `id -> PackedScene`. Ids: `protagonist`, `anchor`, `employee_m1`, `employee_m2`, `employee_f1`, `employee_f2`, `customer_f`, `d2`, `three_story_luxury_building`, `cash_register`, `stocked_shelf_d2`, `double_sided_gondola_shelf_d2`, `chest_cooler_d2`, `computer_desk`, `office_chair`, `monitor`, `laptop`, `potato_chips`, `speedmin`, `small_plant`, `tall_plant`, `desk_lamp`. Unknown ids and values that are not `PackedScene` are ignored. Missing prop/furniture ids fall back to Godot primitives; **people have no primitive fallback** — without an injected mannequin or avatar factory, the person is left as an empty hidden node and recorded in `get_absent_ids()`. **R1 injects the real models of `game/world/`** (presentation cannot load that folder); the playground and tests inject the stand-ins of `game/presentation/_models/` and `MannequinCast.scenes()`. Call it before `play_ending`; built sets that are not on screen are rebuilt with the new models. Characters must have the 20-bone `Rig_Humano` and the `Reposo` / `Sentarse` clips. **Rigs (6/12):** with the ids `rig_male` and `rig_female` (R3's modular rigged characters, `game/world/characters/rigged/`), every person with an outfit in the cast is built on the rig of their sex and dressed (`top_N`, `bottom_N`, `hair_N`, `glasses_N`, `shoes_N`, masked `skin_*` parts, 5 skin tones); the per-person ids are then only a fallback. |
| `set_protagonist_look(look: Dictionary, avatar_factory: Script = null) -> void` | R1 | The protagonist's outfit on the rig: `sex` (`"male"`/`"female"`), `top`, `bottom`, `hair`, `glasses`, `shoes`, `skin` (1-5), optional `hair_color` / `top_color` / `bottom_color`. Optional `avatar_factory` supplies the mannequin avatar script used to build cast members. Missing keys come from the default (male, hoodie `top 4`, jeans `bottom 1`, curly hair `hair 4`, glasses `glasses 1`, sneakers `shoes 1`, skin 3). Also on the intro and the tale. Call it before playing. |
| `get_model_ids() -> PackedStringArray` | R1, tests | The ids above. |
| `get_absent_ids() -> PackedStringArray` | R1, tests | Ids of people in the active set whose mannequin was not injected (roots are hidden; empty when all cast members were built). Also available on the stage (`%StageWorld`). |

### Exports (all `# PROVISIONAL (R5)`)

`news_line_seconds = 6.0`, `montage_line_seconds = 6.5`, `credits_seconds = 14.0`, `fade_seconds = 0.35`, `final_fade_seconds = 1.0` (3 × 6 + 5 × 6.5 + 14 + 1 = 65.5 s; with `fit_to_script_duration = true` they are scaled to the script's 65 s), `allow_advance = true` (the GDD does not say whether the ending can be advanced), `min_seconds_before_advance = 0.6`, `hold_skip_seconds = 1.0`, `montage_stills` (3D set per montage line; the last line always uses the last set, the protagonist behind the D2 register), `ticker_speed`, `reduce_motion`.

A tap of Enter or Space still advances one ending beat, after `min_seconds_before_advance`. Holding either key for `hold_skip_seconds` colors the whole advance hint from the left, the same way as the story cinematics, and when the fill completes finishes the ending at once (`ending_finished` once). Releasing early clears the fill and stays on the current beat. `hold_skip_seconds = 0` disables it.

## Intro cinematic (#183): `intro_cinematic.tscn`

`intro_cinematic.tscn` plays S01, "la renuncia", from a `CinematicScriptData` (#194, PR #214, `intro_script.tres`): one animated low-poly 3D shot per subtitle, with the same stage, camera, model injection, fallbacks, subtitles and input lock as the ending, and no particles. Root: `Control`, full rect, `process_mode = ALWAYS`, hidden while idle; R1 mounts it last in `PresentationMount`.

| Method / signal | Caller | Description |
|---|---|---|
| `play_cinematic(script: Variant) -> bool` | R1 | `script`: `CinematicScriptData` or Object / Dictionary with `id`, `subtitles`, `estimated_duration_seconds` (read by name). `false` if already playing or there are no subtitles. Can be called again after it finished. |
| `cinematic_started(cinematic_id: StringName)` | → R1 | First frame; input is consumed from now on. R1 disables the player controller. |
| `beat_changed(beat_index: int)` | → R1 (optional) | Each new subtitle. |
| `cinematic_finished(cinematic_id: StringName)` | → R1 | Last subtitle and final fade ended; the view stays black and stops consuming input. **R1 hides it, gives control in the house with −80 lucas (NAR-004) and records S01 as seen (#154: once per playthrough).** |
| `is_playing()`, `skip_beat()`, `set_reduce_motion(enabled)`, `set_render_quality(msaa, render_scale)`, `set_model_library(models)`, `get_model_ids()`, `get_absent_ids()` | R1, tests | Same meaning as in the ending, plus `set_protagonist_look(look, avatar_factory)`. Model ids: `rig_male`, `rig_female`, `protagonist`, `former_boss`, `employee_m1`, `employee_m2`, `employee_f1`, `employee_f2`, `computer_desk`, `office_chair`, `monitor`, `laptop`, `desk_lamp`, `floor_lamp`, `small_plant`, `tall_plant`, `coffee_table`, `phone_tier1`. |
| `get_beat_index()`, `get_beat_count()`, `get_subtitle_text()`, `get_current_set()`, `get_current_shot()`, `get_total_duration()` | Tests | Queries. |

Exports (`# PROVISIONAL (R5)`): `cinematic_id = &"intro_resignation"`, `beat_shots` (one `set:shot` per subtitle; the last subtitle always takes the last shot, the house), `line_seconds = 6.0`, `fade_seconds = 0.35`, `final_fade_seconds = 1.0`, `fit_to_script_duration = true` (60 s), `allow_advance = true`, `min_seconds_before_advance = 0.6`, `hold_skip_seconds = 1.0`, `reduce_motion`.

A tap of Enter or Space (`ui_accept` / `ui_confirm`) still advances one subtitle, after `min_seconds_before_advance`, and key echo does not. Holding either key for `hold_skip_seconds` (1 s) colors the whole advance hint from the left with `TEXT_MUTED`, using the hint's corner radius, and when the fill completes finishes that story at once (`cinematic_finished` once, remaining subtitles are not shown). This is the same for every story id played here, including `intro_resignation` and `aserrador_story`. Letters already covered by the fill switch to the hint's background gray. Releasing early clears the fill and does not skip the rest. `hold_skip_seconds = 0` disables it. A key that was already down when the cinematic started still does not skip, because only a press received while playing starts the hold.

`former_boss` has no R3 model of his own: with the rigs he is dressed from `INTRO_CAST` (formal shirt, dress trousers, grey hair) plus a red tie drawn by the scene; without them the playground uses `exec_m2.glb`. **R1 (done, 6/12):** `session_flow.gd` injects `game/app/session/cinematic_models.gd` `build(get_model_ids())` into the intro. The former boss appears in this scene only (NAR-016). BuroSoft is fictional.

## Tale cinematic (#184): `aserrador_cinematic.tscn`

`aserrador_cinematic.tscn` plays S04, the tale "Que pase el aserrador" by Jesús del Corral (NAR-007), in a short retelling: 15 subtitles given by the team (2026-12-06), one per beat, about 70 s (public domain; the user confirmed the permission for internal use on 2026-12-05). Same script, stage technique, input lock, model injection and fallbacks as the intro; no particles; the sets paint no words. **R5:** `aserrador_story_script.tres` now holds the 15 subtitles (one per beat) and `estimated_duration_seconds = 70`.

**Rights (#150, OQ-49 / REL-007).** The tale is treated as public domain with the user's confirmation (internal use); #150 / `docs/qa/rights_and_licenses_registry.md` §5 should record it before a public release.

New in `story_cinematic.gd` (the intro does not use them and is unchanged):

| Method / signal / export | Caller | Description |
|---|---|---|
| `unlock_requested(feature_id: StringName)` | → R1 | Emitted once at the end, right before `cinematic_finished`, when `unlocks_feature` is set. The tale emits `&"aserrador"`: **R1 unlocks El Aserrador** and records it (#154). |
| `unlocks_feature: StringName` (export) | Scene | `&"aserrador"` in the tale, empty in the intro. |
| `play_once: bool` (export) | Scene | `true` in the tale: once seen, `play_cinematic` returns `false` (with a warning). |
| `has_played() -> bool`, `set_already_played(value: bool)` | R1, tests | R1 restores the flag when loading a save (#154: the scene plays once per playthrough); `false` allows it again for a new game. |

R1 wiring (done): `session_flow.gd` mounts `aserrador_cinematic.tscn` through `_play_story` (`session_flow.gd` `_play_story(RunMilestones.SCENE_ASERRADOR, ASERRADOR_SCRIPT, "AserradorCinematic", ...)`), which calls `set_reduce_motion()`, `set_model_library(CinematicModels.build(get_model_ids()))`, `set_protagonist_look()` and connects `unlock_requested` (unlock and save El Aserrador, #154), `beat_changed` (voice, as the intro) and `cinematic_finished` (hide, free, back to the world), then `play_cinematic(preload("res://game/content/narrative/aserrador_story_script.tres"))`; if it returns `false` (already seen), it continues as if it had finished.

Exports (`# PROVISIONAL (R5)`): `cinematic_id = &"aserrador_story"`, `beat_shots` (15 shots over the sets `cauca_hacienda`, `war_camp`, `montana`, `rio_nus`, `mina_conde`, `conde_noche`, `monte_comino`, `aserradero`, `sopetran`, `indio_solo`), `line_seconds = 4.6`, the rest as in the intro (70 s). Model ids: `rig_male`, `rig_female`, `tale_newcomer` (Simón), `tale_owner` (the narrator), `tale_indio`, `tale_ferryman`, `tale_count`, `tale_lady`, `tale_child`, `tale_girl`, `tale_sawyer`, `tale_peon`; all are dressed on the rigs from `TALE_CAST` (the per-person stand-ins of `model_library_stub.gd` are only a fallback). Signals and methods unchanged.

## Outputs, events, and signals

| Signal | Emitted when | Notes |
|---|---|---|
| `ending_started()` | `play_ending` accepted the script; first frame of the news. | From now on the view consumes every input event. R1 disables the player controller (see Invariants 2). |
| `beat_changed(screen_id: StringName, beat_index: int)` | A new beat is on screen, including the first one (right after `ending_started`). | Optional hook for music or audio cues. |
| `ending_finished()` | The credits beat and the final fade to black ended (or the player advanced past them). Emitted once per play. | The view stays visible on a black frame and stops consuming input. **R1 hides or frees it and shows the title menu** (PRG-023, OQ-35). |

Order per play: `ending_started` → `beat_changed` × N → `ending_finished`.

## Invariants

1. Each screen has a subtitle: the news line, the montage line or the disclaimer (NAR-003).
2. **Input lock.** While `is_playing()`, `_input()` marks every event as handled, so neither the GUI below nor any `_unhandled_input()` (world, pause menu) receives keys, mouse or gamepad events. It **cannot** stop code that polls the `Input` singleton (`Input.is_action_pressed`, typical in FPS movement): R1 must disable the player controller between `ending_started` and `ending_finished`.
3. The view never invents names: everything named comes from the script, except the fixed generic labels ("EN VIVO", "ÚLTIMA HORA", "Noticiero de la ciudad · noticia ficticia", "Créditos") and words painted in the 3D sets (fictional brands from the GDD: D2 via `epilogue_location`, SPEEDMIN; "Torre de control", "ERROR", "CERRADO", "TOTAL", "Abierto", "DESTITUIDO", "ADMIRIA", "BURBUJA DE LA IA", "SIN SERVICIO"). No real person or company appears (NAR-020); a test checks it.
4. The 3D sets use only R3's injected models and Godot primitives for architecture and missing props (no external art); people are never drawn with primitives and require injected mannequins or an avatar factory (otherwise their roots stay hidden and their ids appear in `get_absent_ids()`). Sets are built the first time they are shown and kept hidden afterwards; only the active one renders. The view never loads model files by itself. No particles (the floating dust belongs to the title screen).
5. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.

## Allowed dependencies

- `res://game/presentation/theme/` (theme and palette) and Godot built-ins.
- `scripts/ending_script_stub.gd` (copy of PR #211's text) for the playground and tests only, **never** loaded by `ending_sequence.tscn`.
- `scripts/model_library_stub.gd` and `game/presentation/_models/` (stand-in copies of R3's models) for the playground and tests only, **never** loaded by `ending_sequence.tscn`; in the game R1 passes R3's models through `set_model_library`.

## Lifecycle

1. **Creation:** R1 instantiates `ending_sequence.tscn` (idle, hidden) and adds it last to `PresentationMount`.
2. **Configuration / injection:** `set_model_library(models)` with R3's models and/or `set_protagonist_look(look, avatar_factory)` (required for visible characters: missing props fall back to primitives, while missing mannequins leave hidden actors recorded in `get_absent_ids()`); exports can be overridden in the instance.
3. **Use:** when the final interval ends, R1 calls `play_ending(ending_resource)` and disables the player controller.
4. **Release:** on `ending_finished`, R1 hides or frees the scene and shows the title menu.
5. **Reset:** `play_ending` can be called again after `ending_finished` (it rebuilds everything from the new script).

## Errors and failures

| Failure condition | Behavior | Consumer response |
|---|---|---|
| `script` is `null`, not a Dictionary/Object, or has no `news_headline` | `push_warning`, returns `false`, stays idle and hidden. | Check the resource path / data. |
| `play_ending` while playing | `push_warning`, returns `false`, the current play continues. | Wait for `ending_finished`. |
| Empty `montage_lines` | `push_warning`, the montage is skipped (news → credits). | R5 fills the montage. |
| Credits entry without `handle` | Skipped silently. | R5 fixes the entry. |
| Person built without an injected mannequin or avatar factory | Hidden empty actor root, id recorded in `get_absent_ids()`, single `push_warning` per missing id in non-headless runs (no `push_error`, no primitive person fallback). | Inject the avatar factory via `set_protagonist_look` or rig scenes via `set_model_library`. |

## Acceptance tests

`game/presentation/cinematics/tests/test_ending_sequence.gd`:

- [x] **Normal case:** a Dictionary and an Object script play news (3) → montage (5) → credits (1) in order, every beat with a subtitle, `ending_started` / `ending_finished` once each; the headline names the firing, its fictional cause and the collapse; the last montage beat is the protagonist at D2 with the location chip; five credits rows with handle, role and area; total ≈ `estimated_duration_seconds`.
- [x] **Edge cases:** empty / null / blank-headline scripts rejected; second `play_ending` while playing refused; replay after the end; Enter/Space advance, echo ignored, `min_seconds_before_advance` and `allow_advance = false` respected; movement and pause keys never reach `_unhandled_input` while playing and reach it again after the end; no real names on screen; layout at 1920×1080, 2520×1080 and 1920×1200 (inside the screen, no overlaps, text ≥ 24 px).
- [x] **Module can be reused without the main scene:** `ending_sequence.tscn` and `cinematics_playground.tscn` open alone.
- [x] **Compatible with current consumers:** R1 wires the ending and returns to the title (#113); the script data of #148 (PR #211) is merged and passed in by R1.

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; mounts the scene, locks the player controller, returns to the title (#113) | Merged |
| R5 (Design / QA) | `@altamayo02` | Script fields (#148), provisional durations, whether the ending can be advanced | Merged (#148, PR #211) |
| R4 (UI) | `@GuzGuz0208` | Author and implementer (#139) | Merged |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-12-01 | Initial proposal (#139). | Pending | Pending R1, R5 |
| 2026-12-01 | The flat 2D stills become animated low-poly 3D sets (`SubViewport`, title-menu style). `get_current_still()` now names the 3D set (same ids); `set_reduce_motion` also stills the camera and removes strong flicker and particles; export `push_in_zoom` removed. Signals and method signatures unchanged. | #227 | Pending R1, R5 |
| 2026-12-02 | New `set_model_library(models)` and `get_model_ids()`: the sets use R3's models (characters animated on `Rig_Humano`, D2, building, furniture, products) with primitives as fallback. Particles removed from the ending. Existing signals and methods unchanged. | #227 | Pending R1, R5 |
| 2026-12-02 | Brand logos follow R3's references: the D2 logo of `d2.blend` (the model's own logo, or its traced outlines in primitives), Speedmin as its can (lemon yellow, condensed "SPEEDMIN", the bolt), and the credits title is the title menu's VibeLiving logo. No API change. | #227 | Pending R1, R5 |
| 2026-12-02 | New `intro_cinematic.tscn` (#183): `play_cinematic`, `cinematic_started`, `beat_changed(beat_index)`, `cinematic_finished`, same input lock and model injection as the ending (new id `former_boss`). The ending's API and behavior are unchanged. | Pending | Pending R1, R5 |
| 2026-12-02 | New `aserrador_cinematic.tscn` (#184). `story_cinematic.gd` adds `unlock_requested(feature_id)`, exports `unlocks_feature` and `play_once`, and `has_played()` / `set_already_played(value)`; new model ids `tale_newcomer`, `tale_owner`, `tale_worker_1`, `tale_worker_2`. Intro and ending unchanged. Tale rights recorded by #150 as pending verification; subtitles reviewed as original. | #184 | Pending R1, R5 |
| 2026-12-05 | The tale cinematic is remade faithful to Jesús del Corral's text: 35 literal subtitles, 12 new low-poly 3D sets, the game's protagonist frame removed. Model ids now `tale_newcomer`, `tale_owner`, `tale_indio`, `tale_ferryman`, `tale_count`, `tale_lady`, `tale_child`, `tale_sawyer`, `tale_peon` (`tale_worker_1/2`, `protagonist` and the bedroom props dropped). No signal or method changes. R5 must update `aserrador_story_script.tres`. | #184 | Pending R1, R5 |
| 2026-12-06 | The three cinematics dress their people on R3's rigged modular characters (new ids `rig_male`, `rig_female`; new `set_protagonist_look(look)` on the ending and the story cinematics). The intro is restaged with them (walk-in, badge on the desk, walk out with the box). The tale is cut to 15 subtitles / 70 s with a new set `indio_solo` (sets `hacienda_porch`, `cocina`, `tumba` dropped) and a new id `tale_girl`. `session_flow.gd` injects `game/app/session/cinematic_models.gd` into the intro. R5 must update `aserrador_story_script.tres`. | Pending | Pending R1, R5 |
| 2026-12-07 | Intro only: holding Enter or Space for `hold_skip_seconds` finishes the remaining subtitles at once. A tap still advances one subtitle. | Pending | Pending R1, R5 |
| 2026-12-09 | The same hold skips every story id, including `aserrador_story`. The tale scene uses the intro's hold fill and hint. | Pending | Pending R1, R5 |
| 2026-12-09 | The ending uses the same hold: the whole hint fills and the rest of the sequence finishes at once. | Pending | Pending R1, R5 |
| 2026-12-13 | Clarify that people have no primitive fallback: missing mannequins leave hidden actor roots reported by `get_absent_ids()` (on stage and cinematic views) with a single non-headless `push_warning` instead of `push_error`. | Pending | Pending R1, R5 |
| 2026-12-17 | Add `set_render_quality(msaa, render_scale)` to both views: their `SubViewport` renders at full resolution (it was half the width and height) with the player's antialiasing and 3D scale. Existing signatures unchanged. | #490 | Pending R1, R5 |
| 2026-12-17 | Intro only: people change their face with the story (`intro_stage.gd` `FEELINGS`); the badge's cord and the former boss's tie are sewn onto the clothes. No signal or method changes. | #490 | Pending R1, R5 |
