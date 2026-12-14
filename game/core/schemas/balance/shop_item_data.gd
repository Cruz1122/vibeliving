class_name ShopItemData
extends Resource
## Pure-data schema for shop catalog items in D2 and Ntronix (ADR-0002, ECO-022, WLD-018, WLD-019).
## Contains exported configuration properties and structural bounds only; no gameplay logic.

const VALID_SHOPS: Array[StringName] = [&"d2", &"ntronix", &"barrio"]
const VALID_STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]

## Canonical stable identifier for this shop catalog entry.
@export var id: StringName = &""
## Localized display name shown in the shop catalog UI.
@export var display_name: String = ""
## Shop identifier that stocks this item (&"d2", &"ntronix" or &"barrio").
@export var shop_id: StringName = &"d2"
## Other shops that sell the same product at the same price (WLD-015, OQ-42: the tienda de
## barrio resells D2 papas). The product keeps one id and one price source; an empty list is
## the v1.0 behavior.
@export var also_sold_in: Array[StringName] = []
## Functional catalog category (e.g. &"consumable", &"furniture", &"decoration", &"leisure", &"phone", &"vaper", &"computer").
@export var category: StringName = &""
## Purchase price in lucas (ECO-022, OQ-05).
@export_range(1, 100000, 1, "or_greater") var price: int = 1
## Optional price per stage (BAL-D4, A28-010). A stage missing from this map
## charges [member price], which is also the Freelancer price of an item that
## lists the three stages.
@export var stage_prices: Dictionary[StringName, int] = {}
## Minimum progression stage required to unlock this item (WLD-018, OQ-43).
@export var min_stage: StringName = &"freelancer"
## Whether the player can resell this item back to Ntronix (consumables are non-resellable per OQ-06).
@export var resellable: bool = true
## Fraction of purchase price recovered when reselling (0.0 for non-resellable items).
@export_range(0.0, 1.0, 0.05) var resell_ratio: float = 0.5
## Portions one unit holds before it is empty and thrown away: bites of a
## papas packet, sips of a Speedmin can. Each portion applies 1/N of the
## consumable effect. Non-consumables keep 1.
@export_range(1, 20, 1) var uses_per_unit: int = 1
## Seconds of holding the use button that make one portion of a held
## consumable (Speedmin sips). Releasing mid-tick applies nothing. 0 keeps one
## portion per use animation (papas bites).
@export_range(0.0, 5.0, 0.05) var hold_tick_seconds: float = 0.0
## Neutral fictional catalog description with zero health claims or consumption advice (WEL-019).
@export_multiline var description: String = ""
## Marks whether balance values are still provisional pending R5 sign-off (ADR-0002).
@export var is_provisional: bool = true

