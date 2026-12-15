class_name ConsumablesInventory
extends RefCounted
## Inventory and timed modifiers for the D2 consumables (#158).
##
## The inventory stores up to [constant MAX_UNITS_PER_TYPE] units of each
## consumable and keeps at most one active modifier. Using a consumable consumes
## one unit and starts its effect; using another one replaces the active effect.
## The world consumes a unit gradually instead: [method open_unit] takes it and
## each bite or sip calls [method use_portion], which applies 1/N of the effect
## (N = [member ShopItemData.uses_per_unit]).
## Effects advance only through [method advance_game_hours], so durations are
## deterministic and never depend on OS time.
##
## The catalog (ids, display names and prices) is injected as [ShopItemData]
## resources loaded from `game/content/balance/shop/`. Work, duration, the
## end-of-effect stress and the instant bar deltas of each use come from
## [ConsumableEffectData] in `game/content/balance/leisure/consumables/`
## (19_state_modifiers.md section 1). The approved data has no zone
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

## Emitted after a successful [method use] with the instant bar changes of that
## item: bar id ([constant BAR_DOPAMINE], [constant BAR_STRESS],
## [constant BAR_SLEEP], [constant BAR_RUMINATION]) to a signed amount in the
## normalized [VitalsState] scale. Bars the item does not change are absent. A
## load never emits it.
signal bar_deltas_requested(deltas: Dictionary)

## Emitted when [method use_portion] refuses a portion. [param reason] is
## [constant REFUSAL_EFFECT_FULL]; nothing was applied and the caller keeps the portion.
signal portion_refused(item_id: StringName, reason: StringName)

## The active effect of the item already has its full duration left, so another
## portion would add nothing but its instant bar deltas (A09-005).
const REFUSAL_EFFECT_FULL: StringName = &"effect_full"

const MAX_UNITS_PER_TYPE: int = 9
const BASE_WORK_FACTOR: float = 1.0
const BASE_ZONE_FACTOR: float = 1.0

const WARNING_PREFIX: String = "ConsumablesInventory"
const TIME_EPSILON: float = 0.000001
const MINUTES_PER_GAME_HOUR: float = 60.0
## GDD 0-100 bar points per normalized [VitalsState] unit.
const STRESS_SCALE: float = 100.0

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_STRESS: StringName = &"stress"
const BAR_SLEEP: StringName = &"sleep"
const BAR_RUMINATION: StringName = &"rumination"
const BAR_IDS: Array[StringName] = [BAR_DOPAMINE, BAR_STRESS, BAR_SLEEP, BAR_RUMINATION]

const SAVE_KEY_UNITS: String = "units"
const SAVE_KEY_ACTIVE_ITEM: String = "active_item"
const SAVE_KEY_REMAINING_HOURS: String = "remaining_game_hours"
const SAVE_KEYS: Array[String] = [SAVE_KEY_UNITS, SAVE_KEY_ACTIVE_ITEM, SAVE_KEY_REMAINING_HOURS]
## Optional on load: saves from before per-portion effects lack it and get the
## item's full end penalty back.
const SAVE_KEY_STRESS_PENALTY: String = "stress_penalty"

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
		"bar_deltas": _bar_deltas_from_data(effect),
	}


## The 0-100 deltas of [param effect], normalized; zero deltas are left out.
static func _bar_deltas_from_data(effect: ConsumableEffectData) -> Dictionary:
	var raw: Dictionary = {
		BAR_DOPAMINE: effect.dopamine_delta,
		BAR_STRESS: effect.stress_delta,
		BAR_SLEEP: effect.sleep_delta,
		BAR_RUMINATION: effect.rumination_delta,
	}
	var deltas: Dictionary = {}
	for bar_id: StringName in raw:
		if not is_zero_approx(raw[bar_id]):
			deltas[bar_id] = raw[bar_id] / STRESS_SCALE  # same scale for every bar
	return deltas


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


## Consumes one unit of [param item_id], activates its effect and requests its
## instant bar deltas. An active effect is replaced without its end penalty.
## Returns false, changing nothing,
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
	var deltas: Dictionary = _effects[item_id].get("bar_deltas", {})
	if not deltas.is_empty():
		bar_deltas_requested.emit(deltas.duplicate())
	return true


## Portions one unit of [param item_id] holds, from
## [member ShopItemData.uses_per_unit]. 1 for an unknown item.
func get_portions(item_id: StringName) -> int:
	var item: ShopItemData = _items.get(item_id)
	return maxi(item.uses_per_unit, 1) if item != null else 1


## Takes one unit of [param item_id] to be consumed portion by portion and emits
## [signal item_used]. Applies no effect by itself. Returns false, changing
## nothing, for an unknown consumable or an empty stack.
func open_unit(item_id: StringName) -> bool:
	if not _has_effect(item_id):
		push_warning("%s: unknown consumable '%s'" % [WARNING_PREFIX, item_id])
		return false
	var units: int = _units.get(item_id, 0)
	if units <= 0:
		push_warning("%s: no units of '%s' left" % [WARNING_PREFIX, item_id])
		return false
	_units[item_id] = units - 1
	item_used.emit(item_id, _units[item_id])
	return true


## Applies one bite or sip of an opened [param item_id]: 1/N of its bar deltas,
## of its duration and of its end penalty, so N portions equal one [method use].
## The first portion starts the effect (replacing another item without its end
## penalty); later portions extend it, capped at the full item. The caller owns
## the portion count of the opened unit. Returns false for an unknown consumable
## and, with [signal portion_refused], while the effect is already full; callers
## ask [method is_effect_full] first so they do not spend the portion.
func use_portion(item_id: StringName) -> bool:
	if not _has_effect(item_id):
		push_warning("%s: unknown consumable '%s'" % [WARNING_PREFIX, item_id])
		return false
	if is_effect_full(item_id):
		portion_refused.emit(item_id, REFUSAL_EFFECT_FULL)
		return false
	var effect: Dictionary = _effects[item_id]
	var share: float = 1.0 / get_portions(item_id)
	var full_hours: float = float(effect["duration_game_hours"])
	var full_penalty: float = float(effect["stress_penalty_on_end"])
	if _active_item_id == item_id:
		_remaining_game_hours = minf(_remaining_game_hours + full_hours * share, full_hours)
		_active_stress_penalty = minf(_active_stress_penalty + full_penalty * share, full_penalty)
	else:
		_end_active_effect(false)
		_activate(item_id)
		_remaining_game_hours = full_hours * share
		_active_stress_penalty = full_penalty * share
		effect_started.emit(item_id, _remaining_game_hours)
	var deltas: Dictionary = effect.get("bar_deltas", {})
	if not deltas.is_empty():
		var portion: Dictionary = {}
		for bar_id: StringName in deltas:
			portion[bar_id] = float(deltas[bar_id]) * share
		bar_deltas_requested.emit(portion)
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


## True when [param item_id] is the active effect and has its full duration left,
## so a further portion would be refused.
func is_effect_full(item_id: StringName) -> bool:
	if _active_item_id != item_id or not _has_effect(item_id):
		return false
	var full_hours: float = float(_effects[item_id]["duration_game_hours"])
	return _remaining_game_hours >= full_hours - TIME_EPSILON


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


# --- Save (core_save.md) ---


## Save provider: units per item and the active effect with its time left and
## the end penalty accrued by its portions. The factors come back from content.
func to_save() -> Dictionary:
	return {
		SAVE_KEY_UNITS: _units.duplicate(),
		SAVE_KEY_ACTIVE_ITEM: _active_item_id,
		SAVE_KEY_REMAINING_HOURS: _remaining_game_hours,
		SAVE_KEY_STRESS_PENALTY: _active_stress_penalty,
	}


## Replaces the inventory and the active effect with [param data] from
## `to_save()`. Emits nothing, so a load neither starts nor ends an effect.
## Returns false and changes nothing for an unknown item, a count outside
## 0..[constant MAX_UNITS_PER_TYPE] or a time left outside the item duration.
func from_save(data: Dictionary) -> bool:
	var has_penalty: bool = data.has(SAVE_KEY_STRESS_PENALTY)
	if data.size() != SAVE_KEYS.size() + int(has_penalty) or not data.has_all(SAVE_KEYS):
		return _reject_save("expected the keys %s and optionally '%s'" % [SAVE_KEYS, SAVE_KEY_STRESS_PENALTY])
	var saved_units: Variant = data[SAVE_KEY_UNITS]
	var active_id: Variant = data[SAVE_KEY_ACTIVE_ITEM]
	var remaining: Variant = data[SAVE_KEY_REMAINING_HOURS]
	if not (saved_units is Dictionary) or typeof(active_id) != TYPE_STRING_NAME or typeof(remaining) != TYPE_FLOAT:
		return _reject_save("wrong field types")
	var units: Dictionary[StringName, int] = {}
	for item_id: Variant in saved_units:
		var count: Variant = saved_units[item_id]
		if typeof(item_id) != TYPE_STRING_NAME or not _has_effect(item_id):
			return _reject_save("unknown consumable '%s'" % [item_id])
		if typeof(count) != TYPE_INT or count < 0 or count > MAX_UNITS_PER_TYPE:
			return _reject_save("invalid count for '%s'" % [item_id])
		units[item_id] = count
	if active_id == &"":
		if remaining != 0.0:
			return _reject_save("no active effect needs no time left")
	elif not _has_effect(active_id):
		return _reject_save("unknown active consumable '%s'" % [active_id])
	elif not is_finite(remaining) or remaining <= TIME_EPSILON or remaining > float(_effects[active_id]["duration_game_hours"]):
		return _reject_save("time left of '%s' is outside its duration" % [active_id])
	var penalty: Variant = data.get(SAVE_KEY_STRESS_PENALTY, 0.0)
	if active_id != &"" and not has_penalty:
		penalty = float(_effects[active_id]["stress_penalty_on_end"])
	if typeof(penalty) != TYPE_FLOAT or not is_finite(penalty) or penalty < 0.0:
		return _reject_save("invalid end penalty")
	if active_id == &"" and penalty != 0.0:
		return _reject_save("no active effect needs no end penalty")
	if active_id != &"" and penalty > float(_effects[active_id]["stress_penalty_on_end"]) + TIME_EPSILON:
		return _reject_save("end penalty of '%s' exceeds the item" % [active_id])
	_units = units
	if active_id == &"":
		_clear_active()
	else:
		_activate(active_id)
		_remaining_game_hours = remaining
		_active_stress_penalty = penalty
	return true


func _reject_save(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false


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
	_clear_active()
	effect_ended.emit(ended_id)
	if apply_end_penalty and penalty > 0.0:
		stress_penalty_requested.emit(penalty)


func _clear_active() -> void:
	_active_item_id = &""
	_remaining_game_hours = 0.0
	_active_work_factor = BASE_WORK_FACTOR
	_active_zone_factor = BASE_ZONE_FACTOR
	_active_stress_penalty = 0.0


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
	# Optional, so an override without instant deltas stays valid.
	if effect.has("bar_deltas"):
		return _is_valid_bar_deltas(effect["bar_deltas"])
	return true


func _is_valid_bar_deltas(deltas: Variant) -> bool:
	if not (deltas is Dictionary):
		return false
	for bar_id: Variant in deltas:
		if not BAR_IDS.has(bar_id) or typeof(deltas[bar_id]) not in [TYPE_FLOAT, TYPE_INT]:
			return false
		if not is_finite(float(deltas[bar_id])):
			return false
	return true
