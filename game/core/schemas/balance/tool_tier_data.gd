class_name ToolTierData
extends Resource
## Pure-data schema for vibecoding tool subscription tiers (ADR-0002, VIB-016, VIB-018).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const MIN_WORK_FACTOR: float = 0.01
const MAX_WORK_FACTOR: float = 20.0
const MIN_ZONE_FACTOR: float = 0.5
const MAX_ZONE_FACTOR: float = 2.0
const VALID_STAGES: Array[StringName] = [&"always", &"freelancer", &"startup", &"enterprise"]

## Canonical stable identifier for this tool tier.
@export var id: StringName = &""
## Numeric tier index (0 for contingency mode, 1..4 for GDD levels I..IV).
@export_range(0, 4, 1) var tier: int = 0
## Localized display name shown in station panels and Crews.
@export var display_name: String = ""
## Subscription cost per station every 5 game days, in lucas (0 for contingency).
@export_range(0, 100000, 1, "or_greater") var price_per_5_days: int = 0
## Positive bounded work-per-hit multiplier (VIB-016).
@export_range(0.01, 20.0, 0.05) var work_factor: float = 1.0
## Multiplier of the timing-bar zone width (VIB-019): equal or wider at each higher tier.
@export_range(0.5, 2.0, 0.05) var zone_factor: float = 1.0
## Minimum progression stage required to select this tool (&"always", &"freelancer", &"startup", &"enterprise").
@export var min_stage: StringName = &"freelancer"
## True only for the free fallback mode used when a station has no active subscription (OQ-03).
@export var is_contingency: bool = false
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
