class_name MissionData
extends Resource
## One mission of the objective chain (R1/R5 data). The tracker shows exactly one
## active mission: its title and its tasks, in [member tasks] order.

## Stable identifier used by the save (e.g. &"m01_first_steps").
@export var id: StringName = &""

## Short, sarcastic title shown at the top of the tracker.
@export var title: String = ""

## Tasks in the order the player should read them.
@export var tasks: Array[MissionTaskData] = []

## Default 3D model shown beside the mission, or empty for no model.
@export var model_id: StringName = &""

## Marks copy as provisional until R5 signs it off (ADR-0002).
@export var is_provisional: bool = true
