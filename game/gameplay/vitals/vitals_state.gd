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
func adjust_bar_value(bar_id: StringName, delta: float) -> bool:
	if _reject_reentrant_mutation():
		return false
	if not _bar_values.has(bar_id):
		_warn_unknown("bar", bar_id)
		return false
	if not is_finite(delta):
		_warn_invalid_value("bar", bar_id)
		return false
	return set_bar_value(bar_id, _bar_values[bar_id] + delta)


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
