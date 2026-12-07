class_name EmployeeArchetypeData
extends Resource
## Pure-data schema for employee hiring archetypes (ADR-0002, EMP-004, EMP-005).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const VALID_LEVELS: Array[StringName] = [&"junior", &"intermediate", &"senior"]

## Canonical stable identifier for this employee archetype.
@export var id: StringName = &""
## Localized display name shown in candidate presets.
@export var display_name: String = ""
## Seniority tier (&"junior", &"intermediate", or &"senior").
@export var level: StringName = &"junior"
## Baseline work units produced per game hour while working (18_balance_baseline.md).
@export_range(0.1, 50.0, 0.5) var work_units_per_hour: float = 4.0
## Normalized base productivity tendency in [0.0, 1.0] (EMP-005).
@export_range(0.0, 1.0, 0.05) var productivity: float = 0.5
## Normalized social skill in [0.0, 1.0]: probability of resolving a meeting or
## a negotiation to the employee's favour (EMP-005, OQ-25, OQ-41). Provisional.
@export_range(0.0, 1.0, 0.05) var social: float = 0.5
## Normalized tendency to keep working without supervision in [0.0, 1.0] (EMP-005, OQ-34).
@export_range(0.0, 1.0, 0.05) var discipline: float = 0.5
## Normalized tendency to get distracted on ScrollTok when unsupervised in [0.0, 1.0] (EMP-005).
@export_range(0.0, 1.0, 0.05) var scrolltok_dependency: float = 0.5
## Daily payroll salary in lucas (18_balance_baseline.md).
@export_range(1, 100000, 1, "or_greater") var daily_salary: int = 150
## Brief humorous archetype summary shown in candidate views (EMP-004, WEL-019 compliant).
@export_multiline var description: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
