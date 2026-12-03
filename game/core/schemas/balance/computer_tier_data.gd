class_name ComputerTierData
extends Resource
## Pure-data schema for physical computer equipment tiers (ADR-0002, VIB-016, VIB-022, VIB-023).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const MIN_EQUIPMENT_FACTOR: float = 0.01
const MAX_EQUIPMENT_FACTOR: float = 10.0
const VALID_STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]

## Canonical stable identifier for this computer tier.
@export var id: StringName = &""
## Numeric equipment tier index (1..4).
@export_range(1, 4, 1) var tier: int = 1
## Localized display name shown in Ntronix and station details.
@export var display_name: String = ""
## One-time purchase price in lucas.
@export_range(1, 100000, 1, "or_greater") var price: int = 300
## Positive bounded equipment multiplier applied to station work (VIB-016, OQ-19).
@export_range(0.01, 10.0, 0.05) var equipment_factor: float = 1.0
## Minimum progression stage required to purchase this computer (WLD-018, OQ-43).
@export var min_stage: StringName = &"freelancer"
## Shop identifier where this computer is sold (&"ntronix").
@export var shop_id: StringName = &"ntronix"
## Fraction of purchase price recovered when reselling the asset (OQ-06).
@export_range(0.0, 1.0, 0.05) var resell_ratio: float = 0.5
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
