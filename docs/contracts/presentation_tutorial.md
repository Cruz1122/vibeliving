# Module contract: presentation_tutorial

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/tutorial/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (#110 day 1, #154 narrative triggers and saved registry). Texts: R5 (`@altamayo02`) catalog `game/content/tutorial/tutorial_catalog.tres` (#195), always injected by R1.**
- Technical approval: **R1 + R4; functional validation R5**
- Design reference: **GDD 1.1.0 §3.6, Tabla 32; requirements TUT-001..TUT-012, UIX-016**
- Issues: [#142](https://github.com/Cruz1122/vibeliving/issues/142) (`R4-34`), [#181](https://github.com/Cruz1122/vibeliving/issues/181) (`R4-41`), [#182](https://github.com/Cruz1122/vibeliving/issues/182) (`R4-42`)

## Single responsibility

The tutorial view **shows** one contextual help at a time: it highlights one or more elements (dimming the rest), shows the catalog text and waits. The player closes it with one key or its button. It **never** decides when a help shows, when a step is done, nor stores the registry: R1 does.

**Out of scope:** the triggers (R1, #110/#154), the texts (R5, #195), the save (R1, #111/#154).

## Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/tutorial/tutorial_help.tscn` |
| Root node type | `Control`, full-rect anchors, `mouse_filter = IGNORE`. Mount it in `PresentationMount` above the HUD and the phone. |
| Dependencies to open | None (opens hidden, with no texts). |

## Public methods (root node)

| Method | Caller | Description |
|---|---|---|
| `set_help_texts(entries: Array) -> void` | R1 | Replaces the texts. Each entry is a `Dictionary` or an `Object` with `id`, `title`, `body`, `step_index`, `is_contextual_help` (e.g. `catalog.steps + catalog.contextual_tips`). |
| `has_help(help_id: StringName) -> bool` | R1, tests | A text exists for the id. |
| `set_done_helps(ids: Array) -> void` | R1 after loading | Helps already dismissed or completed (saved registry). They never show; the current one hides if it is in the list. |
| `get_done_helps() -> Array[StringName]`, `is_help_done(id) -> bool` | R1, tests | Received plus dismissed/completed in this session. |
| `show_help(help_id: StringName, targets: Array = []) -> bool` | R1 | Shows the help. `false` if the id has no text or is done. A new help replaces the current one (which is **not** marked). Same id again only updates the targets. |
| `set_help_targets(help_id: StringName, targets: Array) -> void` | R1 | Changes what the shown help highlights. |
| `complete_help(help_id: StringName) -> void` | R1 | The player did the action: marks it done, shows «¡Hecho!» for `completed_hold` s and hides. Also valid for a help that is not on screen (it will never show). |
| `hide_help(help_id: StringName = &"") -> void` | R1 | Hides without marking (cinematic, sleep...). |
| `request_dismiss() -> void` | Internal key/button, tests | Closes the help as the player would. |
| `get_current_help() -> StringName`, `is_help_visible() -> bool` | R1, tests | |
| `set_ui_scale(value: float) -> void`, `get_ui_scale() -> float` | R1 (menu option) | Same range as the HUD (`0.6`–`1.25`, PROVISIONAL). NaN ignored. |
| `set_reduce_motion(enabled: bool) -> void`, `is_reduce_motion() -> bool` | R1 (menu option) | No fade/slide and no ring pulse. |
| `get_shown_texts()`, `get_card_rect()`, `get_target_rects()`, `get_hole_count()`, `get_ring_pulse()`, `is_text_fully_visible()` | Tests | Read-only state. |

### Targets

Each item of `targets` is one of: a `Control` (measured every frame, skipped if freed or hidden), a `Rect2` in the view's coordinates, a `Callable` returning a `Rect2` every frame (e.g. a 3D object projected with `Camera3D.unproject_position`), or `{"target": <one of those>, "label": "Texto"}` to draw a small label over it. Up to 6 are highlighted. With no valid target the card goes to `default_anchor` and nothing is dimmed; if it would touch `avoid_band` (72 %–94 % of the screen height: the vibecoding timing dock with «Zona de acierto», Avance and Calidad, and the HUD quick access) it moves just above it. That is only a safe default: passing `targets` (or `set_help_targets`) is still the proper way for R1 to place the card next to what it explains. The view never loads HUD, phone or world scenes: R1 passes their nodes or rectangles.

## Signals (intents)

| Signal | When | R1 should |
|---|---|---|
| `help_shown(help_id)` | The card appears. | Optional: log it. |
| `help_dismissed(help_id)` | F1 or «Entendido». | Save it as done (#154). The step may still complete later by its action. |
| `help_completed(help_id)` | After `complete_help`. | Save it as done. |
| `help_hidden(help_id)` | The card left the screen for any reason. | Show the next queued help, if any. |

## Input

Only `dismiss_key` (`F1`, PROVISIONAL R5) is consumed, and only while a help is visible. Every other key and the mouse reach the game. The button has `focus_mode = NONE`. The view follows the tree pause (it does not run while the game is paused).

`dismiss_key` must not belong to any input action of the project (a test checks it). It was `Tab` until R1 mapped Tab to the inventory: `SessionFlow._input` runs before this view's `_input` (it is later in the tree), so Tab opened the inventory instead of closing the help, and the view cannot win from presentation. Letters are El Aserrador's input (CTL-008) and LinkedOut's text fields; Enter is the vibecoding input (CTL-007); Space, Esc, Shift, E, P, F, Q, Tab, 1-4 and WASD are taken. Hence `F1` (PROVISIONAL: R5 had chosen Tab and may pick another free key).

## Rules R1 must keep (TUT-011, TUT-012)

- One help per action, shown once: pass the saved registry with `set_done_helps` after loading.
- No hiring help in Freelancer and no policies help before Enterprise. The meeting help only after the tale cinematic. A fact from before the unlock must not complete the step (stub: `requires`, `min_stage`, facts with order).
- Several targets with labels (step 7: word, clock, effect): the card avoids every element and its label.
- A step may complete after its help was dismissed (e.g. Crews opened later): R1 records the completion anyway (#154). A help R1 hides with `hide_help` (step 6 at night) is not done and may show again.
- R1 (#154) saves the registry in the run's `milestones` section (`docs/contracts/core_save.md`) and passes it with `set_done_helps` on Continue, before any help shows. Step 7 shows when the first negotiation starts (after S04) and completes when it resolves; it has no targets yet.
- After step 2, R1 asks for the intro offer by Crews (stub signal `follow_up_requested(&"send_intro_offer_by_crews")`).
- The proposed triggers (all nine steps and the tips) are in `game/presentation/tutorial/stubs/tutorial_flow_stub.gd` (stand-in, to be deleted).

## Provisional values (R5)

`dismiss_key`, `dismiss_text`, `step_badge_format` («Paso {n} de {total}»), `tip_badge_text` («Ayuda»), `completed_text` («¡Hecho!»), `card_width` (680), `default_anchor` (0.5, 0.7), `avoid_band` (0.72, 0.94), `dim_alpha` (0.35), `appear_duration` (0.22 s), `completed_hold` (0.9 s), `pulse_speed`, `pulse_px`, `ui_scale_min/max`.
