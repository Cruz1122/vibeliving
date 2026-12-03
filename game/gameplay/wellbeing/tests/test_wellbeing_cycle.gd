extends SceneTree
## Headless unit test for the well-being rates and elucubración cycle (#122).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/wellbeing/tests/test_wellbeing_cycle.gd

const VitalsStateScript: GDScript = preload("res://game/gameplay/vitals/vitals_state.gd")
const WellbeingCycleScript: GDScript = preload("res://game/gameplay/wellbeing/wellbeing_cycle.gd")

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_SLEEP: StringName = &"sleep"
const BAR_STRESS: StringName = &"stress"
const BAR_RUMINATION: StringName = &"rumination"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _vitals: VitalsState
var _buff_activations: int = 0
var _buff_ends: int = 0
var _psychosis_starts: int = 0
var _psychosis_ends: int = 0


func _initialize() -> void:
	_test_initial_values()
	_test_hourly_rates()
	_test_full_awake_day()
	_test_bars_never_leave_range()
	_test_rumination_fills_and_activates_buff()
	_test_buff_expires_after_thirty_real_seconds()
	_test_psychosis_threshold()

	if _failures == 0:
		print("PASS test_wellbeing_cycle")
	else:
		printerr("FAIL test_wellbeing_cycle: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_cycle() -> WellbeingCycle:
	_reset_counters()
	_vitals = VitalsStateScript.new()
	var cycle: WellbeingCycle = WellbeingCycleScript.new(_vitals)
	cycle.buff_activated.connect(_on_buff_activated)
	cycle.buff_ended.connect(_on_buff_ended)
	cycle.psychosis_started.connect(_on_psychosis_started)
	cycle.psychosis_ended.connect(_on_psychosis_ended)
	cycle.begin_new_game()
	return cycle


func _reset_counters() -> void:
	_buff_activations = 0
	_buff_ends = 0
	_psychosis_starts = 0
	_psychosis_ends = 0


func _on_buff_activated() -> void:
	_buff_activations += 1


func _on_buff_ended() -> void:
	_buff_ends += 1


func _on_psychosis_started() -> void:
	_psychosis_starts += 1


func _on_psychosis_ended() -> void:
	_psychosis_ends += 1


func _test_initial_values() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	_check(is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.50), "new game dopamine starts at 50")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.0), "new game sleep starts at 0")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.20), "new game stress starts at 20")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.0), "new game rumination starts at 0")
	_check(not cycle.is_buff_active(), "the buff starts inactive")
	_check(not cycle.is_psychotic(), "psychosis starts inactive")


func _test_hourly_rates() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	cycle.advance_hour(false, false)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.47), "an awake hour drains 3 dopamine")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.04), "an awake hour adds 4 sleep")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.03), "an awake hour adds 3 rumination")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.20), "an awake hour does not change stress")

	var working: WellbeingCycle = _new_cycle()
	working.advance_hour(true, true)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_DOPAMINE), 0.45), "a working hour drains 5 dopamine")
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.09),
		"vibecoding adds 6 more rumination to the base 3"
	)


func _test_full_awake_day() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	for _hour: int in range(20):
		cycle.advance_hour(false, false)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.80), "20 awake hours leave sleep at 80")

	cycle.sleep_until(4, 0, 8)
	var hours_slept: float = 4.0
	_check(
		is_equal_approx(_vitals.get_bar_value(BAR_SLEEP), 0.80 - hours_slept * 0.10),
		"sleeping from 04:00 to 08:00 lowers sleep 10 per hour"
	)
	_check(is_equal_approx(_vitals.get_bar_value(BAR_STRESS), 0.0), "sleeping lowers stress 30")


func _test_bars_never_leave_range() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	for _hour: int in range(100):
		cycle.advance_hour(true, true)
	_check_bars_in_range("after a hundred working hours")
	for _hour: int in range(100):
		cycle.sleep_until(4, 0, 8)
	_check_bars_in_range("after a hundred sleeps")


func _test_rumination_fills_and_activates_buff() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	_vitals.set_bar_value(BAR_RUMINATION, 0.97)
	cycle.advance_hour(false, false)

	_check(cycle.is_buff_active(), "a full rumination bar activates the buff")
	_check(is_equal_approx(_vitals.get_bar_value(BAR_RUMINATION), 0.0), "activation empties the bar")
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 30.0), "the buff starts with 30 real seconds")
	_check(is_equal_approx(cycle.get_work_multiplier(), 1.5), "the buff multiplies work by 1.5")
	_check(is_equal_approx(cycle.get_zone_multiplier(), 1.25), "the buff multiplies the zone by 1.25")
	_check(is_equal_approx(cycle.get_phrase_time_bonus_seconds(), 2.0), "the buff adds 2 seconds to a phrase")
	_check(_buff_activations == 1, "activation emits once")


func _test_buff_expires_after_thirty_real_seconds() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	cycle._start_buff()
	cycle.advance_real_time(29.0)
	_check(cycle.is_buff_active(), "the buff is active one second before the end")
	_check(is_equal_approx(cycle.get_buff_remaining_seconds(), 1.0), "remaining time reaches one second")

	cycle.advance_real_time(1.0)
	_check(not cycle.is_buff_active(), "the buff ends at 30 real seconds")
	_check(is_zero_approx(cycle.get_buff_remaining_seconds()), "remaining time is zero after the end")
	_check(is_equal_approx(cycle.get_work_multiplier(), 1.0), "work returns to normal after the buff")
	_check(is_equal_approx(cycle.get_zone_multiplier(), 1.0), "zone returns to normal after the buff")
	_check(is_zero_approx(cycle.get_phrase_time_bonus_seconds()), "the phrase bonus disappears after the buff")
	_check(_buff_ends == 1, "the end emits once")


func _test_psychosis_threshold() -> void:
	var cycle: WellbeingCycle = _new_cycle()

	_vitals.set_bar_value(BAR_SLEEP, 0.89)
	cycle.advance_hour(false, false)
	_check(cycle.is_psychotic(), "sleep at 90 or more activates psychosis")
	_check(_psychosis_starts == 1, "psychosis activation emits once")

	_vitals.set_bar_value(BAR_SLEEP, 0.90)
	_check(cycle.is_psychotic(), "sleep exactly at 90 is psychotic")

	cycle.sleep_until(23, 0, 8)
	_check(not cycle.is_psychotic(), "sleeping below 90 ends psychosis")
	_check(_psychosis_ends == 1, "psychosis end emits once")

	_check_bars_in_range("after the psychosis transitions")


func _check_bars_in_range(context: String) -> void:
	for bar_id: StringName in VitalsStateScript.BAR_IDS:
		var value: float = _vitals.get_bar_value(bar_id)
		_check(value >= 0.0 and value <= 1.0, "%s %s stays in 0..100" % [context, bar_id])


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
