class_name WellbeingCycle
extends RefCounted
## Well-being rules for one worker (#122, OQ-26, WEL-002 to WEL-011).
##
## Applies the hourly rates on the normalized `VitalsState` bars, runs the
## elucubración (rumination) cycle and derives the fictional psychosis state.
## This class never ends the game: a bar at its worst only changes performance.
## What the state does to vibecoding and El Aserrador lives in StateModifiers;
## [method get_state_modifiers] evaluates it for the current bars.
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
## The buff, the vaper resistance and the once-per-wake-cycle shower flag are
## empty at every save: `sleep_until()` clears all three before the day change
## that triggers the autosave.


## Emitted when rumination fills and the elucubración buff starts.
signal buff_activated
## Emitted when the real-time buff timer reaches zero.
signal buff_ended
## Emitted after a vaper use with the dopamine gained before clamping.
signal vaper_used(level: int, gain: float)
## Emitted when sleep and stress both reach the psychosis threshold. It fires
## from inside VitalsState.value_changed, so a listener must defer bar changes.
signal psychosis_started
## Emitted when sleep or stress falls back below the psychosis threshold.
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

## Psychosis needs both bars at or above 90 (19_state_modifiers.md, OQ-28).
const PSYCHOSIS_SLEEP_THRESHOLD: float = 0.90
const PSYCHOSIS_STRESS_THRESHOLD: float = 0.90

## The buff lasts 30 real seconds (OQ-26, WEL-009). Its effects live in
## StateModifiers.
const BUFF_DURATION_SECONDS: float = 30.0
const BUFF_EXPIRY_EPSILON: float = 0.0001

const WARNING_PREFIX: String = "WellbeingCycle"

const SCROLLTOK_RAMP_SECONDS := 75.0
const SCROLLTOK_MAX_TIME_SCALE := 2.5
const SCROLLTOK_IMMERSED_TIME_SCALE := 5.0

var _vitals: VitalsState
var _resistance: DopamineResistance = DopamineResistance.new()
var _scrolltok_seconds: float = 0.0
var _buff_active: bool = false
## True once a shower started the buff since the last sleep (A28-022). Cleared
## by sleep and a new game, so it is always false at a save.
var _shower_buff_used: bool = false
var _buff_remaining_seconds: float = 0.0
var _psychosis_active: bool = false


func _init(vitals: VitalsState) -> void:
	_vitals = vitals
	# Every writer of sleep or stress (hours, misses, notifications, the 04:00
	# lock) goes through VitalsState, so psychosis follows them all from here.
	_vitals.value_changed.connect(_on_vitals_value_changed)


## Restores the provisional starting bars of a new game and clears the cycle.
func begin_new_game() -> void:
	_vitals.set_bar_value(BAR_DOPAMINE, START_DOPAMINE)
	_vitals.set_bar_value(BAR_SLEEP, START_SLEEP)
	_vitals.set_bar_value(BAR_STRESS, START_STRESS)
	_vitals.set_bar_value(BAR_RUMINATION, START_RUMINATION)
	_buff_active = false
	_buff_remaining_seconds = 0.0
	_shower_buff_used = false
	_scrolltok_seconds = 0.0
	_resistance.reset()
	refresh_psychosis()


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
	_resistance.reset()
	_shower_buff_used = false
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


## Effects of the current bars, buff and psychosis on vibecoding and El
## Aserrador. A fresh snapshot on every call.
func get_state_modifiers() -> StateModifiers:
	var bars: Dictionary = {}
	for id: StringName in VitalsState.BAR_IDS:
		bars[id] = _vitals.get_bar_value(id)
	return StateModifiers.evaluate(bars, _buff_active, is_psychotic())


## Uses one vaper tier and returns the dopamine gain before clamping. The
## tier's stress delta applies in full on every use (19_state_modifiers.md);
## only the dopamine shares the OQ-29 resistance, which sleeping resets.
func use_vaper(level: int) -> float:
	var tier: VaperTierData = _vaper_tier(level)
	if tier == null or tier.dopamine_delta <= 0.0:
		return 0.0
	var gain: float = _resistance.apply(VAPER_SOURCE, tier.dopamine_delta / VAPER_SCALE)
	_shift(BAR_DOPAMINE, gain)
	_shift(BAR_STRESS, tier.stress_delta / VAPER_SCALE)
	vaper_used.emit(level, gain)
	return gain


## Forces the elucubración buff once per wake cycle (WEL-011) and lowers stress
## by 5 points (19_state_modifiers.md). A shower after the buff was already used
## since the last sleep, or while it is active, changes nothing: not stress,
## rumination, nor the buff's remaining time or multipliers.
func shower() -> bool:
	# Kept local so the shared constant block stays untouched; provisional balance.
	const SHOWER_STRESS_DELTA: float = -0.05
	if _buff_active or _shower_buff_used:
		return false
	_shower_buff_used = true
	_shift(BAR_STRESS, SHOWER_STRESS_DELTA)
	_vitals.set_bar_value(BAR_RUMINATION, _vitals.get_bar_capacity(BAR_RUMINATION))
	_start_buff()
	return true


## Consecutive uses recorded for a dopamine source since the last sleep.
func get_consecutive_uses(source: StringName) -> int:
	return _resistance.get_consecutive_uses(source)


## True while sleep and stress are both at or above the fictional psychosis
## threshold. Reads the bars live, so it is right even after a load.
func is_psychotic() -> bool:
	return StateModifiers.reaches(_vitals.get_bar_value(BAR_SLEEP), PSYCHOSIS_SLEEP_THRESHOLD) \
		and StateModifiers.reaches(_vitals.get_bar_value(BAR_STRESS), PSYCHOSIS_STRESS_THRESHOLD)


## Emits the psychosis edge signals when [method is_psychotic] changed since the
## last check. Bar changes call it on their own; a load, which emits no
## value_changed, can call it to catch up.
func refresh_psychosis() -> void:
	var active: bool = is_psychotic()
	if active == _psychosis_active:
		return
	_psychosis_active = active
	if active:
		psychosis_started.emit()
	else:
		psychosis_ended.emit()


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


func _vaper_tier(level: int) -> VaperTierData:
	for tier: VaperTierData in VAPER_TIERS:
		if tier.level == level:
			return tier
	push_warning("%s: unknown vaper level %d." % [WARNING_PREFIX, level])
	return null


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


## The buff is the full rumination bar: the bar stays full while it lasts and
## empties when it ends (19_state_modifiers.md section 2).
func _start_buff() -> void:
	if _buff_active:
		return
	_buff_active = true
	_buff_remaining_seconds = BUFF_DURATION_SECONDS
	buff_activated.emit()


func _clear_buff() -> void:
	_end_buff()


## Ends the buff and leaves rumination empty, so the next activation always
## needs a fresh fill from 0 instead of reusing a bar that filled meanwhile.
func _end_buff(empty_bar: bool = true) -> void:
	if not _buff_active:
		return
	_buff_active = false
	_buff_remaining_seconds = 0.0
	if empty_bar:
		_vitals.set_bar_value(BAR_RUMINATION, 0.0)
	buff_ended.emit()


func _on_vitals_value_changed(
	category: StringName,
	id: StringName,
	_new_value: float,
	_affected_bar_id: StringName,
	_affected_bar_value: float,
	_affected_bar_capacity: float
) -> void:
	if category != VitalsState.CATEGORY_BAR:
		return
	if id == BAR_SLEEP or id == BAR_STRESS:
		refresh_psychosis()
	elif id == BAR_RUMINATION:
		# Full bar <=> buff, whoever writes it (hours, shower, debug console). It
		# fires inside value_changed, so _end_buff's own write re-enters harmlessly.
		var full: bool = is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), _vitals.get_bar_capacity(BAR_RUMINATION))
		if full and not _buff_active:
			_start_buff()
		elif not full and _buff_active:
			_end_buff(false)  # someone lowered the bar: keep their value
