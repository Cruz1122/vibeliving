extends SceneTree
## Headless unit test for the central game clock (#109).
##
## Run with:
##   godot --headless --path . -s res://game/core/clock/tests/test_game_clock.gd
##
## Expected values come from the card and OQ-33, never from the constants of the
## script under test: 10 real minutes cover 08:00 to 04:00, and one game hour
## lasts 30 real seconds.

const GameClockScript: GDScript = preload("res://game/core/clock/game_clock.gd")

const CONTRACT_PATH: String = "res://docs/contracts/core_clock.md"
const CONTRACT_SIGNALS: Dictionary[String, String] = {
	"hour_changed": "signal hour_changed(hour: int)",
	"day_changed": "signal day_changed(day: int)",
	"day_locked": "signal day_locked",
}

const REAL_SECONDS_PER_DAY: float = 600.0
const REAL_SECONDS_PER_GAME_HOUR: float = 30.0
const HOURS_OF_A_FULL_DAY: Array[int] = [
	9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 0, 1, 2, 3, 4,
]

const EVENT_HOUR: StringName = &"hour"
const EVENT_DAY: StringName = &"day"
const EVENT_LOCKED: StringName = &"locked"

## At x8 a running clock gains about 8 game minutes in this window, so a frozen
## reading cannot be explained by the one-minute resolution of the reading.
const PAUSE_WINDOW_MSEC: int = 500
const PROGRESS_TIMEOUT_MSEC: int = 5000

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _events: Array = []
var _clocks: Array[GameClock] = []
var _sleep_at_hour: int = -1


func _initialize() -> void:
	_test_starts_on_day_one_at_wake_hour()
	_test_one_game_hour_lasts_30_real_seconds()
	_test_600_seconds_run_from_0800_to_0400()
	_test_frame_sized_steps_reach_the_lock()
	_test_lock_stops_the_clock()
	_test_time_scale_accelerates_without_passing_the_lock()
	_test_invalid_inputs_are_rejected()
	_test_sleep_starts_the_next_day()
	_test_each_hour_changed_is_one_elapsed_hour()
	_test_day_change_is_idempotent()
	_test_sleeping_from_a_listener_drops_the_old_day()
	_test_saved_state_restores_the_reading_without_signals()
	_test_restore_is_not_a_day_change()
	_test_invalid_saved_state_is_rejected()
	_test_continuous_hour_is_exact()
	_test_contract_documents_every_signal()
	await _test_tree_pause_stops_the_clock()

	for clock: GameClock in _clocks:
		clock.free()
	if _failures == 0:
		print("PASS test_game_clock")
	else:
		printerr("FAIL test_game_clock: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_clock() -> GameClock:
	_events.clear()
	var clock: GameClock = GameClockScript.new()
	clock.hour_changed.connect(func(hour: int) -> void: _events.append([EVENT_HOUR, hour]))
	clock.day_changed.connect(func(day: int) -> void: _events.append([EVENT_DAY, day]))
	clock.day_locked.connect(func() -> void: _events.append([EVENT_LOCKED]))
	_clocks.append(clock)
	return clock


func _reading(clock: GameClock) -> Array[int]:
	return [clock.get_day(), clock.get_hour(), clock.get_minute()]


func _emitted_hours() -> Array[int]:
	var hours: Array[int] = []
	for event: Array in _events:
		if event[0] == EVENT_HOUR:
			hours.append(event[1])
	return hours


func _test_starts_on_day_one_at_wake_hour() -> void:
	var clock: GameClock = _new_clock()
	_check(_reading(clock) == [1, 8, 0], "a new clock reads day 1 at 08:00")
	_check(not clock.is_locked(), "a new clock is not locked")
	_check(is_equal_approx(clock.time_scale, 1.0), "time_scale starts at 1.0")
	_check(_events.is_empty(), "creation emits no signal")


func _test_one_game_hour_lasts_30_real_seconds() -> void:
	var clock: GameClock = _new_clock()
	clock.advance(REAL_SECONDS_PER_GAME_HOUR - 0.5)
	_check(_reading(clock) == [1, 8, 59], "29.5 real seconds read 08:59")
	_check(_events.is_empty(), "no hour_changed before the hour is complete")
	clock.advance(0.5)
	_check(_reading(clock) == [1, 9, 0], "30 real seconds read 09:00")
	_check(_events == [[EVENT_HOUR, 9]], "hour_changed(9) is emitted once at 09:00")


func _test_600_seconds_run_from_0800_to_0400() -> void:
	var stepped: GameClock = _new_clock()
	var half_second_steps: int = int(REAL_SECONDS_PER_DAY / 0.5)
	for step: int in half_second_steps - 1:
		stepped.advance(0.5)
	_check(_reading(stepped) == [1, 3, 59], "599.5 simulated seconds read 03:59")
	_check(not stepped.is_locked(), "the clock is not locked before 600 seconds")
	stepped.advance(0.5)
	_check(_reading(stepped) == [1, 4, 0], "600 simulated seconds read 04:00")
	_check(stepped.is_locked(), "600 simulated seconds lock the day")
	_check(_emitted_hours() == HOURS_OF_A_FULL_DAY, "every hour from 09:00 to 04:00 is announced in order")

	var single_step: GameClock = _new_clock()
	single_step.advance(REAL_SECONDS_PER_DAY)
	_check(_reading(single_step) == [1, 4, 0], "one 600 second step also reads 04:00")
	_check(_emitted_hours() == HOURS_OF_A_FULL_DAY, "one long step still announces every crossed hour")


func _test_frame_sized_steps_reach_the_lock() -> void:
	var clock: GameClock = _new_clock()
	var frame: float = 1.0 / 60.0
	for step: int in 35990:
		clock.advance(frame)
	_check(not clock.is_locked(), "60 fps steps do not lock ten frames before 600 seconds")
	for step: int in 11:
		clock.advance(frame)
	_check(clock.is_locked(), "60 fps steps lock within one frame of 600 seconds")
	_check(_reading(clock) == [1, 4, 0], "the locked clock reads exactly 04:00")


func _test_lock_stops_the_clock() -> void:
	var clock: GameClock = _new_clock()
	clock.advance(REAL_SECONDS_PER_DAY - REAL_SECONDS_PER_GAME_HOUR)
	_check(_reading(clock) == [1, 3, 0], "570 seconds read 03:00")
	_events.clear()

	clock.advance(REAL_SECONDS_PER_GAME_HOUR * 3.0)
	_check(_events == [[EVENT_HOUR, 4], [EVENT_LOCKED]], "04:00 emits hour_changed(4) and then day_locked once")
	_check(_reading(clock) == [1, 4, 0], "an overshooting step stops at 04:00")

	_events.clear()
	clock.advance(REAL_SECONDS_PER_DAY)
	_check(_reading(clock) == [1, 4, 0], "a locked clock does not advance")
	_check(_events.is_empty(), "a locked clock emits nothing more")


func _test_time_scale_accelerates_without_passing_the_lock() -> void:
	var clock: GameClock = _new_clock()
	clock.time_scale = 2.0
	clock.advance(REAL_SECONDS_PER_GAME_HOUR / 2.0)
	_check(_reading(clock) == [1, 9, 0], "at x2 one game hour takes 15 real seconds")

	clock.time_scale = 8.0
	clock.advance(REAL_SECONDS_PER_DAY * 100.0)
	_check(_reading(clock) == [1, 4, 0], "x8 over a huge step still stops at 04:00")
	_check(clock.is_locked(), "x8 locks the day")
	_check(_events.count([EVENT_LOCKED]) == 1, "an accelerated lock emits day_locked once")

	var stopped: GameClock = _new_clock()
	stopped.time_scale = 0.0
	stopped.advance(REAL_SECONDS_PER_DAY)
	_check(_reading(stopped) == [1, 8, 0], "time_scale 0.0 holds the hour")


func _test_invalid_inputs_are_rejected() -> void:
	var clock: GameClock = _new_clock()
	clock.time_scale = 4.0
	for invalid: float in [-1.0, NAN, INF]:
		clock.time_scale = invalid
		_check(is_equal_approx(clock.time_scale, 4.0), "time_scale %s is rejected" % invalid)
	clock.time_scale = 1.0

	for invalid: float in [-30.0, NAN, INF]:
		clock.advance(invalid)
		_check(_reading(clock) == [1, 8, 0], "advance(%s) is ignored" % invalid)
	_check(_events.is_empty(), "rejected input emits no signal")


func _test_sleep_starts_the_next_day() -> void:
	var clock: GameClock = _new_clock()
	clock.advance(REAL_SECONDS_PER_DAY)
	_events.clear()

	clock.sleep()
	_check(_reading(clock) == [2, 8, 0], "sleeping at 04:00 wakes on day 2 at 08:00")
	_check(not clock.is_locked(), "sleeping unlocks the clock")
	_check(_events == [[EVENT_DAY, 2]], "sleep emits day_changed(2) and nothing else")

	clock.advance(REAL_SECONDS_PER_GAME_HOUR)
	_check(_reading(clock) == [2, 9, 0], "the clock runs again after sleeping")

	_events.clear()
	clock.sleep()
	_check(_reading(clock) == [3, 8, 0], "sleeping before 04:00 also wakes the next day at 08:00")
	_check(_events == [[EVENT_DAY, 3]], "an early sleep emits day_changed(3) and nothing else")


func _test_each_hour_changed_is_one_elapsed_hour() -> void:
	var clock: GameClock = _new_clock()
	clock.advance(REAL_SECONDS_PER_DAY)
	clock.sleep()
	clock.advance(REAL_SECONDS_PER_DAY)
	_check(
		_emitted_hours() == HOURS_OF_A_FULL_DAY + HOURS_OF_A_FULL_DAY,
		"two full days with a sleep between them emit 20 hour_changed each"
	)


func _test_day_change_is_idempotent() -> void:
	var clock: GameClock = _new_clock()
	clock.advance(REAL_SECONDS_PER_DAY)
	_events.clear()

	_check(clock.begin_day(2), "the first change to day 2 is applied")
	clock.advance(REAL_SECONDS_PER_GAME_HOUR * 2.0)
	var after_first: Array[int] = _reading(clock)
	var events_after_first: Array = _events.duplicate()
	_check(after_first == [2, 10, 0], "day 2 runs to 10:00")

	_check(not clock.begin_day(2), "repeating the change to day 2 reports that nothing changed")
	_check(_reading(clock) == after_first, "repeating the change keeps the day and the hour")
	_check(_events == events_after_first, "repeating the change emits no signal")
	_check(_events.count([EVENT_DAY, 2]) == 1, "day_changed(2) is emitted exactly once")

	_check(not clock.begin_day(1), "a change to a past day is ignored")
	_check(not clock.begin_day(4), "a change that skips a day is rejected")
	_check(_reading(clock) == after_first, "ignored changes leave the clock untouched")
	_check(_events == events_after_first, "ignored changes emit no signal")


func _test_sleeping_from_a_listener_drops_the_old_day() -> void:
	var clock: GameClock = _new_clock()
	_sleep_at_hour = 10
	clock.hour_changed.connect(_sleep_when_hour_matches.bind(clock))
	clock.advance(REAL_SECONDS_PER_GAME_HOUR * 5.0)
	_check(_reading(clock) == [2, 8, 0], "a listener that sleeps at 10:00 leaves the clock on day 2 at 08:00")
	_check(_emitted_hours() == [9, 10], "the hours left of the slept day are not announced")


func _sleep_when_hour_matches(hour: int, clock: GameClock) -> void:
	if hour == _sleep_at_hour:
		_sleep_at_hour = -1
		clock.sleep()


func _test_saved_state_restores_the_reading_without_signals() -> void:
	var readings: Dictionary[String, Array] = {
		"the first morning": [0.0, [1, 8, 0], false],
		"a half step into a minute": [95.25, [1, 11, 10], false],
		"one step before the lock": [REAL_SECONDS_PER_DAY - 0.5, [1, 3, 59], false],
		"the 04:00 lock": [REAL_SECONDS_PER_DAY, [1, 4, 0], true],
	}
	for label: String in readings:
		var source: GameClock = _new_clock()
		source.advance(readings[label][0])
		_check(_reading(source) == readings[label][1], "%s reads %s" % [label, readings[label][1]])
		var saved: Dictionary = source.to_save()

		var restored: GameClock = _new_clock()
		_check(restored.from_save(saved), "%s is restored" % label)
		_check(_reading(restored) == _reading(source), "%s restores the day, the hour and the minute" % label)
		_check(restored.is_locked() == readings[label][2], "%s restores the 04:00 lock" % label)
		_check(restored.to_save() == saved, "%s saves again to the same state" % label)
		_check(_events.is_empty(), "%s is restored without any signal" % label)

	var later: GameClock = _new_clock()
	later.sleep()
	later.sleep()
	later.advance(REAL_SECONDS_PER_GAME_HOUR * 3.5)
	var day_3: Dictionary = later.to_save()
	var fresh: GameClock = _new_clock()
	_check(fresh.from_save(day_3) and _reading(fresh) == [3, 11, 30], "a new clock restores day 3 at 11:30")
	_check(_events.is_empty(), "restoring a later day emits no day_changed")
	fresh.advance(REAL_SECONDS_PER_GAME_HOUR * 0.5)
	_check(_reading(fresh) == [3, 12, 0] and _emitted_hours() == [12], "a restored clock keeps running from its reading")


func _test_restore_is_not_a_day_change() -> void:
	var clock: GameClock = _new_clock()
	var day_1: Dictionary = clock.to_save()
	clock.sleep()
	clock.sleep()
	var day_3: Dictionary = clock.to_save()
	_events.clear()

	_check(clock.from_save(day_1) and _reading(clock) == [1, 8, 0], "a restore can go back to an earlier day")
	_check(clock.from_save(day_3) and _reading(clock) == [3, 8, 0], "a restore can jump over a day")
	_check(not clock.begin_day(3), "replaying the day change of the restored day changes nothing")
	_check(_events.is_empty(), "neither the restores nor the replay emit a signal")
	clock.sleep()
	_check(_events == [[EVENT_DAY, 4]], "sleeping after a restore changes the day once")


func _test_invalid_saved_state_is_rejected() -> void:
	var clock: GameClock = _new_clock()
	clock.sleep()
	clock.advance(REAL_SECONDS_PER_GAME_HOUR)
	_events.clear()
	var invalid: Array[Dictionary] = [
		{},
		{"day": 2},
		{"elapsed": 30.0},
		{"day": 0, "elapsed": 30.0},
		{"day": 2.0, "elapsed": 30.0},
		{"day": "2", "elapsed": 30.0},
		{"day": 2, "elapsed": 30},
		{"day": 2, "elapsed": -0.5},
		{"day": 2, "elapsed": REAL_SECONDS_PER_DAY + 0.5},
		{"day": 2, "elapsed": NAN},
		{"day": 2, "elapsed": INF},
	]
	for data: Dictionary in invalid:
		_check(not clock.from_save(data), "from_save(%s) is rejected" % [data])
		_check(_reading(clock) == [2, 9, 0], "from_save(%s) leaves the clock untouched" % [data])
	_check(_events.is_empty(), "rejected state emits no signal")


func _test_continuous_hour_is_exact() -> void:
	var clock: GameClock = _new_clock()
	_check(is_equal_approx(clock.get_hour_float(), 8.0), "a new clock reads 08:00 as 8.0 hours")
	clock.advance(0.5)
	_check(is_equal_approx(clock.get_hour_float(), 8.0 + 0.5 / REAL_SECONDS_PER_GAME_HOUR),
		"half a real second is one game minute in the continuous reading")
	clock.advance(REAL_SECONDS_PER_GAME_HOUR * 4.0 - 0.5)
	_check(is_equal_approx(clock.get_hour_float(), 12.0), "120 real seconds read noon as 12.0 hours")
	_check(int(clock.get_hour_float()) == clock.get_hour(), "the integer part matches get_hour()")
	clock.advance(REAL_SECONDS_PER_GAME_HOUR * 12.0)
	_check(is_equal_approx(clock.get_hour_float(), 0.0), "midnight wraps the continuous reading to 0.0")
	clock.advance(REAL_SECONDS_PER_GAME_HOUR * 4.0)
	_check(is_equal_approx(clock.get_hour_float(), 4.0), "the 04:00 lock reads 4.0 hours")
	_check(clock.is_locked(), "the continuous reading does not unlock the clock")


func _test_contract_documents_every_signal() -> void:
	var contract: String = FileAccess.get_file_as_string(CONTRACT_PATH)
	_check(not contract.is_empty(), "%s can be read" % CONTRACT_PATH)
	for declaration: String in CONTRACT_SIGNALS.values():
		_check(contract.contains(declaration), "the contract documents `%s`" % declaration)

	var declared: Array[String] = []
	for info: Dictionary in GameClockScript.get_script_signal_list():
		declared.append(info["name"])
	declared.sort()
	var documented: Array[String] = CONTRACT_SIGNALS.keys()
	documented.sort()
	_check(declared == documented, "GameClock declares exactly the documented signals, got %s" % [declared])


func _test_tree_pause_stops_the_clock() -> void:
	var clock: GameClock = _new_clock()
	clock.time_scale = 8.0
	root.add_child(clock)

	_check(await _runs_within_timeout(clock), "the clock advances on its own inside the tree")

	paused = true
	await process_frame
	var frozen: Array[int] = _reading(clock)
	var deadline: int = Time.get_ticks_msec() + PAUSE_WINDOW_MSEC
	while Time.get_ticks_msec() < deadline:
		await process_frame
	_check(_reading(clock) == frozen, "the hour does not advance while the tree is paused")

	paused = false
	_check(await _runs_within_timeout(clock), "the clock advances again after the pause ends")
	root.remove_child(clock)


func _runs_within_timeout(clock: GameClock) -> bool:
	var start: Array[int] = _reading(clock)
	var deadline: int = Time.get_ticks_msec() + PROGRESS_TIMEOUT_MSEC
	while _reading(clock) == start and Time.get_ticks_msec() < deadline:
		await process_frame
	return _reading(clock) != start


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL: %s" % message)
