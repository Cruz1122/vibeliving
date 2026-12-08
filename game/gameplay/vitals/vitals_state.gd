class_name VitalsState
extends RefCounted
## Authoritative well-being state for a single worker (#35 / #36).
##
## Owns the four normalized well-being bars, their effective capacities and the
## four continuous attributes. One instance represents exactly one worker: there
## is no shared or global state, so two instances never influence each other.
##
## Balance data is injected by the caller. This module never hardcodes initial
## values, rates, vice catalogs or penalties: those come from data approved by R5
## once the `VitalsConfig` schema exists in `game/core/schemas/`.

## Emitted after the authoritative state is updated. The six-field payload is
## the canonical interface in `docs/contracts/gameplay_vitals.md`.
signal value_changed(
	category: StringName,
	id: StringName,
	new_value: float,
	affected_bar_id: StringName,
	affected_bar_value: float,
	affected_bar_capacity: float
)

## Canonical bar ids; they must stay identical to the HUD contract (#9).
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]

## Canonical continuous attribute ids.
const ATTRIBUTE_IDS: Array[StringName] = [&"vibecoding", &"sawing", &"tunnel_focus", &"stamina"]

const MIN_VALUE: float = 0.0
const MAX_VALUE: float = 1.0
const EMPTY_NAME: StringName = &""
const UNUSED_VALUE: float = -1.0
const WARNING_PREFIX: String = "VitalsState"
const CATEGORY_BAR: StringName = &"bar"
const CATEGORY_ATTRIBUTE: StringName = &"attribute"

const SAVE_KEY_BARS: String = "bars"
const SAVE_KEY_CAPACITIES: String = "capacities"
const SAVE_KEY_ATTRIBUTES: String = "attributes"
const SAVE_KEYS: Array[String] = [SAVE_KEY_BARS, SAVE_KEY_CAPACITIES, SAVE_KEY_ATTRIBUTES]

var _bar_values: Dictionary[StringName, float] = {}
var _bar_capacities: Dictionary[StringName, float] = {}
var _attribute_values: Dictionary[StringName, float] = {}
var _is_emitting_value_changed: bool = false


func _init() -> void:
	for bar_id: StringName in BAR_IDS:
		_bar_values[bar_id] = MIN_VALUE
		_bar_capacities[bar_id] = MAX_VALUE
	for attribute_id: StringName in ATTRIBUTE_IDS:
		_attribute_values[attribute_id] = MIN_VALUE


## Returns the normalized value (0.0-1.0) of [param bar_id], or 0.0 if unknown.
func get_bar_value(bar_id: StringName) -> float:
	if not _bar_values.has(bar_id):
		_warn_unknown("bar", bar_id)
		return MIN_VALUE
	return _bar_values[bar_id]


## Returns the effective capacity (0.0-1.0) of [param bar_id], or 1.0 if unknown.
## The base capacity is 1.0 until an approved vice penalty reduces it.
func get_bar_capacity(bar_id: StringName) -> float:
	if not _bar_capacities.has(bar_id):
		_warn_unknown("bar", bar_id)
		return MAX_VALUE
	return _bar_capacities[bar_id]


## Returns the normalized value (0.0-1.0) of [param attribute_id], or 0.0 if unknown.
func get_attribute_value(attribute_id: StringName) -> float:
	if not _attribute_values.has(attribute_id):
		_warn_unknown("attribute", attribute_id)
		return MIN_VALUE
	return _attribute_values[attribute_id]


## Stores [param value] as the new value of [param bar_id], clamped to
## `[0.0, capacity]`. Emits [signal value_changed] only when the stored value
## actually changes. Finite out-of-range values are clamped with a warning.
## Returns false for unknown ids, non-finite input, or synchronous reentrant
## mutation from a [signal value_changed] handler.
func set_bar_value(bar_id: StringName, value: float) -> bool:
	if _reject_reentrant_mutation():
		return false
	if not _bar_values.has(bar_id):
		_warn_unknown("bar", bar_id)
		return false
	if not is_finite(value):
		_warn_invalid_value("bar", bar_id)
		return false
	var capacity: float = _bar_capacities[bar_id]
	if value < MIN_VALUE or value > capacity:
		_warn_clamped_value("bar", bar_id, value, MIN_VALUE, capacity)
	var clamped: float = clampf(value, MIN_VALUE, capacity)
	if is_equal_approx(_bar_values[bar_id], clamped):
		return true
	_bar_values[bar_id] = clamped
	_emit_value_changed(CATEGORY_BAR, bar_id, clamped, bar_id, clamped, capacity)
	return true


## Adds [param delta] to [param bar_id] and clamps the result. Intended for
## consumers that apply effects (notifications, vibecoding, supplies) so they
## never perform a read-modify-write against the authoritative state.
## Saturation at 0 or at capacity is silent: effects keep ticking after a bar
## is already full or empty. [method set_bar_value] still warns when an
## absolute write arrives outside the range.
func adjust_bar_value(bar_id: StringName, delta: float) -> bool:
	if _reject_reentrant_mutation():
		return false
	if not _bar_values.has(bar_id):
		_warn_unknown("bar", bar_id)
		return false
	if not is_finite(delta):
		_warn_invalid_value("bar", bar_id)
		return false
	var capacity: float = _bar_capacities[bar_id]
	return set_bar_value(bar_id, clampf(_bar_values[bar_id] + delta, MIN_VALUE, capacity))


## Stores [param value] as the new value of [param attribute_id], clamped to
## `[0.0, 1.0]`. Emits [signal value_changed] only when the stored value
## actually changes. Finite out-of-range values are clamped with a warning.
## Returns false for unknown ids, non-finite input, or synchronous reentrant
## mutation from a [signal value_changed] handler.
func set_attribute_value(attribute_id: StringName, value: float) -> bool:
	if _reject_reentrant_mutation():
		return false
	if not _attribute_values.has(attribute_id):
		_warn_unknown("attribute", attribute_id)
		return false
	if not is_finite(value):
		_warn_invalid_value("attribute", attribute_id)
		return false
	if value < MIN_VALUE or value > MAX_VALUE:
		_warn_clamped_value("attribute", attribute_id, value, MIN_VALUE, MAX_VALUE)
	var clamped: float = clampf(value, MIN_VALUE, MAX_VALUE)
	if is_equal_approx(_attribute_values[attribute_id], clamped):
		return true
	_attribute_values[attribute_id] = clamped
	_emit_value_changed(
		CATEGORY_ATTRIBUTE,
		attribute_id,
		clamped,
		EMPTY_NAME,
		UNUSED_VALUE,
		UNUSED_VALUE
	)
	return true


## Save section for `SaveService` (#207, SAV-002): bar values, effective
## capacities and attributes, keyed by canonical id.
func to_save() -> Dictionary:
	return {
		SAVE_KEY_BARS: _bar_values.duplicate(),
		SAVE_KEY_CAPACITIES: _bar_capacities.duplicate(),
		SAVE_KEY_ATTRIBUTES: _attribute_values.duplicate(),
	}


## Replaces the whole state with a section from [method to_save]. Returns false,
## changing nothing, for a malformed section or a value outside its range. Emits
## no [signal value_changed]: whoever shows the bars reads them again after a
## load.
func from_save(data: Dictionary) -> bool:
	if _reject_reentrant_mutation():
		return false
	if not (data.size() == SAVE_KEYS.size() and data.has_all(SAVE_KEYS)):
		return _reject_save("expected exactly the keys %s" % [SAVE_KEYS])
	var capacities: Dictionary[StringName, float] = {}
	if not _read_save_values(data[SAVE_KEY_CAPACITIES], BAR_IDS, {}, capacities):
		return _reject_save("capacities must map every bar id to a float in [0, 1]")
	var bars: Dictionary[StringName, float] = {}
	if not _read_save_values(data[SAVE_KEY_BARS], BAR_IDS, capacities, bars):
		return _reject_save("bars must map every bar id to a float in [0, capacity]")
	var attributes: Dictionary[StringName, float] = {}
	if not _read_save_values(data[SAVE_KEY_ATTRIBUTES], ATTRIBUTE_IDS, {}, attributes):
		return _reject_save("attributes must map every attribute id to a float in [0, 1]")
	_bar_values = bars
	_bar_capacities = capacities
	_attribute_values = attributes
	return true


## Copies [param source] into [param target] in canonical id order. Each value
## must be a float in `[0, maximum]`, where the maximum is the matching entry of
## [param maximums] or 1.0 when it has none.
func _read_save_values(
	source: Variant,
	ids: Array[StringName],
	maximums: Dictionary[StringName, float],
	target: Dictionary[StringName, float]
) -> bool:
	if typeof(source) != TYPE_DICTIONARY or source.size() != ids.size():
		return false
	for id: StringName in ids:
		var value: Variant = source.get(id)
		if typeof(value) != TYPE_FLOAT or not is_finite(value):
			return false
		if value < MIN_VALUE or value > maximums.get(id, MAX_VALUE):
			return false
		target[id] = value
	return true


func _reject_save(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false


func _emit_value_changed(
	category: StringName,
	id: StringName,
	new_value: float,
	affected_bar_id: StringName,
	affected_bar_value: float,
	affected_bar_capacity: float
) -> void:
	_is_emitting_value_changed = true
	value_changed.emit(
		category,
		id,
		new_value,
		affected_bar_id,
		affected_bar_value,
		affected_bar_capacity
	)
	_is_emitting_value_changed = false


func _reject_reentrant_mutation() -> bool:
	if not _is_emitting_value_changed:
		return false
	push_warning(
		"%s: synchronous mutation during value_changed was rejected; defer the mutation instead."
		% WARNING_PREFIX
	)
	return true


func _warn_unknown(kind: String, id: StringName) -> void:
	push_warning("%s: unknown %s id '%s'." % [WARNING_PREFIX, kind, id])


func _warn_invalid_value(kind: String, id: StringName) -> void:
	push_warning("%s: non-finite value rejected for %s '%s'." % [WARNING_PREFIX, kind, id])


func _warn_clamped_value(kind: String, id: StringName, value: float, minimum: float, maximum: float) -> void:
	push_warning(
		"%s: %s '%s' value %s is outside [%s, %s] and will be clamped."
		% [WARNING_PREFIX, kind, id, value, minimum, maximum]
	)
