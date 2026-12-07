extends SceneTree
## Headless unit test for the leisure module (#160).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/leisure/tests/test_leisure_state.gd

const GameClockScript: GDScript = preload("res://game/core/clock/game_clock.gd")
const VitalsStateScript: GDScript = preload("res://game/gameplay/vitals/vitals_state.gd")
const LeisureStateScript: GDScript = preload("res://game/gameplay/leisure/leisure_state.gd")

const SOURCE_SCROLLTOK: StringName = &"scrolltok"
const SOURCE_WASTESTATION: StringName = &"wastestation"
const BAR_DOPAMINE: StringName = &"dopamine"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _clock: GameClock
var _vitals: VitalsState
var _leisure: LeisureState
var _hours: Array[int] = []
var _deadline_hour: int = 1
var _deadline_late: bool = false
var _deadline_observed_hour: int = -1


func _initialize() -> void:
	_test_scrolltok_starts_at_x1_and_ramps()
	_test_scrolltok_is_faster_after_thirty_seconds()
	_test_wastestation_runs_at_x4()
	_test_dopamine_pulses_and_phone_factors()
	_test_wastestation_dopamine()
	_test_stop_restores_time_scale()
	_test_day_locked_stops_the_session()
	_test_deadline_hour_is_not_skipped()
	_test_sleep_resets_dopamine_resistance()
	_test_unknown_phone_level_is_rejected()
	_free_state()

	if _failures == 0:
		print("PASS test_leisure_state")
	else:
		printerr("FAIL test_leisure_state: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_state(phone_level: int = 1) -> void:
	_free_state()
	_clock = GameClockScript.new()
	_vitals = VitalsStateScript.new()
	_leisure = LeisureStateScript.new(_clock, _vitals, phone_level)


func _free_state() -> void:
	if _leisure != null:
		_leisure.stop()
	if is_instance_valid(_clock):
		_clock.free()
	_leisure = null
	_clock = null
	_vitals = null


func _test_scrolltok_starts_at_x1_and_ramps() -> void:
	_new_state()
	_check(_leisure.start(SOURCE_SCROLLTOK), "ScrollTok starts")
	_check(is_equal_approx(_clock.time_scale, 1.0), "ScrollTok starts at x1")

	_leisure.tick(10.0)
	_check(_clock.time_scale > 1.0 and _clock.time_scale < 2.5, "after 10 seconds ScrollTok accelerates")

	_leisure.tick(20.0)
	_check(_clock.time_scale > 1.0 and _clock.time_scale < 2.5, "after 30 seconds ScrollTok is still ramping")

	_leisure.tick(45.0)
	_check(is_equal_approx(_clock.time_scale, 2.5), "after 75 seconds ScrollTok reaches x2.5")

	_leisure.tick(30.0)
	_check(is_equal_approx(_clock.time_scale, 2.5), "the multiplier never passes x2.5")


func _test_scrolltok_is_faster_after_thirty_seconds() -> void:
	_new_state()
	_leisure.start(SOURCE_SCROLLTOK)
	var entry_scale: float = _clock.time_scale
	_leisure.tick(30.0)
	_check(_clock.time_scale > entry_scale, "after 30 seconds the clock is faster than on entry")


func _test_wastestation_runs_at_x4() -> void:
	_new_state()
	_check(_leisure.start(SOURCE_WASTESTATION), "WasteStation starts")
	_check(is_equal_approx(_clock.time_scale, 4.0), "WasteStation starts at x4")
	_leisure.tick(100.0)
	_check(is_equal_approx(_clock.time_scale, 4.0), "WasteStation stays at x4")


func _test_dopamine_pulses_and_phone_factors() -> void:
	_new_state(1)
	_leisure.start(SOURCE_SCROLLTOK)
	_leisure.tick(30.0)
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.15),
		"ScrollTok gives 15 dopamine per 30 seconds with a level 1 phone"
	)

	_new_state(2)
	_leisure.start(SOURCE_SCROLLTOK)
	_check(is_equal_approx(_leisure.get_phone_factor(), 1.5), "phone level 2 exposes a 1.5 factor")
	_leisure.tick(30.0)
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.225),
		"phone level 2 gives 1.5 times the ScrollTok dopamine"
	)

	_new_state(3)
	_leisure.start(SOURCE_SCROLLTOK)
	_leisure.tick(30.0)
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.30),
		"phone level 3 gives twice the ScrollTok dopamine"
	)


func _test_wastestation_dopamine() -> void:
	_new_state(3)
	_leisure.start(SOURCE_WASTESTATION)
	_leisure.tick(30.0)
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.20),
		"WasteStation gives 20 dopamine per 30 seconds"
	)
	_check(
		is_equal_approx(_leisure.get_dopamine_awarded(), 0.20),
		"the session reports the dopamine it requested"
	)


func _test_stop_restores_time_scale() -> void:
	_new_state()
	_leisure.start(SOURCE_SCROLLTOK)
	_leisure.tick(10.0)
	_check(_clock.time_scale > 1.0 and _clock.time_scale < 2.5, "the session raised the clock")

	_check(_leisure.stop(), "stop returns true for an active session")
	_check(not _leisure.is_active(), "the session is inactive after stop")
	_check(is_equal_approx(_clock.time_scale, 1.0), "stop restores the normal scale")
	_check(not _leisure.stop(), "stopping an inactive session returns false")


func _test_day_locked_stops_the_session() -> void:
	_new_state()
	_clock.advance(590.0)
	_check(_clock.get_hour() == 3, "the clock is one hour before 04:00")

	_check(_leisure.start(SOURCE_SCROLLTOK), "ScrollTok starts before the lock")
	_leisure.tick(10.0)
	_clock.advance(10.0)

	_check(_clock.is_locked(), "the accelerated step reaches 04:00")
	_check(not _leisure.is_active(), "day_locked stops the session")
	_check(is_equal_approx(_clock.time_scale, 1.0), "the lock restores the normal scale")
	_check(not _leisure.start(SOURCE_SCROLLTOK), "a locked clock rejects a new session")


func _test_deadline_hour_is_not_skipped() -> void:
	_new_state()
	_hours.clear()
	_deadline_late = false
	_deadline_observed_hour = -1
	_clock.hour_changed.connect(_on_hour_changed)

	_check(_leisure.start(SOURCE_SCROLLTOK), "the accelerated session starts")
	for _step: int in range(400):
		_leisure.tick(1.0)
		_clock.advance(1.0)
		if _clock.is_locked():
			break

	_check(_clock.is_locked(), "the accelerated session reaches 04:00")
	_check(_deadline_late, "the 01:00 deadline becomes late during the session")
	_check(_deadline_observed_hour == 1, "the deadline is late exactly at its scheduled hour")
	_check(
		_hours == [9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 0, 1, 2, 3, 4],
		"the accelerated session emits every hour once"
	)
	_check(not _leisure.is_active(), "the lock stops the session")

	_clock.hour_changed.disconnect(_on_hour_changed)


func _test_sleep_resets_dopamine_resistance() -> void:
	_new_state()
	_leisure.start(SOURCE_SCROLLTOK)
	_leisure.tick(30.0)
	_leisure.tick(30.0)
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.27),
		"the second ScrollTok pulse gives 20 percent less"
	)

	_clock.sleep()
	_check(not _leisure.is_active(), "sleeping ends the session")
	_vitals.set_bar_value(BAR_DOPAMINE, 0.0)
	_check(_leisure.start(SOURCE_SCROLLTOK), "a new session starts after sleeping")
	_leisure.tick(30.0)
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.15),
		"sleeping resets the dopamine resistance"
	)


func _test_unknown_phone_level_is_rejected() -> void:
	_new_state(1)
	_check(not _leisure.set_phone_level(9), "an unknown phone level is rejected")
	_check(_leisure.get_phone_level() == 1, "the previous phone level stays active")
	_check(is_equal_approx(_leisure.get_phone_factor(), 1.0), "the previous factor stays active")


func _on_hour_changed(hour: int) -> void:
	_hours.append(hour)
	if hour == _deadline_hour:
		_deadline_late = true
		_deadline_observed_hour = _clock.get_hour()


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
