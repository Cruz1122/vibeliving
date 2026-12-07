class_name LeisureState
extends RefCounted
## ScrollTok and WasteStation sessions for one worker (#160, TIM-008, WEL-017).
##
## A session raises the injected [GameClock] `time_scale`, pays dopamine every
## 30 real seconds and stops at 04:00. It never calls `advance()` and never
## touches the clock internals: the clock keeps emitting every hour, so contract
## deadlines still fire at their scheduled hour instead of being skipped.
##
## The real-time accumulator is driven by `tick(delta)`. The composition layer
## calls it from its process loop (or a test calls it with explicit seconds), so
## nothing here depends on `OS.sleep` or a running SceneTree.
##
## Save (#207): no section. The day change that triggers the autosave stops any
## session and resets the resistance counters first, so both are empty at every
## save. The phone level is not owned here: composition sets it from the phone
## in the inventory.

## Emitted when a session starts with a valid source.
signal session_started(source: StringName)
## Emitted when a session stops, whether the caller stopped it or the clock locked.
signal session_stopped(source: StringName)
## Emitted when the multiplier applied to the clock changes.
signal time_scale_changed(time_scale: float)

const SOURCE_SCROLLTOK: StringName = &"scrolltok"
const SOURCE_WASTESTATION: StringName = &"wastestation"

## ScrollTok ramps smoothly from x1 to x2.5 over 75 real seconds (OQ-32).
const SCROLLTOK_BASE_SCALE: float = 1.0
const SCROLLTOK_RAMP_SECONDS: float = 75.0
const SCROLLTOK_MAX_SCALE: float = 2.5
## WasteStation runs at a fixed x4 (OQ-32).
const WASTESTATION_SCALE: float = 4.0

## Both sources pay one dopamine pulse every 30 real seconds (OQ-29, OQ-32).
const PULSE_SECONDS: float = 30.0
const SCROLLTOK_DOPAMINE_PULSE: float = 0.15
const WASTESTATION_DOPAMINE_PULSE: float = 0.20
const DOPAMINE_BAR_ID: StringName = &"dopamine"
const NORMAL_TIME_SCALE: float = 1.0

## Approved phone tiers from `game/content/balance/leisure/phones/` (OQ-31).
const PHONE_TIERS: Array[PhoneTierData] = [
	preload("res://game/content/balance/leisure/phones/phone_level_1.tres"),
	preload("res://game/content/balance/leisure/phones/phone_level_2.tres"),
	preload("res://game/content/balance/leisure/phones/phone_level_3.tres"),
]
const DEFAULT_PHONE_LEVEL: int = 1

const WARNING_PREFIX: String = "LeisureState"

var _clock: GameClock
var _vitals: VitalsState
var _resistance: DopamineResistance = DopamineResistance.new()
var _active: bool = false
var _source: StringName = &""
var _elapsed_seconds: float = 0.0
var _time_scale: float = NORMAL_TIME_SCALE
var _phone_level: int = DEFAULT_PHONE_LEVEL
var _phone_factor: float = 1.0
var _dopamine_awarded: float = 0.0


## [param clock] is the session clock and [param vitals] the destination of the
## dopamine pulses. [param phone_level] selects the approved ScrollTok factor.
func _init(clock: GameClock, vitals: VitalsState, phone_level: int = DEFAULT_PHONE_LEVEL) -> void:
	_clock = clock
	_vitals = vitals
	set_phone_level(phone_level)
	_clock.day_locked.connect(_on_day_locked)
	_clock.day_changed.connect(_on_day_changed)


## Starts a ScrollTok or WasteStation session. Returns false for an unknown
## source, an already active session or a clock that is already locked at 04:00.
func start(source: StringName) -> bool:
	if _active:
		push_warning("%s: a leisure session is already active." % WARNING_PREFIX)
		return false
	if source != SOURCE_SCROLLTOK and source != SOURCE_WASTESTATION:
		push_warning("%s: unknown leisure source '%s'." % [WARNING_PREFIX, source])
		return false
	if _clock.is_locked():
		push_warning("%s: the clock is locked at 04:00." % WARNING_PREFIX)
		return false
	_active = true
	_source = source
	_elapsed_seconds = 0.0
	_dopamine_awarded = 0.0
	_set_time_scale(_initial_scale())
	session_started.emit(source)
	return true


## Stops the active session and restores the normal clock scale. Returns false
## when there was no session.
func stop() -> bool:
	if not _active:
		return false
	var stopped_source: StringName = _source
	_active = false
	_source = &""
	_elapsed_seconds = 0.0
	_dopamine_awarded = 0.0
	_set_time_scale(NORMAL_TIME_SCALE)
	session_stopped.emit(stopped_source)
	return true


## Advances the session by [param real_seconds]. Updates the clock multiplier
## and pays every 30-second dopamine pulse crossed by the step.
func tick(real_seconds: float) -> void:
	if not _active:
		return
	if not is_finite(real_seconds) or real_seconds < 0.0:
		push_warning(
			"%s: real seconds must be finite and >= 0.0, got %s."
			% [WARNING_PREFIX, real_seconds]
		)
		return
	if _clock.is_locked():
		stop()
		return

	var previous_seconds: float = _elapsed_seconds
	_elapsed_seconds += real_seconds
	_set_time_scale(_scale_for_elapsed(_elapsed_seconds))
	_award_pulses(previous_seconds, _elapsed_seconds)


func is_active() -> bool:
	return _active


func get_source() -> StringName:
	return _source


func get_elapsed_seconds() -> float:
	return _elapsed_seconds


## Multiplier this session applies to the clock (1.0 when inactive).
func get_time_scale() -> float:
	return _time_scale


## Dopamine requested through the pulses of the current session.
func get_dopamine_awarded() -> float:
	return _dopamine_awarded


## Selects the phone tier that multiplies ScrollTok dopamine. Returns false and
## keeps the previous tier for an unknown level.
func set_phone_level(level: int) -> bool:
	for tier: PhoneTierData in PHONE_TIERS:
		if tier.level == level:
			_phone_level = level
			_phone_factor = tier.dopamine_factor
			return true
	push_warning("%s: unknown phone level %d." % [WARNING_PREFIX, level])
	return false


func get_phone_level() -> int:
	return _phone_level


func get_phone_factor() -> float:
	return _phone_factor


func _initial_scale() -> float:
	if _source == SOURCE_SCROLLTOK:
		return SCROLLTOK_BASE_SCALE
	if _source == SOURCE_WASTESTATION:
		return WASTESTATION_SCALE
	return NORMAL_TIME_SCALE


func _scale_for_elapsed(elapsed_seconds: float) -> float:
	if _source == SOURCE_SCROLLTOK:
		return lerpf(
			SCROLLTOK_BASE_SCALE,
			SCROLLTOK_MAX_SCALE,
			smoothstep(0.0, SCROLLTOK_RAMP_SECONDS, elapsed_seconds)
		)
	if _source == SOURCE_WASTESTATION:
		return WASTESTATION_SCALE
	return NORMAL_TIME_SCALE


func _base_dopamine() -> float:
	if _source == SOURCE_SCROLLTOK:
		return SCROLLTOK_DOPAMINE_PULSE * _phone_factor
	if _source == SOURCE_WASTESTATION:
		return WASTESTATION_DOPAMINE_PULSE
	return 0.0


func _award_pulses(previous_seconds: float, current_seconds: float) -> void:
	var previous_pulses: int = floori(previous_seconds / PULSE_SECONDS)
	var current_pulses: int = floori(current_seconds / PULSE_SECONDS)
	for _pulse: int in range(current_pulses - previous_pulses):
		var base_gain: float = _base_dopamine()
		if base_gain <= 0.0:
			continue
		var gain: float = _resistance.apply(_source, base_gain)
		var capacity: float = _vitals.get_bar_capacity(DOPAMINE_BAR_ID)
		var next: float = clampf(
			_vitals.get_bar_value(DOPAMINE_BAR_ID) + gain,
			0.0,
			capacity
		)
		_vitals.set_bar_value(DOPAMINE_BAR_ID, next)
		_dopamine_awarded += gain


func _set_time_scale(value: float) -> void:
	if is_equal_approx(_time_scale, value) and is_equal_approx(_clock.time_scale, value):
		return
	_time_scale = value
	_clock.time_scale = value
	time_scale_changed.emit(value)


func _on_day_locked() -> void:
	if _active:
		stop()


## Sleeping resets the OQ-29 counters and ends any session that was still open.
func _on_day_changed(_day: int) -> void:
	_resistance.reset()
	if _active:
		stop()
