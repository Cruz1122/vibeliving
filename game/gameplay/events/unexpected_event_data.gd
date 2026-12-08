class_name UnexpectedEventData
extends Resource
## Pure-data description of one unexpected event (CON-026, OQ-13, #164).
##
## The schema holds configuration only: no rules and no mutable state. The four
## canonical ids are declared by [UnexpectedEvents]; [member id] must be one of
## them. A duration is expressed in game hours, in game days, or both. The
## effects section holds the values the rules need for that event.

## Stable id of this event. It must match one of the ids of [UnexpectedEvents].
@export var id: StringName = &""
## Length in game hours, counted with `GameClock.hour_changed`. 0 for a
## day-based event.
@export_range(0, 24, 1) var duration_hours: int = 0
## Length in game days, counted with `GameClock.day_changed`. 0 for an
## hour-based event.
@export_range(0, 30, 1) var duration_days: int = 0
## Temporary quality modifier of the affected project, in points over 0..100.
## Only the requirements change reads it; the other events keep it at 0.
@export_range(-100.0, 100.0, 0.5) var quality_delta: float = 0.0
## Stress added once when the event starts, in points over 0..100
## (19_state_modifiers.md section 1). A load never applies it again.
@export_range(-100.0, 100.0, 0.5) var start_stress_delta: float = 0.0
## Services that stop answering while the event is active. Only the
## connectivity event uses it: `&"crews"` and `&"scrolltok"`.
@export var blocked_services: Array[StringName] = []
## Free-form note for designers; the rules never read it.
@export var notes: String = ""
## Marks whether the values are still provisional pending R5 sign-off.
@export var is_provisional: bool = true
