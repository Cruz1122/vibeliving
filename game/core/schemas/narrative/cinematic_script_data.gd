class_name CinematicScriptData
extends Resource
## Pure-data schema for narrative cinematic scripts (ADR-0002, #194).
##
## Author `.tres` instances under `game/content/narrative/` and consume them from
## presentation/gameplay modules without embedding logic or formulas here.

## Stable lowercase snake_case identifier for this cinematic script.
@export var id: StringName = &""
## Display or internal title of the cinematic sequence.
@export var title: String = ""
## Canonical GDD scene code from docs/design/requirements/11_narrative.md (e.g., &"S01", &"S04").
@export var scene_code: StringName = &""
## Ordered subtitle cards; each entry must fit in at most two lines.
@export var subtitles: PackedStringArray = PackedStringArray()
## Optional feminine wording of `subtitles`, card for card, used when the
## protagonist the player created is a woman. Empty or of another size: unused.
@export var subtitles_female: PackedStringArray = PackedStringArray()
## Estimated read-aloud duration in seconds (must stay strictly under 90s).
@export_range(0, 89, 1, "suffix:s") var estimated_duration_seconds: int = 0
## Attribution, origin, and copyright/rights status note (REL-007 / #150).
@export_multiline var rights_note: String = ""
## Remains true until R5 signs off final narrative text and rights review.
@export var is_provisional: bool = true
