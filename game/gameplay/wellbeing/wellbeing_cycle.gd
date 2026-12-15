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
## The rates are the provisional values that R5 signed in OQ-26. They live in a
## [WellbeingRatesData] resource (ECO-018) that the composition layer injects;
## without one the schema defaults, which equal the shipped values, apply.
##
## Save (#207): no section. This class holds no authoritative state. The four
## bars and their capacities live in VitalsState, the registered save
## provider, and every method here writes through it. The ScrollTok session curve
## and its dopamine pulses live in LeisureState (BUG-D8), not here.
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

## Rates are authored on the GDD 0-100 scale; the bars are normalized.
const RATE_SCALE: float = 100.0
const BUFF_EXPIRY_EPSILON: float = 0.0001

const WARNING_PREFIX: String = "WellbeingCycle"

var _vitals: VitalsState
var _rates: WellbeingRatesData
var _resistance: DopamineResistance = DopamineResistance.new()
var _buff_active: bool = false
## True once a shower started the buff since the last sleep (A28-022). Cleared
## by sleep and a new game, so it is always false at a save.
var _shower_buff_used: bool = false
var _buff_remaining_seconds: float = 0.0
var _psychosis_active: bool = false


## [param rates] is optional: without it the schema defaults apply.
func _init(vitals: VitalsState, rates: WellbeingRatesData = null) -> void:
	_vitals = vitals
	_rates = rates if rates != null else WellbeingRatesData.new()
	# Every writer of sleep or stress (hours, misses, notifications, the 04:00
	# lock) goes through VitalsState, so psychosis follows them all from here.
	_vitals.value_changed.connect(_on_vitals_value_changed)


## Restores the provisional starting bars of a new game and clears the cycle.
func begin_new_game() -> void:
	_vitals.set_bar_value(BAR_DOPAMINE, _rate(_rates.start_dopamine))
	_vitals.set_bar_value(BAR_SLEEP, _rate(_rates.start_sleep))
	_vitals.set_bar_value(BAR_STRESS, _rate(_rates.start_stress))
	_vitals.set_bar_value(BAR_RUMINATION, _rate(_rates.start_rumination))
	_buff_active = false
	_buff_remaining_seconds = 0.0
	_shower_buff_used = false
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
	_shift(BAR_DOPAMINE, _rate(_rates.dopamine_working_hour if working else _rates.dopamine_awake_hour))
	_shift(BAR_SLEEP, _rate(_rates.sleep_awake_hour))
	var rumination_rate: float = _rate(_rates.rumination_awake_hour)
	if vibecoding:
		rumination_rate += _rate(_rates.rumination_vibecoding_hour)
	_shift_rumination(rumination_rate)
	if late_project:
		_shift(BAR_STRESS, _rate(_rates.stress_late_project_hour))
	if at_leisure:
		_shift(BAR_STRESS, _rate(_rates.stress_leisure_hour))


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
	_shift(BAR_SLEEP, hours_slept * _rate(_rates.sleep_hour_loss))
	_shift(BAR_STRESS, _rate(_rates.stress_sleep_drop))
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


## Real seconds one buff lasts, from the injected rates.
func get_buff_duration_seconds() -> float:
	return _rates.buff_duration_seconds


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


## Bars that carry a negative modifier right now, keyed by bar id (see
## [method StateModifiers.debuffed_bars]). The HUD marks them as debuffed.
func get_debuffed_bars() -> Dictionary:
	var bars: Dictionary = {}
	for id: StringName in VitalsState.BAR_IDS:
		bars[id] = _vitals.get_bar_value(id)
	return StateModifiers.debuffed_bars(bars, _buff_active, is_psychotic())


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
	if _buff_active or _shower_buff_used:
		return false
	_shower_buff_used = true
	_shift(BAR_STRESS, _rate(_rates.shower_stress_delta))
	_vitals.set_bar_value(BAR_RUMINATION, _vitals.get_bar_capacity(BAR_RUMINATION))
	_start_buff()
	return true


## Consecutive uses recorded for a dopamine source since the last sleep.
func get_consecutive_uses(source: StringName) -> int:
	return _resistance.get_consecutive_uses(source)


## True while sleep and stress are both at or above the fictional psychosis
## threshold. Reads the bars live, so it is right even after a load.
func is_psychotic() -> bool:
	return StateModifiers.reaches(_vitals.get_bar_value(BAR_SLEEP), _rate(_rates.psychosis_sleep_threshold)) \
		and StateModifiers.reaches(_vitals.get_bar_value(BAR_STRESS), _rate(_rates.psychosis_stress_threshold))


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


## Converts a rate authored on the GDD 0-100 scale to the normalized bar scale.
func _rate(points: float) -> float:
	return points / RATE_SCALE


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
	_buff_remaining_seconds = _rates.buff_duration_seconds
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
