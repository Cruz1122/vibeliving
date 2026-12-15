class_name VibecodingConfigData
extends Resource
## Pure-data schema for the vibecoding session tunables (ADR-0002, ECO-018, VIB-005, OQ-18,
## OQ-52, BAL-D2). Contains exported configuration properties and structural bounds only.
## Per-tool and per-computer factors stay in ToolTierData and ComputerTierData.

## Canonical stable identifier for this vibecoding configuration.
@export var id: StringName = &""
## Zone width as a share of the bar before any hit shrinks it.
@export_range(0.05, 1.0, 0.01) var zone_ratio: float = 0.20
## Floor of the zone ramp: the zone never narrows below this share of the bar (BAL-D2).
@export_range(0.05, 1.0, 0.01) var min_zone_ratio: float = 0.12
## Seconds the sweep takes to cross the bar before any hit speeds it up.
@export_range(0.1, 10.0, 0.05) var base_crossing_seconds: float = 2.0
## Multiplier applied to the crossing time on every hit (below 1 speeds the sweep up).
@export_range(0.5, 1.0, 0.01) var speed_factor: float = 0.88
## Floor of the sweep ramp, in seconds per crossing (BAL-D2).
@export_range(0.1, 10.0, 0.05) var min_crossing_seconds: float = 0.9
## Multiplier applied to the zone width on every hit (below 1 narrows the zone).
@export_range(0.5, 1.0, 0.01) var zone_shrink_factor: float = 0.95
## Work units a hit adds before the tool, equipment, state and buff factors.
@export_range(0.0, 100.0, 0.1) var hit_work_units: float = 1.0
## Minimum distance the zone centre jumps after a hit, as a share of the bar.
@export_range(0.0, 1.0, 0.01) var zone_jump_distance: float = 0.25
## Contract quality points a miss costs.
@export_range(-100.0, 0.0, 0.1) var miss_quality_delta: float = -0.5
## Stress, in normalized bar units, a miss adds (0.02 equals 2 points of 100).
@export_range(0.0, 1.0, 0.005) var miss_stress_delta: float = 0.02
## Design notes explaining the tuning assumptions for R5 review.
@export_multiline var notes: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
