class_name PhoneTierData
extends Resource
## Pure-data schema for phone hardware upgrade tiers (ADR-0002, APP-011, OQ-31).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const MIN_DOPAMINE_FACTOR: float = 0.01
const MAX_DOPAMINE_FACTOR: float = 10.0
const VALID_STAGES: Array[StringName] = [&"always", &"freelancer", &"startup", &"enterprise"]

## Canonical stable identifier for this phone tier.
@export var id: StringName = &""
## Phone upgrade level (1 = starter phone, 2..3 = Ntronix upgrades).
@export_range(1, 3, 1) var level: int = 1
## Localized display name shown in UI and Ntronix catalog.
@export var display_name: String = ""
## Purchase price in lucas (0 for the starter level 1 phone).
@export_range(0, 100000, 1, "or_greater") var price: int = 0
## Multiplier applied to ScrollTok dopamine recovery for this phone level (OQ-31).
@export_range(0.01, 10.0, 0.05) var dopamine_factor: float = 1.0
## Feature or content unlock identifiers granted by this phone level (APP-011).
@export var unlocked_features: PackedStringArray = PackedStringArray()
## Matching ShopItemData.id in Ntronix (&"" for the non-purchasable starter phone).
@export var shop_item_id: StringName = &""
## Minimum progression stage required to obtain this phone tier (OQ-43).
@export var min_stage: StringName = &"freelancer"
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
