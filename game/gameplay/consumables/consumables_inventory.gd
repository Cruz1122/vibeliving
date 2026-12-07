class_name ConsumablesInventory
extends RefCounted
## Inventory and timed modifiers for the D2 consumables (#158).
##
## The inventory stores up to [constant MAX_UNITS_PER_TYPE] units of each
## consumable and keeps at most one active modifier. Using a consumable consumes
## one unit and starts its effect; using another one replaces the active effect.
## Effects advance only through [method advance_game_hours], so durations are
## deterministic and never depend on OS time.
##
## The catalog (ids, display names and prices) is injected as [ShopItemData]
## resources loaded from `game/content/balance/shop/`. Work, duration and the
## end-of-effect stress come from [ConsumableEffectData] in
## `game/content/balance/leisure/consumables/`. The approved data has no zone
## multiplier, so an active effect leaves the zone at [constant BASE_ZONE_FACTOR].

## Emitted after a successful [method use], with the units left for that item.
signal item_used(item_id: StringName, remaining_units: int)

## Emitted when a consumable effect becomes active.
signal effect_started(item_id: StringName, duration_game_hours: float)

## Emitted when the active effect stops, either by duration or by replacement.
signal effect_ended(item_id: StringName)

## Emitted when a naturally expired effect adds stress. [param amount] is in the
## normalized [VitalsState] scale: 0.10 equals 10 points on the GDD 0-100 scale.
signal stress_penalty_requested(amount: float)

const MAX_UNITS_PER_TYPE: int = 9
const BASE_WORK_FACTOR: float = 1.0
const BASE_ZONE_FACTOR: float = 1.0

const WARNING_PREFIX: String = "ConsumablesInventory"
const TIME_EPSILON: float = 0.000001
const MINUTES_PER_GAME_HOUR: float = 60.0
const STRESS_SCALE: float = 100.0

## Approved consumable effects (OQ-30). Human was removed from this catalog.
const APPROVED_EFFECTS: Array[ConsumableEffectData] = [
	preload("res://game/content/balance/leisure/consumables/consumable_papas.tres"),
	preload("res://game/content/balance/leisure/consumables/consumable_speedmin.tres"),
]

var _items: Dictionary[StringName, ShopItemData] = {}
var _effects: Dictionary = {}
var _units: Dictionary[StringName, int] = {}

var _active_item_id: StringName = &""
var _remaining_game_hours: float = 0.0
var _active_work_factor: float = BASE_WORK_FACTOR
var _active_zone_factor: float = BASE_ZONE_FACTOR
var _active_stress_penalty: float = 0.0


## Builds an inventory from the approved [param catalog]. Only entries whose
## category is `&"consumable"` are kept. Effects come from
## [constant APPROVED_EFFECTS]. [param effect_overrides] replaces a whole entry
## by shop item id; invalid entries are dropped with a warning.
func _init(catalog: Array[ShopItemData], effect_overrides: Dictionary = {}) -> void:
	for entry: ShopItemData in catalog:
		if entry == null or entry.category != &"consumable":
			continue
		_items[entry.id] = entry

	var source: Dictionary = {}
	for effect: ConsumableEffectData in APPROVED_EFFECTS:
		if effect == null or effect.shop_item_id == &"":
			continue
		source[effect.shop_item_id] = _effect_from_data(effect)
	source.merge(effect_overrides, true)
	_effects = _valid_effects(source)


static func _effect_from_data(effect: ConsumableEffectData) -> Dictionary:
	return {
		"work_factor": effect.work_multiplier,
		"zone_factor": BASE_ZONE_FACTOR,
		"duration_game_hours": effect.duration_game_minutes / MINUTES_PER_GAME_HOUR,
		"stress_penalty_on_end": maxf(effect.end_stress_delta, 0.0) / STRESS_SCALE,
	}


## Adds up to [param units] units of [param item_id], capped per type. Returns
## the number actually stored: 0 for an unknown consumable, a non-positive count
## or a full stack.
func add(item_id: StringName, units: int = 1) -> int:
	if not _has_effect(item_id):
		push_warning("%s: unknown consumable '%s'" % [WARNING_PREFIX, item_id])
		return 0
	if units <= 0:
		push_warning("%s: units must be positive, got %d" % [WARNING_PREFIX, units])
		return 0
	var current: int = _units.get(item_id, 0)
	var accepted: int = mini(units, MAX_UNITS_PER_TYPE - current)
	if accepted <= 0:
		return 0
	_units[item_id] = current + accepted
	return accepted


## Units of [param item_id] currently stored.
func get_count(item_id: StringName) -> int:
	return _units.get(item_id, 0)


## Price in lucas, read from the injected content catalog. Returns 0 for an
## unknown item.
func get_price(item_id: StringName) -> int:
	var item: ShopItemData = _items.get(item_id)
	if item == null:
		push_warning("%s: unknown consumable '%s'" % [WARNING_PREFIX, item_id])
		return 0
	return item.price


## Consumes one unit of [param item_id] and activates its effect. An active
## effect is replaced without its end penalty. Returns false, changing nothing,
## for an unknown consumable or an empty stack.
func use(item_id: StringName) -> bool:
	if not _has_effect(item_id):
		push_warning("%s: unknown consumable '%s'" % [WARNING_PREFIX, item_id])
		return false
	var units: int = _units.get(item_id, 0)
	if units <= 0:
		push_warning("%s: no units of '%s' left" % [WARNING_PREFIX, item_id])
		return false

	_end_active_effect(false)
	_units[item_id] = units - 1
	_activate(item_id)
	item_used.emit(item_id, _units[item_id])
	effect_started.emit(item_id, _remaining_game_hours)
	return true


## Advances game time by [param hours]. When the active effect reaches its
## duration it ends, emits its end penalty and the base factors apply again.
## Negative or non-finite values are rejected.
func advance_game_hours(hours: float) -> void:
	if not is_finite(hours) or hours < 0.0:
		push_warning("%s: hours must be finite and >= 0, got %s" % [WARNING_PREFIX, hours])
		return
	if _active_item_id == &"" or hours == 0.0:
		return
	_remaining_game_hours = maxf(0.0, _remaining_game_hours - hours)
	if _remaining_game_hours <= TIME_EPSILON:
		_end_active_effect(true)


func is_effect_active() -> bool:
	return _active_item_id != &""


func get_active_item_id() -> StringName:
	return _active_item_id


func get_remaining_game_hours() -> float:
	return _remaining_game_hours


## Multiplier for the work of every vibecoding hit (#117). 1.0 with no effect.
func get_work_factor() -> float:
	return _active_work_factor


## Alias of [method get_work_factor] matching the optional `attributes`
## collaborator of [VibecodingSession].
func get_work_multiplier() -> float:
	return _active_work_factor


## Multiplier for the effective zone width (#117). 1.0 with no effect, 1.10 for
## Human.
func get_zone_factor() -> float:
	return _active_zone_factor


func _activate(item_id: StringName) -> void:
	var effect: Dictionary = _effects[item_id]
	_active_item_id = item_id
	_remaining_game_hours = float(effect["duration_game_hours"])
	_active_work_factor = float(effect["work_factor"])
	_active_zone_factor = float(effect["zone_factor"])
	_active_stress_penalty = float(effect["stress_penalty_on_end"])


## Stops the active effect. [param apply_end_penalty] is true only for natural
## expiry, so replacing Speedmin does not trigger its stress crash.
func _end_active_effect(apply_end_penalty: bool) -> void:
	if _active_item_id == &"":
		return
	var ended_id: StringName = _active_item_id
	var penalty: float = _active_stress_penalty
	_active_item_id = &""
	_remaining_game_hours = 0.0
	_active_work_factor = BASE_WORK_FACTOR
	_active_zone_factor = BASE_ZONE_FACTOR
	_active_stress_penalty = 0.0
	effect_ended.emit(ended_id)
	if apply_end_penalty and penalty > 0.0:
		stress_penalty_requested.emit(penalty)


func _has_effect(item_id: StringName) -> bool:
	return _items.has(item_id) and _effects.has(item_id)


func _valid_effects(source: Dictionary) -> Dictionary:
	var validated: Dictionary = {}
	for raw_id: Variant in source:
		if typeof(raw_id) != TYPE_STRING_NAME or not _is_valid_effect(source[raw_id]):
			push_warning("%s: invalid effect definition for '%s'" % [WARNING_PREFIX, raw_id])
			continue
		validated[raw_id] = source[raw_id]
	return validated


func _is_valid_effect(effect: Variant) -> bool:
	if not (effect is Dictionary):
		return false
	for key: String in [
		"work_factor", "zone_factor", "duration_game_hours", "stress_penalty_on_end",
	]:
		if not effect.has(key) or typeof(effect[key]) not in [TYPE_FLOAT, TYPE_INT]:
			return false
		if not is_finite(float(effect[key])):
			return false
	if float(effect["work_factor"]) <= 0.0 or float(effect["zone_factor"]) <= 0.0:
		return false
	if float(effect["duration_game_hours"]) <= 0.0:
		return false
	if float(effect["stress_penalty_on_end"]) < 0.0:
		return false
	return true
