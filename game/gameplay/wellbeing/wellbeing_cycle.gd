class_name WellbeingCycle
extends RefCounted
## Normalizes the GDD's 0–100 values (OQ-26, OQ-32) for VitalsState.
##
## Save (#207): no section. This class holds no authoritative state. The four
## bars and their capacities live in [VitalsState], the registered save
## provider, and every method here writes through it. `_scrolltok_seconds` only
## accumulates the pulses of a feed that is active right now; closing the feed
## resets it and a load never resumes a feed, so saving it would invent state.

const SCROLLTOK_RAMP_SECONDS := 75.0
const SCROLLTOK_MAX_TIME_SCALE := 2.5

var _vitals: VitalsState
var _scrolltok_seconds := 0.0


func _init(vitals: VitalsState) -> void:
	_vitals = vitals


func begin_new_game() -> void:
	_vitals.set_bar_value(&"dopamine", 0.50)
	_vitals.set_bar_value(&"stress", 0.20)


func awake_hour(working: bool, late_project: bool, at_leisure: bool) -> void:
	_shift(&"dopamine", -0.05 if working else -0.03)
	_shift(&"sleep", 0.04)
	_shift(&"rumination", 0.09 if working else 0.03)
	if late_project:
		_shift(&"stress", 0.03)
	if at_leisure:
		_shift(&"stress", -0.04)


func sleep_until(hour: int, minute: int, wake_hour: int) -> void:
	var hours_slept := fposmod(wake_hour - hour - minute / 60.0, 24.0)
	if is_zero_approx(hours_slept):
		hours_slept = 24.0
	_shift(&"sleep", -hours_slept * 0.10)
	_shift(&"stress", -0.30)


func scrolltok_tick(delta: float, dopamine_factor: float = 1.0) -> float:
	var previous_pulses := floori(_scrolltok_seconds / 30.0)
	_scrolltok_seconds += delta
	var pulses := floori(_scrolltok_seconds / 30.0) - previous_pulses
	if pulses > 0:
		_shift(&"dopamine", pulses * 0.15 * dopamine_factor)
	return lerpf(1.0, SCROLLTOK_MAX_TIME_SCALE, smoothstep(0.0, SCROLLTOK_RAMP_SECONDS, _scrolltok_seconds))


func stop_scrolltok() -> void:
	_scrolltok_seconds = 0.0


func _shift(id: StringName, amount: float) -> void:
	var next := clampf(_vitals.get_bar_value(id) + amount, 0.0, _vitals.get_bar_capacity(id))
	_vitals.set_bar_value(id, next)
