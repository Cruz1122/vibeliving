class_name ConsumableEffectData
extends Resource
## Pure-data schema for fictional D2 consumables and their simulated bar effects (ADR-0002, WEL-018, WEL-019, OQ-30).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

## Canonical stable identifier for this consumable effect definition.
@export var id: StringName = &""
## Matching ShopItemData.id in D2 (&"papas", &"speedmin", &"human").
@export var shop_item_id: StringName = &""
## Localized display name shown in D2 and quick access.
@export var display_name: String = ""
## Purchase price in lucas (matches D2 ShopItemData.price).
@export_range(1, 100000, 1, "or_greater") var price: int = 1
## Simulated dopamine bar delta.
@export_range(-100.0, 100.0, 0.5) var dopamine_delta: float = 0.0
## Simulated sleep (tiredness) bar delta (negative lowers tiredness).
@export_range(-100.0, 100.0, 0.5) var sleep_delta: float = 0.0
## Simulated stress bar delta (positive raises stress, negative lowers stress).
@export_range(-100.0, 100.0, 0.5) var stress_delta: float = 0.0
## Simulated elucubración (rumination) bar delta.
@export_range(-100.0, 100.0, 0.5) var rumination_delta: float = 0.0
## Active duration of the consumable effect in in-game minutes (OQ-30).
@export_range(0.0, 1440.0, 5.0, "or_greater") var duration_game_minutes: float = 0.0
## Minimum cooldown between uses in in-game minutes.
@export_range(0.0, 1440.0, 5.0, "or_greater") var cooldown_game_minutes: float = 0.0
## Neutral fictional description with zero health advice or medical claims (WEL-019).
@export_multiline var description: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true
