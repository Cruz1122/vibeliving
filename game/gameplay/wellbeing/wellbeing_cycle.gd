class_name WellbeingCycle
extends RefCounted
## Well-being rules for one worker (#122, OQ-26, WEL-002 to WEL-011).
##
## Applies the hourly rates on the normalized `VitalsState` bars, runs the
## elucubración (rumination) cycle and derives the fictional psychosis state.
## This class never ends the game: a bar at its worst only changes performance.
##
## The rates are the provisional values that R5 signed in OQ-26 and are kept
## here as named constants so the composition layer can replace them with
## approved data without touching the bars.
##
## Save (#207): no section. This class holds no authoritative state. The four
## bars and their capacities live in VitalsState, the registered save
## provider, and every method here writes through it. `_scrolltok_seconds` only
## accumulates the pulses of a feed that is active right now; closing the feed
## resets it and a load never resumes a feed, so saving it would invent state.
## The buff and the vaper resistance are empty at every save: `sleep_until()`
## clears both before the day change that triggers the autosave.


## Emitted when rumination fills and the elucubración buff starts.
signal buff_activated
## Emitted when the real-time buff timer reaches zero.
signal buff_ended
## Emitted when sleep reaches the psychosis threshold.
signal psychosis_started
## Emitted when sleep falls back below the psychosis threshold.
signal psychosis_ended

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_SLEEP: StringName = &"sleep"
const BAR_STRESS: StringName = &"stress"
const BAR_RUMINATION: StringName = &"rumination"

## Vaper tiers approved in `game/content/balance/leisure/vapers/` (OQ-31).
const VAPER_TIERS: Array[VaperTierData] = [
	preload("res://game/content/balance/leisure/vapers/vaper_level_1.tres"),
	preload("res://game/content/balance/leisure/vapers/vaper_level_2.tres"),
	preload("res://game/content/balance/leisure/vapers/vaper_level_3.tres"),
]
const VAPER_SOURCE: StringName = &"vaper"
const VAPER_SCALE: float = 100.0

## New-game values in the GDD 0-100 scale, normalized for VitalsState.
const START_DOPAMINE: float = 0.50
const START_SLEEP: float = 0.0
const START_STRESS: float = 0.20
const START_RUMINATION: float = 0.0

## Hourly rates from OQ-26, normalized from the 0-100 scale.
const DOPAMINE_AWAKE_HOUR: float = -0.03
const DOPAMINE_WORKING_HOUR: float = -0.05
const SLEEP_AWAKE_HOUR: float = 0.04
const RUMINATION_AWAKE_HOUR: float = 0.03
const RUMINATION_VIBECODING_HOUR: float = 0.06
const SLEEP_HOUR_LOSS: float = -0.10
const STRESS_SLEEP_DROP: float = -0.30
const STRESS_LATE_PROJECT_HOUR: float = 0.03
const STRESS_LEISURE_HOUR: float = -0.04

const PSYCHOSIS_SLEEP_THRESHOLD: float = 0.90

## The buff lasts 30 real seconds and multiplies work per hit by 1.5 and the
## zone by 1.25 (OQ-26, WEL-009). El Aserrador phrases that start during the
## buff get 2 extra seconds (card #159).
const BUFF_DURATION_SECONDS: float = 30.0
const BUFF_WORK_MULTIPLIER: float = 1.5
const BUFF_ZONE_MULTIPLIER: float = 1.25
const BUFF_PHRASE_TIME_BONUS_SECONDS: float = 2.0
const BUFF_EXPIRY_EPSILON: float = 0.0001

const WARNING_PREFIX: String = "WellbeingCycle"

const SCROLLTOK_RAMP_SECONDS := 75.0
const SCROLLTOK_MAX_TIME_SCALE := 2.5
const SCROLLTOK_IMMERSED_TIME_SCALE := 5.0

var _vitals: VitalsState
var _resistance: DopamineResistance = DopamineResistance.new()
var _scrolltok_seconds: float = 0.0
var _buff_active: bool = false
var _buff_remaining_seconds: float = 0.0
var _psychosis_active: bool = false


func _init(vitals: VitalsState) -> void:
	_vitals = vitals


## Restores the provisional starting bars of a new game and clears the cycle.
func begin_new_game() -> void:
	_vitals.set_bar_value(BAR_DOPAMINE, START_DOPAMINE)
	_vitals.set_bar_value(BAR_SLEEP, START_SLEEP)
	_vitals.set_bar_value(BAR_STRESS, START_STRESS)
	_vitals.set_bar_value(BAR_RUMINATION, START_RUMINATION)
	_buff_active = false
	_buff_remaining_seconds = 0.0
	_psychosis_active = false
	_scrolltok_seconds = 0.0
	_resistance.reset()


## Applies one elapsed awake hour (OQ-26).
##
## [param working] selects the working dopamine drain, [param vibecoding] adds
## the extra rumination of an active vibecoding session, and the optional flags
## carry the late-project stress and the leisure relief.
func advance_hour(
	working: bool,
	vibecoding: bool,
	late_project: bool = false,
	at_leisure: bool = false
) -> void:
	_shift(BAR_DOPAMINE, DOPAMINE_WORKING_HOUR if working else DOPAMINE_AWAKE_HOUR)
	_shift(BAR_SLEEP, SLEEP_AWAKE_HOUR)
	_update_psychosis()
	var rumination_rate: float = RUMINATION_AWAKE_HOUR
	if vibecoding:
		rumination_rate += RUMINATION_VIBECODING_HOUR
	_shift_rumination(rumination_rate)
	if late_project:
		_shift(BAR_STRESS, STRESS_LATE_PROJECT_HOUR)
	if at_leisure:
		_shift(BAR_STRESS, STRESS_LEISURE_HOUR)


## Compatibility wrapper for the current SessionFlow. Its first argument is
## `VibecodingSession.is_active()`, so a working hour is also a vibecoding hour
## and both the working drain and the extra rumination apply.
func awake_hour(working: bool, late_project: bool, at_leisure: bool) -> void:
	advance_hour(working, working, late_project, at_leisure)


## Applies a full sleep from [param hour]:[param minute] to [param wake_hour].
## Sleep lowers tiredness 10 points per hour and stress 30 points.
func sleep_until(hour: int, minute: int, wake_hour: int) -> void:
	var hours_slept := fposmod(wake_hour - hour - minute / 60.0, 24.0)
	if is_zero_approx(hours_slept):
		hours_slept = 24.0
	_shift(BAR_SLEEP, hours_slept * SLEEP_HOUR_LOSS)
	_shift(BAR_STRESS, STRESS_SLEEP_DROP)
	_update_psychosis()
	_resistance.reset()
	_clear_buff()


## Advances the real-time buff timer. The caller drives this from its own
## process loop, so tests can simulate 30 seconds without waiting.
func advance_real_time(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0:
		push_warning(
			"%s: real-time delta must be finite and >= 0.0, got %s."
			% [WARNING_PREFIX, delta]
		)
		return
	if not _buff_active:
		return
	_buff_remaining_seconds -= delta
	if _buff_remaining_seconds <= BUFF_EXPIRY_EPSILON:
		_end_buff()


## True while the elucubración buff multiplies work and widens the zone.
func is_buff_active() -> bool:
	return _buff_active


## Seconds left in the real-time buff, or 0.0 when it is inactive.
func get_buff_remaining_seconds() -> float:
	return _buff_remaining_seconds


## Work-per-hit multiplier exposed to VibecodingSession (1.5 while buffed).
func get_work_multiplier() -> float:
	return BUFF_WORK_MULTIPLIER if _buff_active else 1.0


## Timing-zone multiplier exposed to vibecoding presentation (1.25 while buffed).
func get_zone_multiplier() -> float:
	return BUFF_ZONE_MULTIPLIER if _buff_active else 1.0


## Extra seconds for a phrase of El Aserrador that starts during the buff.
func get_phrase_time_bonus_seconds() -> float:
	return BUFF_PHRASE_TIME_BONUS_SECONDS if _buff_active else 0.0


## Uses one vaper tier and returns the dopamine gain before clamping.
## Consecutive uses share the OQ-29 resistance; sleeping resets it.
func use_vaper(level: int) -> float:
	var base: float = _vaper_dopamine(level)
	if base <= 0.0:
		return 0.0
	var gain: float = _resistance.apply(VAPER_SOURCE, base)
	_shift(BAR_DOPAMINE, gain)
	return gain


## Forces the elucubración buff once per cycle (WEL-011). A shower while the
## buff is active changes neither its remaining time nor its multipliers.
func shower() -> bool:
	if _buff_active:
		return false
	_vitals.set_bar_value(BAR_RUMINATION, _vitals.get_bar_capacity(BAR_RUMINATION))
	_start_buff()
	return true


## Consecutive uses recorded for a dopamine source since the last sleep.
func get_consecutive_uses(source: StringName) -> int:
	return _resistance.get_consecutive_uses(source)


## True while tiredness is at or above the fictional psychosis threshold (OQ-28).
func is_psychotic() -> bool:
	return _vitals.get_bar_value(BAR_SLEEP) >= PSYCHOSIS_SLEEP_THRESHOLD


## Legacy ScrollTok tick kept for the current SessionFlow. LeisureState owns
## the #160 session curve. This entry point keeps the composition curve, 1x to
## 2.5x over 75 s, and applies the phone dopamine factor.
func scrolltok_tick(delta: float, dopamine_factor: float = 1.0, immersion: float = 0.0) -> float:
	var previous_pulses := floori(_scrolltok_seconds / 30.0)
	_scrolltok_seconds += delta
	var pulses := floori(_scrolltok_seconds / 30.0) - previous_pulses
	if pulses > 0:
		_shift(BAR_DOPAMINE, pulses * 0.15 * dopamine_factor)
	var normal_scroll := lerpf(1.0, SCROLLTOK_MAX_TIME_SCALE, smoothstep(0.0, SCROLLTOK_RAMP_SECONDS, _scrolltok_seconds))
	return lerpf(normal_scroll, SCROLLTOK_IMMERSED_TIME_SCALE, smoothstep(0.78, 1.0, immersion))


func stop_scrolltok() -> void:
	_scrolltok_seconds = 0.0


func _vaper_dopamine(level: int) -> float:
	for tier: VaperTierData in VAPER_TIERS:
		if tier.level == level:
			return tier.dopamine_delta / VAPER_SCALE
	push_warning("%s: unknown vaper level %d." % [WARNING_PREFIX, level])
	return 0.0


func _shift(id: StringName, amount: float) -> void:
	var capacity: float = _vitals.get_bar_capacity(id)
	var next: float = clampf(_vitals.get_bar_value(id) + amount, 0.0, capacity)
	_vitals.set_bar_value(id, next)


## Rumination fills trigger the buff once. The bar pauses while the buff is
## active, so the next buff always needs a fresh fill from 0 (WEL-011).
func _shift_rumination(amount: float) -> void:
	if _buff_active:
		return
	var capacity: float = _vitals.get_bar_capacity(BAR_RUMINATION)
	var next: float = clampf(_vitals.get_bar_value(BAR_RUMINATION) + amount, 0.0, capacity)
	_vitals.set_bar_value(BAR_RUMINATION, next)
	if not is_equal_approx(next, capacity):
		return
	_start_buff()


func _start_buff() -> void:
	if _buff_active:
		return
	_vitals.set_bar_value(BAR_RUMINATION, 0.0)
	_buff_active = true
	_buff_remaining_seconds = BUFF_DURATION_SECONDS
	buff_activated.emit()


func _clear_buff() -> void:
	_end_buff()


## Ends the buff and leaves rumination empty, so the next activation always
## needs a fresh fill from 0 instead of reusing a bar that filled meanwhile.
func _end_buff() -> void:
	if not _buff_active:
		return
	_buff_active = false
	_buff_remaining_seconds = 0.0
	_vitals.set_bar_value(BAR_RUMINATION, 0.0)
	buff_ended.emit()


func _update_psychosis() -> void:
	var active: bool = is_psychotic()
	if active == _psychosis_active:
		return
	_psychosis_active = active
	if active:
		psychosis_started.emit()
	else:
		psychosis_ended.emit()
