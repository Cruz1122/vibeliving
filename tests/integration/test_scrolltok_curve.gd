extends SceneTree
## ScrollTok has one curve owner (BUG-D8, X-D6, BAL-D7): LeisureState. The clock
## scale stays within x1-x2.5 and every pulse goes through DopamineResistance.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_scrolltok_curve.gd

const GameClockScript: GDScript = preload("res://game/core/clock/game_clock.gd")
const VitalsStateScript: GDScript = preload("res://game/gameplay/vitals/vitals_state.gd")
const WellbeingCycleScript: GDScript = preload("res://game/gameplay/wellbeing/wellbeing_cycle.gd")
const LeisureStateScript: GDScript = preload("res://game/gameplay/leisure/leisure_state.gd")

const SOURCE: StringName = &"scrolltok"
const BAR_DOPAMINE: StringName = &"dopamine"
const MAX_SCALE: float = 2.5
const BASE_PULSE: float = 0.15

var _failures: int = 0


func _initialize() -> void:
	_test_wellbeing_cycle_has_no_scrolltok_curve()
	_test_curve_is_one_to_two_and_a_half()
	_test_third_pulse_pays_less_than_the_first()
	_test_resistance_floor_holds()
	_test_sleep_resets_the_pulse_resistance()

	if _failures == 0:
		print("PASS test_scrolltok_curve")
	else:
		printerr("FAIL test_scrolltok_curve: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _new_leisure() -> Array:
	var clock: GameClock = GameClockScript.new()
	var vitals: VitalsState = VitalsStateScript.new()
	vitals.set_bar_value(BAR_DOPAMINE, 0.0)
	var leisure: LeisureState = LeisureStateScript.new(clock, vitals)
	leisure.start(SOURCE)
	return [clock, vitals, leisure]


## The legacy curve on WellbeingCycle (and its x5 immersion) is gone, so two
## owners can never disagree again.
func _test_wellbeing_cycle_has_no_scrolltok_curve() -> void:
	var vitals: VitalsState = VitalsStateScript.new()
	var cycle: WellbeingCycle = WellbeingCycleScript.new(vitals)
	_check(not cycle.has_method(&"scrolltok_tick"), "WellbeingCycle no longer owns a ScrollTok tick")
	_check(not cycle.has_method(&"stop_scrolltok"), "WellbeingCycle no longer owns a ScrollTok stop")


func _test_curve_is_one_to_two_and_a_half() -> void:
	var state: Array = _new_leisure()
	var clock: GameClock = state[0]
	var leisure: LeisureState = state[2]
	_check(is_equal_approx(clock.time_scale, 1.0), "ScrollTok starts at x1")
	var highest: float = 0.0
	var lowest: float = 99.0
	for _step: int in range(300):
		leisure.tick(0.5)
		highest = maxf(highest, clock.time_scale)
		lowest = minf(lowest, clock.time_scale)
		if is_equal_approx(leisure.get_elapsed_seconds(), 37.5):
			_check(is_equal_approx(clock.time_scale, 1.75), "ScrollTok is at x1.75 halfway")
		if is_equal_approx(leisure.get_elapsed_seconds(), 75.0):
			_check(is_equal_approx(clock.time_scale, MAX_SCALE), "ScrollTok held 75 s runs at x2.5")
	_check(lowest >= 1.0, "the clock never drops below x1, got %s" % lowest)
	_check(highest <= MAX_SCALE + 0.0001, "the clock never passes x2.5, got %s" % highest)
	clock.free()


func _test_third_pulse_pays_less_than_the_first() -> void:
	var state: Array = _new_leisure()
	var clock: GameClock = state[0]
	var vitals: VitalsState = state[1]
	var leisure: LeisureState = state[2]
	var gains: Array[float] = []
	for _pulse: int in range(3):
		var before: float = vitals.get_bar_value(BAR_DOPAMINE)
		leisure.tick(30.0)
		gains.append(vitals.get_bar_value(BAR_DOPAMINE) - before)
	_check(is_equal_approx(gains[0], BASE_PULSE), "the first pulse pays the full 0.15")
	_check(is_equal_approx(gains[1], BASE_PULSE * 0.8), "the second pulse pays x0.8")
	_check(gains[2] < gains[0] and is_equal_approx(gains[2], BASE_PULSE * 0.64), "the third pulse pays x0.64")
	clock.free()


func _test_resistance_floor_holds() -> void:
	var state: Array = _new_leisure()
	var clock: GameClock = state[0]
	var vitals: VitalsState = state[1]
	var leisure: LeisureState = state[2]
	var last_gain: float = 0.0
	for _pulse: int in range(12):
		var before: float = vitals.get_bar_value(BAR_DOPAMINE)
		leisure.tick(30.0)
		last_gain = vitals.get_bar_value(BAR_DOPAMINE) - before
		vitals.set_bar_value(BAR_DOPAMINE, 0.0)
	_check(is_equal_approx(last_gain, BASE_PULSE * 0.2), "the pulse never pays less than x0.2, got %s" % last_gain)
	clock.free()


func _test_sleep_resets_the_pulse_resistance() -> void:
	var state: Array = _new_leisure()
	var clock: GameClock = state[0]
	var vitals: VitalsState = state[1]
	var leisure: LeisureState = state[2]
	leisure.tick(30.0)
	leisure.tick(30.0)
	clock.sleep()
	vitals.set_bar_value(BAR_DOPAMINE, 0.0)
	leisure.start(SOURCE)
	leisure.tick(30.0)
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), BASE_PULSE), "sleeping resets the ScrollTok resistance")
	clock.free()


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
