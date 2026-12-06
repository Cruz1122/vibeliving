class_name GameClock
extends Node
## Central game clock (#109): the single source of game time.
##
## A game day is the waking span from WAKE_HOUR to LOCK_HOUR. At LOCK_HOUR the
## clock freezes until `sleep()` starts the next day. The composition root adds
## one instance to the tree; this is not an autoload (ADR-0001). The public
## surface is specified in `docs/contracts/core_clock.md`.

## Emitted once per elapsed game hour, in order, with the wall-clock hour (0-23).
## Waking up emits `day_changed` only, so one emission is always one elapsed hour.
signal hour_changed(hour: int)
## Emitted once per day change, with the number of the day that begins.
signal day_changed(day: int)
## Emitted once when the clock freezes at LOCK_HOUR.
signal day_locked

## Provisional balance values from OQ-33, pending R5 sign-off.
const WAKE_HOUR: int = 8
const LOCK_HOUR: int = 4
const REAL_SECONDS_PER_GAME_HOUR: float = 30.0

const HOURS_PER_DAY: int = 24
const MINUTES_PER_HOUR: int = 60
const WAKING_HOURS: int = (LOCK_HOUR - WAKE_HOUR + HOURS_PER_DAY) % HOURS_PER_DAY
const REAL_SECONDS_PER_DAY: float = WAKING_HOURS * REAL_SECONDS_PER_GAME_HOUR
const FIRST_DAY: int = 1
const WARNING_PREFIX: String = "GameClock"
const SAVE_KEY_DAY: String = "day"
const SAVE_KEY_ELAPSED: String = "elapsed"

## Multiplier applied to real time. Leisure raises it; the lock still holds.
var time_scale: float = 1.0:
	set(value):
		if not is_finite(value) or value < 0.0:
			push_warning("%s: time_scale must be finite and >= 0.0, got %s." % [WARNING_PREFIX, value])
			return
		time_scale = value

var _day: int = FIRST_DAY
## Real seconds at time_scale 1.0 since WAKE_HOUR of the current day. Kept in
## real seconds so steps such as 0.5 s add up exactly in floating point, and the
## lock is this value reaching REAL_SECONDS_PER_DAY rather than a second flag.
var _elapsed: float = 0.0


func _init() -> void:
	# Explicit so an ancestor set to PROCESS_MODE_ALWAYS cannot keep time running
	# while the tree is paused.
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(delta: float) -> void:
	advance(delta)


## Moves the clock by [param real_seconds] of real time scaled by `time_scale`.
## Never passes LOCK_HOUR.
func advance(real_seconds: float) -> void:
	if not is_finite(real_seconds) or real_seconds < 0.0:
		push_warning("%s: advance() needs a finite delta >= 0.0, got %s." % [WARNING_PREFIX, real_seconds])
		return
	if is_locked():
		return

	var day_at_start: int = _day
	var target: float = minf(_elapsed + real_seconds * time_scale, REAL_SECONDS_PER_DAY)
	var last_hour_awake: int = floori(target / REAL_SECONDS_PER_GAME_HOUR)
	for hour_awake: int in range(_hours_awake() + 1, last_hour_awake + 1):
		_elapsed = hour_awake * REAL_SECONDS_PER_GAME_HOUR
		hour_changed.emit(get_hour())
		if _day != day_at_start:
			# A listener slept: the rest of this step belonged to the old day.
			return
		if is_locked():
			day_locked.emit()
			return
	_elapsed = target


## Ends the current day at any hour and wakes at WAKE_HOUR of the next one.
func sleep() -> void:
	begin_day(_day + 1)


## Starts [param day] at WAKE_HOUR and returns whether the clock changed.
## Idempotent: repeating the change to the current or a past day does nothing,
## so a replayed day change never emits `day_changed` twice.
func begin_day(day: int) -> bool:
	if day <= _day:
		return false
	if day > _day + 1:
		push_warning("%s: cannot skip from day %d to day %d." % [WARNING_PREFIX, _day, day])
		return false
	_day = day
	_elapsed = 0.0
	day_changed.emit(_day)
	return true


## State for the save (#111): the day and the exact progress within it. The
## hour, the minute and the 04:00 lock all derive from that progress.
func to_save() -> Dictionary:
	return {SAVE_KEY_DAY: _day, SAVE_KEY_ELAPSED: _elapsed}


## Restores a state that `to_save()` returned and reports whether it was
## applied. A restore is not a day change: it sets the reading and emits no
## signal, so no consumer processes a day or an hour twice. It also accepts an
## earlier day, which `begin_day()` refuses, because the save puts the previous
## reading back when a load is undone.
func from_save(data: Dictionary) -> bool:
	var day: Variant = data.get(SAVE_KEY_DAY)
	var elapsed: Variant = data.get(SAVE_KEY_ELAPSED)
	if typeof(day) != TYPE_INT or day < FIRST_DAY:
		push_warning("%s: from_save() needs an int day >= %d, got %s." % [WARNING_PREFIX, FIRST_DAY, day])
		return false
	if typeof(elapsed) != TYPE_FLOAT or not (elapsed >= 0.0 and elapsed <= REAL_SECONDS_PER_DAY):
		push_warning(
			"%s: from_save() needs a float progress from 0.0 to %s, got %s."
			% [WARNING_PREFIX, REAL_SECONDS_PER_DAY, elapsed]
		)
		return false
	_day = day
	_elapsed = elapsed
	return true


func get_day() -> int:
	return _day


## Wall-clock hour in 0-23. After midnight it wraps, so 04:00 reads 4.
func get_hour() -> int:
	return (WAKE_HOUR + _hours_awake()) % HOURS_PER_DAY


func get_minute() -> int:
	var seconds_into_hour: float = _elapsed - _hours_awake() * REAL_SECONDS_PER_GAME_HOUR
	return floori(seconds_into_hour / REAL_SECONDS_PER_GAME_HOUR * MINUTES_PER_HOUR)


## Continuous wall-clock time as a float hour in [0.0, 24.0): 08:30 reads 8.5.
## Consumers that animate something every frame (the sky, the sun) read this so
## the look moves between hour_changed signals. The integer getters stay the
## reading for the HUD and the contract; this is derived from the same state.
func get_hour_float() -> float:
	return fposmod(WAKE_HOUR + _elapsed / REAL_SECONDS_PER_GAME_HOUR, float(HOURS_PER_DAY))


func is_locked() -> bool:
	return _elapsed >= REAL_SECONDS_PER_DAY


func _hours_awake() -> int:
	return floori(_elapsed / REAL_SECONDS_PER_GAME_HOUR)
