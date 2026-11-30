class_name TutorialStepData
extends Resource
## Pure-data schema for a single tutorial step or contextual help tip (R1+R5, #195).
##
## Authoring constraints (TUT-001..TUT-012, AST-038, WEL-019):
## - Short Spanish copy fitting in at most two lines.
## - Never reveals the ending, Admiria, 14 days, or the D2 epilogue.
## - Never offers health advice or encourages consumption.

## Sequential order (1..9) for tutorial steps; 0 for standalone contextual help tips.
@export_range(0, 9, 1, "or_greater") var step_index: int = 0

## Stable canonical identifier (e.g. &"step_01_movement_phone", &"tip_world_interact").
@export var id: StringName = &""

## UI/world element or flow context where the hint attaches (e.g. &"quick_access").
@export var trigger_context: StringName = &""

## Short Spanish heading shown on the contextual help card.
@export var title: String = ""

## Short Spanish instruction fitting in at most two lines.
@export_multiline var body: String = ""

## False for the 9 ordered tutorial steps; true for standalone contextual help tips.
@export var is_contextual_help: bool = false

## Marks copy as provisional until final R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
