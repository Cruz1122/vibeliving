class_name StreakConfigData
extends Resource
## Pure-data schema for vibecoding hit-streak dopamine rewards (ADR-0002, VIB-009, WEL-005).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

## Canonical stable identifier for this streak configuration.
@export var id: StringName = &""
## Number of consecutive timing-bar hits required to trigger the dopamine bonus (VIB-009).
@export_range(1, 100, 1, "or_greater") var consecutive_hits_threshold: int = 3
## Dopamine points granted when the consecutive-hit threshold is reached.
@export_range(0.0, 100.0, 0.5) var dopamine_bonus: float = 0.0
## Whether a missed timing attempt resets the active hit streak counter (VIB-009).
@export var resets_on_miss: bool = true
## Design notes explaining the provisional tuning assumptions for R5 review.
@export_multiline var notes: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
