class_name AserradorPhraseData
extends Resource
## Pure-data schema for one El Aserrador meeting phrase (ADR-0002, ASE-012..ASE-022).
##
## Author `.tres` phrase banks under `game/content/aserrador/` referencing this schema.
## Matches the line fields consumed by `presentation_sawing.md` (`speaker`, `text`,
## `keyword` -> `word`, `blurt`, `meeting_type` -> `context`) plus contract deltas.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Stable lowercase snake_case unique identifier for this phrase entry.
@export var id: StringName = &""
## Presentation context expected by `start_meeting`: `&"project_meeting"` or `&"daily"`.
@export var meeting_type: StringName = &"project_meeting"
## Specific GDD meeting category: `&"acquisition"`, `&"recovery"`, `&"scope_change"`, or `&"daily"`.
@export var meeting_subcontext: StringName = &"acquisition"
## Display name or role of the interlocutor speaking the sentence.
@export var speaker: String = ""
## Unfinished Spanish sentence WITHOUT the missing keyword and without trailing ellipsis.
@export_multiline var text: String = ""
## Single Spanish keyword deducible from context; letters only, accent/case-insensitive in play.
@export var keyword: String = ""
## Humorous, context-fitting phrase the protagonist blurts out on a wrong letter or timeout.
@export var blurt: String = ""
## Team-written alternative interlocutor line delivered on a miss (ASE-010, ASE-021).
@export_multiline var failure_response: String = ""
## Explicit character count of `keyword` recorded for phrase difficulty authoring (ASE-014).
@export_range(1, 40, 1, "or_greater") var word_length: int = 1
## Vocabulary difficulty tier from 1 (non-technical, early meetings) to 5 (advanced, ASE-014).
@export_range(1, 5, 1) var vocabulary_level: int = 1
## Contract condition modified by this phrase: `&"price"`, `&"deadline"`, `&"work_units"`, or `&"quality"`.
@export var affected_condition: StringName = &"price"
## Signed delta applied on a hit (lucas, hours, work units, or quality points).
@export var favorable_delta: float = 0.0
## Short Spanish description of the favorable change shown to the player.
@export var favorable_effect_label: String = ""
## Signed delta applied on a miss (lucas, hours, work units, or quality points).
@export var unfavorable_delta: float = 0.0
## Short Spanish description of the unfavorable change shown to the player.
@export var unfavorable_effect_label: String = ""
## Marks balance numbers and text as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
