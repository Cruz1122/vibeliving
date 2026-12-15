class_name WellbeingRatesData
extends Resource
## Pure-data schema for the player's well-being rates (ADR-0002, ECO-018, OQ-26, WEL-002 to
## WEL-011). All bar values use the GDD 0-100 scale; WellbeingCycle normalizes them.
## Contains exported configuration properties only; no gameplay logic.

## Canonical stable identifier for this rates table.
@export var id: StringName = &""

@export_group("New game")
@export_range(0.0, 100.0, 0.5) var start_dopamine: float = 50.0
@export_range(0.0, 100.0, 0.5) var start_sleep: float = 0.0
@export_range(0.0, 100.0, 0.5) var start_stress: float = 20.0
@export_range(0.0, 100.0, 0.5) var start_rumination: float = 0.0

@export_group("Hourly rates")
## Dopamine change per awake hour.
@export_range(-100.0, 100.0, 0.5) var dopamine_awake_hour: float = -3.0
## Dopamine change per working hour (replaces the awake drain).
@export_range(-100.0, 100.0, 0.5) var dopamine_working_hour: float = -5.0
## Sleep (tiredness) gained per awake hour.
@export_range(-100.0, 100.0, 0.5) var sleep_awake_hour: float = 4.0
## Rumination gained per awake hour.
@export_range(-100.0, 100.0, 0.5) var rumination_awake_hour: float = 3.0
## Extra rumination per hour of an active vibecoding session.
@export_range(-100.0, 100.0, 0.5) var rumination_vibecoding_hour: float = 6.0
## Stress gained per hour with a late project.
@export_range(-100.0, 100.0, 0.5) var stress_late_project_hour: float = 3.0
## Stress change per hour at leisure.
@export_range(-100.0, 100.0, 0.5) var stress_leisure_hour: float = -4.0

@export_group("Sleep and shower")
## Sleep change per hour slept (negative lowers tiredness).
@export_range(-100.0, 100.0, 0.5) var sleep_hour_loss: float = -10.0
## Stress change of a full sleep.
@export_range(-100.0, 100.0, 0.5) var stress_sleep_drop: float = -30.0
## Stress change of the shower that starts the elucubración buff (WEL-011).
@export_range(-100.0, 100.0, 0.5) var shower_stress_delta: float = -5.0

@export_group("Psychosis and buff")
## Sleep bar level, with the stress threshold, that starts the fictional psychosis (OQ-28).
@export_range(0.0, 100.0, 0.5) var psychosis_sleep_threshold: float = 90.0
@export_range(0.0, 100.0, 0.5) var psychosis_stress_threshold: float = 90.0
## Real seconds the elucubración buff lasts (OQ-26, WEL-009).
@export_range(1.0, 300.0, 0.5) var buff_duration_seconds: float = 30.0

## Design notes explaining the tuning assumptions for R5 review.
@export_multiline var notes: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
