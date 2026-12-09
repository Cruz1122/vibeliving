class_name VaperTierData
extends Resource
## Pure-data schema for fictional vaper tiers sold at Ntronix (ADR-0002, WEL-016, WEL-019, OQ-31).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const VALID_STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]

## Canonical stable identifier for this vaper tier.
@export var id: StringName = &""
## Vaper upgrade level (1..3).
@export_range(1, 3, 1) var level: int = 1
## Localized display name shown in Ntronix and quick access.
@export var display_name: String = ""
## Purchase price in lucas (matches Ntronix ShopItemData.price).
@export_range(1, 100000, 1, "or_greater") var price: int = 100
## Simulated stress bar delta applied on use (negative lowers stress).
@export_range(-100.0, 100.0, 0.5) var stress_delta: float = 0.0
## Simulated dopamine bar delta applied on use (OQ-31: +15, +25, +40).
@export_range(-100.0, 100.0, 0.5) var dopamine_delta: float = 0.0
## Simulated elucubración (rumination) bar delta applied on use.
@export_range(-100.0, 100.0, 0.5) var rumination_delta: float = 0.0
## Duration of the simulated effect in in-game minutes.
@export_range(0.0, 1440.0, 1.0, "or_greater") var effect_duration_game_minutes: float = 0.0
## Matching ShopItemData.id in Ntronix.
@export var shop_item_id: StringName = &""
## Minimum progression stage required to purchase this vaper tier (OQ-43).
@export var min_stage: StringName = &"freelancer"
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
