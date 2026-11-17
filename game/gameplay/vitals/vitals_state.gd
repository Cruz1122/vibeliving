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

## Emitted when a bar value actually changes. The signature matches the
## composition contract consumed by `AppRoot.bind_vitals_to_hud` (#78).
signal bar_changed(bar_id: StringName, new_value: float)

## Emitted when an attribute value actually changes.
signal attribute_changed(attribute_id: StringName, new_value: float)

## Canonical bar ids; they must stay identical to the HUD contract (#9).
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]

## Canonical continuous attribute ids.
const ATTRIBUTE_IDS: Array[StringName] = [&"vibecoding", &"sawing", &"tunnel_focus", &"stamina"]

const MIN_VALUE: float = 0.0
const MAX_VALUE: float = 1.0
const WARNING_PREFIX: String = "VitalsState"

var _bar_values: Dictionary[StringName, float] = {}
var _bar_capacities: Dictionary[StringName, float] = {}
var _attribute_values: Dictionary[StringName, float] = {}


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


## Returns the effective capacity (0.0-1.0) of [param bar_id], or 0.0 if unknown.
## The base capacity is 1.0 until an approved vice penalty reduces it.
func get_bar_capacity(bar_id: StringName) -> float:
	if not _bar_capacities.has(bar_id):
		_warn_unknown("bar", bar_id)
		return MIN_VALUE
	return _bar_capacities[bar_id]


## Returns the normalized value (0.0-1.0) of [param attribute_id], or 0.0 if unknown.
func get_attribute_value(attribute_id: StringName) -> float:
	if not _attribute_values.has(attribute_id):
		_warn_unknown("attribute", attribute_id)
		return MIN_VALUE
	return _attribute_values[attribute_id]


## Stores [param value] as the new value of [param bar_id], clamped to
## `[0.0, capacity]`. Emits [signal bar_changed] only when the stored value
## actually changes. Returns false for unknown ids or NaN input.
func set_bar_value(bar_id: StringName, value: float) -> bool:
	if not _bar_values.has(bar_id):
		_warn_unknown("bar", bar_id)
		return false
	if is_nan(value):
		_warn_invalid_value("bar", bar_id)
		return false
	var clamped: float = clampf(value, MIN_VALUE, _bar_capacities[bar_id])
	if is_equal_approx(_bar_values[bar_id], clamped):
		return true
	_bar_values[bar_id] = clamped
	bar_changed.emit(bar_id, clamped)
	return true


## Adds [param delta] to [param bar_id] and clamps the result. Intended for
## consumers that apply effects (notifications, vibecoding, supplies) so they
## never perform a read-modify-write against the authoritative state.
func adjust_bar_value(bar_id: StringName, delta: float) -> bool:
	if not _bar_values.has(bar_id):
		_warn_unknown("bar", bar_id)
		return false
	if is_nan(delta):
		_warn_invalid_value("bar", bar_id)
		return false
	return set_bar_value(bar_id, _bar_values[bar_id] + delta)


## Stores [param value] as the new value of [param attribute_id], clamped to
## `[0.0, 1.0]`. Emits [signal attribute_changed] only when the stored value
## actually changes. Returns false for unknown ids or NaN input.
func set_attribute_value(attribute_id: StringName, value: float) -> bool:
	if not _attribute_values.has(attribute_id):
		_warn_unknown("attribute", attribute_id)
		return false
	if is_nan(value):
		_warn_invalid_value("attribute", attribute_id)
		return false
	var clamped: float = clampf(value, MIN_VALUE, MAX_VALUE)
	if is_equal_approx(_attribute_values[attribute_id], clamped):
		return true
	_attribute_values[attribute_id] = clamped
	attribute_changed.emit(attribute_id, clamped)
	return true


func _warn_unknown(kind: String, id: StringName) -> void:
	push_warning("%s: unknown %s id '%s'." % [WARNING_PREFIX, kind, id])


func _warn_invalid_value(kind: String, id: StringName) -> void:
	push_warning("%s: NaN rejected for %s '%s'." % [WARNING_PREFIX, kind, id])
