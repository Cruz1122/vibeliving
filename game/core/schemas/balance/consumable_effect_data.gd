class_name ConsumableEffectData
extends Resource
## Pure-data schema for fictional D2 consumables and their simulated effects (ADR-0002, WEL-018, WEL-019, OQ-30).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const MIN_WORK_MULTIPLIER: float = 0.01
const MAX_WORK_MULTIPLIER: float = 5.0

## Canonical stable identifier for this consumable effect definition.
@export var id: StringName = &""
## Matching ShopItemData.id in D2 (&"papas", &"speedmin").
@export var shop_item_id: StringName = &""
## Localized display name shown in D2 and quick access.
@export var display_name: String = ""
## Purchase price in lucas (matches D2 ShopItemData.price).
@export_range(1, 100000, 1, "or_greater") var price: int = 1
## Work-per-hit multiplier during active duration (OQ-30: 1.10 papas, 1.25 Speedmin).
@export_range(0.01, 5.0, 0.05) var work_multiplier: float = 1.0
## Simulated stress bar delta applied when the effect expires (OQ-30: +10.0 for Speedmin).
@export_range(-100.0, 100.0, 0.5) var end_stress_delta: float = 0.0
## Simulated dopamine bar delta on use.
@export_range(-100.0, 100.0, 0.5) var dopamine_delta: float = 0.0
## Simulated sleep (tiredness) bar delta on use (negative lowers tiredness).
@export_range(-100.0, 100.0, 0.5) var sleep_delta: float = 0.0
## Simulated stress bar delta on use (positive raises stress, negative lowers stress).
@export_range(-100.0, 100.0, 0.5) var stress_delta: float = 0.0
## Simulated elucubración (rumination) bar delta on use.
@export_range(-100.0, 100.0, 0.5) var rumination_delta: float = 0.0
## Active duration of the consumable effect in in-game minutes (OQ-30).
@export_range(0.0, 1440.0, 5.0, "or_greater") var duration_game_minutes: float = 0.0
## Minimum cooldown between uses in in-game minutes.
@export_range(0.0, 1440.0, 5.0, "or_greater") var cooldown_game_minutes: float = 0.0
## Neutral fictional description with zero health advice or medical claims (WEL-019).
@export_multiline var description: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
