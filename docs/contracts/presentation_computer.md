# Module contract: presentation_computer

- Status: **proposed**
- Implementation owner: **R4 (`@GuzGuz0208`) — `game/presentation/computer/`**
- Known consumers: **R1 (`@Cruz1122`) composition in `game/app/` (shows the screen when the player uses the computer, forwards state, connects intents). State source: R2 (`@joseDanielRestrepoOrozco`) contracts, progress and tool level — always through R1. Diegetic use on 3D monitors: R3 (`@juanDiegoR63`) through the separate `diegetic_screens.md` contract (#20).**
- Technical approval: **R1 (`@Cruz1122`) + R4 (`@GuzGuz0208`) + R2 (`@joseDanielRestrepoOrozco`); functional validation R5 (`@altamayo02`)**
- Design reference: **`docs/sources/vibeliving_game_concept.md` ("vibecoding at a computer"; tools "Optical Studio with Copassanger → OpenVibe → Vibex → Pointer with Clawd" that "change the app interface, but not the app's essential content"; open question "whether prompting uses free text, choices, button/key actions, or a hybrid"). GCD mockup: Figure 2a, "Torre de control".**
- Issue: [#12](https://github.com/Cruz1122/vibeliving/issues/12) (`R4-08`). Implementation: [#17](https://github.com/Cruz1122/vibeliving/issues/17) (`R4-13`).
- Sibling contract: [`presentation_phone.md`](presentation_phone.md).

## Single responsibility

The computer screen **displays** the app the player is building ("Torre de control"), the delivery progress of the active contract and the current tool's look, and **emits intents** when the player writes a prompt or asks to deliver. It never computes progress, quality, productivity or whether a delivery is on time.

**Out of scope:**
- Prompt productivity, delivery quality, late penalties and reputation (R2 domain, R5 balance; open in the GCD).
- Sitting down at / leaving the computer in the 3D world (R1 / R3 interaction, `world_interaction.md`).
- The texture shown on 3D monitors (`diegetic_screens.md`, #20).

## Inputs

### Scene

| Item | Value |
|---|---|
| Public scene | `res://game/presentation/computer/computer_screen.tscn` |
| Root node type | `Control`, landscape, fixed logical size **1600 × 1000 px** (16:10 monitor, as in the GCD mockup) `# PROVISIONAL (R5: screen size)` |
| Placement | Shown as a 2D overlay by R1 while the player uses the computer. Designed to render unchanged inside a `SubViewport` of the same size (#20). |
| Dependencies required to open | None. Opens standalone with tool level `0`, progress `0.0`, no contract and delivery disabled. |

### Tool levels (canonical)

| `tool_level` | Tool (GCD) | What changes |
|---|---|---|
| `0` | Optical Studio with Copassanger | Window chrome, colors, assistant name and clutter only. |
| `1` | OpenVibe (terminal) | Same. |
| `2` | Vibex | Same. |
| `3` | Pointer with Clawd | Same. |

The "Torre de control" content (title, metric cards, progress) is the same at every level, as required by the GCD.

### Public methods (root node)

All methods only change what is shown and may be called before the node is in the tree.

| Method signature | Caller | Description |
|---|---|---|
| `set_tool_level(level: int) -> void` | R1 (from R2) | Changes the tool look. Clamped to `0`–`3`. |
| `set_progress(value: float) -> void` | R1 (from R2) | Delivery progress of the active contract, normalized `0.0`–`1.0`, display only. Animates to the new value. |
| `set_contract(contract_id: StringName, client_name: String, title: String, deadline_label: String) -> void` | R1 (from R2) | Active contract shown in the header. `deadline_label` comes already formatted (day length is open in the GCD). |
| `clear_contract() -> void` | R1 | No active contract: progress hidden, prompt input disabled, an idle message is shown. |
| `set_delivery_available(available: bool) -> void` | R1 (from R2) | Enables the "Entregar" button. **R2 decides when delivery is allowed** (for example, partial or late delivery). |
| `set_prompt_enabled(enabled: bool) -> void` | R1 (from R2) | Enables or disables the prompt input (for example, while the AI "is thinking"). |
| `set_prompt_mode(mode: StringName) -> void` | R1 | Selects the prompt input mode (see below). |
| `set_prompt_choices(choices: PackedStringArray) -> void` | R1 (from R5 content) | Options shown in `choices` and `hybrid` modes. |
| `get_progress() -> float` | Tests | Last accepted target value. |
| `get_tool_level() -> int` | Tests | Current tool level. |

### Prompt mode (open GCD decision)

The GCD leaves open whether prompting uses free text, choices, button/key actions or a hybrid. The screen implements all of them behind one parameter so R5 can decide later without changing this contract.

| `prompt_mode` | What the player does | `prompt_submitted` arguments |
|---|---|---|
| `&"free_text"` | Types a prompt and presses Enter / "Enviar". | `(text, -1)` |
| `&"choices"` | Picks one of the provided options. | `(choice_text, choice_index)` |
| `&"button"` | Presses a "Promptear" button or key; nothing is typed. | `("", -1)` |
| `&"hybrid"` | Types freely; option chips fill the text field and can be edited before sending. | `(text, index_of_chip_or_-1)` |

**Provisional default: `&"hybrid"`** `# PROVISIONAL (R5: prompt mode)`. It keeps the GCD's "writing prompts" fantasy while giving quick options. R5 decides the final mode in a design issue; R1 then sets it with `set_prompt_mode` (or the scene export).

## Outputs, events, and signals (intents)

| Signal | Emitted when | Notes |
|---|---|---|
| `prompt_submitted(text: String, choice_index: int)` | The player sends a prompt in the current mode and the input is enabled. | Empty text is not sent in `free_text` / `hybrid`. The field is cleared after sending. The screen does **not** change progress; R2 answers with `set_progress`. |
| `delivery_requested(contract_id: StringName)` | The player presses "Entregar" while delivery is available. | The button shows a pending state until R1 calls `clear_contract` or `set_delivery_available(false)`. |
| `computer_close_requested()` | The player presses the close button or `ui_cancel` / `ui_back` (when the text field is not focused). | R1 returns control to the FPS controller. |

## Invariants

1. Every displayed progress value is within `[0.0, 1.0]`; the label shows `round(value * 100)` followed by `%`.
2. Progress, delivery availability, tool level and contract are **never changed by the screen itself**.
3. The tool level changes only the look, never the app's content or the intents.
4. The scene opens and runs without `gameplay/`, `world/`, `content/`, or `main.tscn`, and works the same inside a `SubViewport`.
5. No autoloads, no `/root/...` paths, no `res://game/<other_module>/` references.

## Allowed dependencies

- `res://game/presentation/...` (own scenes, scripts, theme) and Godot built-ins.
- Stubs in `game/presentation/_stubs/` for playgrounds and tests only, **never** in `computer_screen.tscn`.

## Lifecycle

1. **Creation:** R1 instantiates `computer_screen.tscn` once and keeps it hidden until the player uses the computer.
2. **Configuration / injection:** R1 calls `set_prompt_mode`, `set_tool_level`, `set_contract` (or `clear_contract`), `set_progress` and `set_delivery_available`, then connects the intents.
3. **Use:** setters may arrive at any time (also while hidden). Intents are emitted only while the screen is visible.
4. **Release:** hiding keeps the state. Freeing it drops it; R1 replays it.
5. **Reset:** a new game frees and recreates the scene.

## Errors and failures

| Failure condition | Screen behavior | Consumer response |
|---|---|---|
| `value` outside `[0.0, 1.0]` | Clamped silently. | None. |
| `value` is NaN | Ignored with `push_warning`; previous value kept. | Fix the source in R2. |
| `level` outside `0`–`3` | Clamped with `push_warning`. | Check R2's tool data. |
| Unknown `prompt_mode` | Ignored with `push_warning`; mode unchanged. | Use the canonical modes. |
| `choices` mode with no choices | Shows a disabled "Sin opciones" state; nothing can be sent. | Send choices first. |

## Pending decisions

| Topic | Owner | Provisional default |
|---|---|---|
| Prompt mode | R5 | `&"hybrid"`. `# PROVISIONAL (R5: prompt mode)` |
| Screen size | R5 / R3 | 1600 × 1000 px (16:10). `# PROVISIONAL (R5: screen size)` |
| Whether delivery is allowed before 100 % | R2 / R5 | Not decided by the UI: `set_delivery_available`. |
| Prompt options text | R5 | Placeholder texts in the playground only. |

## Acceptance tests

- [ ] **Normal case:** `set_progress(0.42)` → the bar animates to 42 % and the label reads `42%`. Sending "haz el login" in `hybrid` mode emits `prompt_submitted("haz el login", -1)` and does not change progress.
- [ ] **Normal case:** `set_delivery_available(true)` then pressing "Entregar" emits `delivery_requested(contract_id)`.
- [ ] **Edge case:** `set_progress(1.7)` shows `100%`; NaN only warns. Empty text is not sent. "Entregar" does nothing while unavailable. `set_tool_level(2)` changes the chrome but not the "Torre de control" content.
- [ ] **Module can be reused without the main scene:** `computer_screen.tscn` and `computer_playground.tscn` open with `--headless --quit-after 60` without errors.
- [ ] **Compatible with current consumers:** R1 can drive the screen only with the methods and signals above; R3 can render it in a `SubViewport` (#20).

## Review and consumer sign-off

| Role | Stakeholder | Responsibility | Status |
|---|---|---|---|
| R1 (Tech Lead) | `@Cruz1122` | Technical approval; composition consumer | Pending PR review |
| R2 (Gameplay) | `@joseDanielRestrepoOrozco` | Owner of progress, tool level, contract and delivery rules | Pending PR review |
| R5 (Design / QA) | `@altamayo02` | Decides the prompt mode; validates provisional values | Pending PR review |
| R4 (UI) | `@GuzGuz0208` | Author and implementer (#17) | Proposed by author |

## Change history

| Date | Change | PR | Approver |
|---|---|---|---|
| 2026-11-17 | Initial proposal (#12). | _this PR_ | Pending R1, R2, R5 |
