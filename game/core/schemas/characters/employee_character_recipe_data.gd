class_name EmployeeCharacterRecipeData
extends Resource
## Pure-data schema for an employee satirical archetype visual and narrative recipe (ADR-0002, EMP-004, NAR-019, NAR-021).
##
## Author `.tres` instances under `game/content/characters/employees/`.
## Do not add gameplay formulas, timers, state mutation, or autoload references here.

## Stable unique identifier for the employee archetype preset.
@export var archetype_id: StringName = &""
## Spanish display name of the archetype shown in Crews hiring views and design tools.
@export var display_name: String = ""
## Experience level associated with this archetype (`&"junior"`, `&"intermediate"`, or `&"senior"`).
@export var level: StringName = &"junior"
## Narrative notes on how candidates of this archetype talk and write in Crews.
@export_multiline var speech_style: String = ""
## Narrative notes on observable office behavior, supervision reactions, and quirks.
@export_multiline var behavior_note: String = ""
## Base 3D character model identifier for visual assembly (#173, #193).
@export var base_model_id: StringName = &""
## Outfit variation identifier for visual assembly.
@export var outfit_id: StringName = &""
## Color palette variation identifier for visual assembly.
@export var color_palette_id: StringName = &""
## Hair variation identifier for visual assembly.
@export var hair_id: StringName = &""
## Marks recipe values as provisional until signed off by R5 (ADR-0002).
@export var is_provisional: bool = true
