extends SceneTree
## Headless unit test for StateModifiers (19_state_modifiers.md, sections 2 and 3).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/wellbeing/tests/test_state_modifiers.gd

const StateModifiersScript: GDScript = preload("res://game/gameplay/wellbeing/state_modifiers.gd")

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1
const BASE_PHRASE_SECONDS: float = 8.0
## Bars that trigger no row: dopamine between 25 and 75, no stress, no sleep.
const CALM: Dictionary = {&"dopamine": 0.50, &"stress": 0.0, &"sleep": 0.0, &"rumination": 0.0}

var _failures: int = 0


func _initialize() -> void:
	_test_neutral_snapshot()
	_test_calm_bars_change_nothing()
	_test_dopamine_rows()
	_test_stress_rows()
	_test_sleep_rows()
	_test_psychosis_row()
	_test_buff_row()
	_test_rows_combine()
	_test_buff_ignores_zone_penalties_only()
	_test_zone_floors_and_ceiling()
	_test_phrase_floor()
	_test_thresholds_tolerate_float_drift()
	_test_debuffed_bars()

	if _failures == 0:
		print("PASS test_state_modifiers")
	else:
		printerr("FAIL test_state_modifiers: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_neutral_snapshot() -> void:
	var neutral: StateModifiers = StateModifiersScript.new()
	_check(is_equal_approx(neutral.work_multiplier, 1.0), "a new snapshot keeps work")
	_check(is_equal_approx(neutral.apply_zone(0.2), 0.2), "a new snapshot keeps the zone")
	_check(is_equal_approx(neutral.apply_sweep(2.0), 2.0), "a new snapshot keeps the sweep")
	_check(is_equal_approx(neutral.apply_phrase_seconds(8.0), 8.0), "a new snapshot keeps the phrase")
	_check(not neutral.has_decoy_zone, "a new snapshot has no decoy zone")


func _test_calm_bars_change_nothing() -> void:
	var calm: StateModifiers = _eval(CALM)
	_check(is_equal_approx(calm.work_multiplier, 1.0), "calm bars keep work")
	_check(is_equal_approx(calm.zone_multiplier, 1.0), "calm bars keep the zone")
	_check(is_equal_approx(calm.zone_floor, 0.05), "calm bars use the 5 % floor")
	_check(is_equal_approx(calm.sweep_multiplier, 1.0), "calm bars keep the sweep")
	_check(is_zero_approx(calm.phrase_seconds_delta), "calm bars keep the phrase")
	_check(not calm.ignores_zone_penalties and not calm.has_decoy_zone, "calm bars set no flag")


func _test_dopamine_rows() -> void:
	var high: StateModifiers = _eval(_with(&"dopamine", 0.75))
	_check(is_equal_approx(high.work_multiplier, 1.20), "dopamine 75 multiplies work by 1.20")
	_check(is_equal_approx(high.phrase_seconds_delta, 0.5), "dopamine 75 adds 0.5 s per phrase")
	_check(is_equal_approx(high.zone_multiplier, 1.0), "dopamine does not touch the zone")
	var just_below: StateModifiers = _eval(_with(&"dopamine", 0.74))
	_check(is_equal_approx(just_below.work_multiplier, 1.0), "dopamine 74 gives no work bonus")
	_check(is_zero_approx(just_below.phrase_seconds_delta), "dopamine 74 gives no phrase bonus")
	var low: StateModifiers = _eval(_with(&"dopamine", 0.24))
	_check(is_equal_approx(low.phrase_seconds_delta, -1.0), "dopamine below 25 takes 1 s per phrase")
	_check(is_equal_approx(low.work_multiplier, 1.0), "low dopamine does not touch work")
	_check(is_zero_approx(_eval(_with(&"dopamine", 0.25)).phrase_seconds_delta), "dopamine 25 is not low")


func _test_stress_rows() -> void:
	_check(is_equal_approx(_eval(_with(&"stress", 0.69)).zone_multiplier, 1.0), "stress 69 keeps the zone")
	var seventy: StateModifiers = _eval(_with(&"stress", 0.70))
	_check(is_equal_approx(seventy.zone_multiplier, 0.85), "stress 70 multiplies the zone by 0.85")
	_check(is_zero_approx(seventy.phrase_seconds_delta), "stress 70 does not touch the phrase")
	var ninety: StateModifiers = _eval(_with(&"stress", 0.90))
	_check(is_equal_approx(ninety.zone_multiplier, 0.70), "stress 90 replaces 0.85 with 0.70")
	_check(is_equal_approx(ninety.phrase_seconds_delta, -1.0), "stress 90 takes 1 s per phrase")


func _test_sleep_rows() -> void:
	_check(is_equal_approx(_eval(_with(&"sleep", 0.69)).zone_multiplier, 1.0), "sleep 69 keeps the zone")
	var seventy: StateModifiers = _eval(_with(&"sleep", 0.70))
	_check(is_equal_approx(seventy.zone_multiplier, 0.90), "sleep 70 multiplies the zone by 0.90")
	_check(is_zero_approx(seventy.phrase_seconds_delta), "sleep 70 does not touch the phrase")
	var ninety: StateModifiers = _eval(_with(&"sleep", 0.90))
	_check(is_equal_approx(ninety.zone_multiplier, 0.85), "sleep 90 replaces 0.90 with 0.85")
	_check(is_equal_approx(ninety.phrase_seconds_delta, -1.0), "sleep 90 takes 1 s per phrase")
	_check(not ninety.has_decoy_zone, "sleep alone shows no decoy zone")


func _test_psychosis_row() -> void:
	var bars: Dictionary = CALM.duplicate()
	bars[&"sleep"] = 0.90
	bars[&"stress"] = 0.90
	var psychosis: StateModifiers = StateModifiersScript.evaluate(bars, false, true)
	_check(psychosis.has_decoy_zone, "psychosis shows a decoy zone")
	_check(is_equal_approx(psychosis.zone_multiplier, 0.70 * 0.85), "psychosis keeps the stress and sleep zone rows")
	_check(
		is_equal_approx(psychosis.phrase_seconds_delta, -1.0 - 2.0),
		"psychosis takes 2 s, replacing the sleep 1 s, and keeps the stress 1 s"
	)
	var without_flag: StateModifiers = StateModifiersScript.evaluate(bars, false, false)
	_check(is_equal_approx(without_flag.phrase_seconds_delta, -2.0), "the same bars without the flag take 1 s for sleep")


func _test_buff_row() -> void:
	var buff: StateModifiers = StateModifiersScript.evaluate(CALM, true, false)
	_check(is_equal_approx(buff.work_multiplier, 2.0), "the buff doubles work")
	_check(is_equal_approx(buff.zone_floor, 1.0), "the buff zone covers the whole bar")
	_check(is_equal_approx(buff.sweep_multiplier, 1.3), "the buff sweep is 30 % slower")
	_check(is_equal_approx(buff.phrase_seconds_delta, 3.0), "the buff adds 3 s per phrase")
	_check(buff.ignores_zone_penalties, "the buff reports that it ignores zone penalties")
	_check(is_equal_approx(buff.apply_sweep(2.0), 2.6), "a 2 s sweep lasts 2.6 s during the buff")


func _test_rows_combine() -> void:
	var bars: Dictionary = {&"dopamine": 0.80, &"stress": 0.75, &"sleep": 0.95, &"rumination": 0.0}
	var mixed: StateModifiers = _eval(bars)
	_check(is_equal_approx(mixed.work_multiplier, 1.20), "high dopamine applies with stress and sleep")
	_check(is_equal_approx(mixed.zone_multiplier, 0.85 * 0.85), "stress 70 and sleep 90 multiply")
	_check(is_equal_approx(mixed.phrase_seconds_delta, 0.5 - 1.0), "dopamine and sleep phrase rows add")
	_check(is_equal_approx(mixed.apply_zone(0.20), 0.20 * 0.85 * 0.85), "the zone composes on the ramp")

	var buffed: StateModifiers = StateModifiersScript.evaluate(bars, true, false)
	_check(is_equal_approx(buffed.work_multiplier, 1.20 * 2.0), "dopamine and buff work multiply to 2.4")
	_check(is_equal_approx(buffed.phrase_seconds_delta, 0.5 - 1.0 + 3.0), "the buff adds to the other phrase rows")

	var worst: StateModifiers = StateModifiersScript.evaluate(
		{&"dopamine": 0.0, &"stress": 1.0, &"sleep": 1.0, &"rumination": 0.0}, false, true
	)
	_check(is_equal_approx(worst.phrase_seconds_delta, -4.0), "the worst state takes 4 s per phrase")
	_check(is_equal_approx(worst.apply_phrase_seconds(BASE_PHRASE_SECONDS), 4.0), "the worst state leaves 4 s of a base 8 s")


func _test_buff_ignores_zone_penalties_only() -> void:
	var bars: Dictionary = {&"dopamine": 0.10, &"stress": 0.95, &"sleep": 0.95, &"rumination": 0.0}
	var buffed: StateModifiers = StateModifiersScript.evaluate(bars, true, true)
	_check(is_equal_approx(buffed.zone_multiplier, 1.0), "the buff ignores the stress and sleep zone rows")
	_check(not buffed.has_decoy_zone, "a bar that is all zone has no psychosis decoy")
	_check(
		is_equal_approx(buffed.phrase_seconds_delta, -1.0 - 1.0 - 2.0 + 3.0),
		"the buff does not cancel the phrase penalties"
	)


func _test_zone_floors_and_ceiling() -> void:
	var stressed: StateModifiers = _eval({&"dopamine": 0.5, &"stress": 0.95, &"sleep": 0.95, &"rumination": 0.0})
	_check(is_equal_approx(stressed.apply_zone(0.05), 0.05), "a penalized zone never drops below 5 %")
	_check(is_equal_approx(stressed.apply_zone(0.10), 0.10 * 0.70 * 0.85), "a zone above the 5 % floor keeps the whole penalty")
	_check(is_equal_approx(stressed.apply_zone(0.20), 0.20 * 0.70 * 0.85), "a zone above the floor keeps the penalty")
	var buff: StateModifiers = StateModifiersScript.evaluate(CALM, true, false)
	_check(is_equal_approx(buff.apply_zone(0.08), 1.0), "a narrow ramp in the buff still fills the bar")
	_check(is_equal_approx(buff.apply_zone(1.0), 1.0), "the buff never makes the zone wider than the bar")


func _test_phrase_floor() -> void:
	var worst: StateModifiers = StateModifiersScript.evaluate(
		{&"dopamine": 0.0, &"stress": 1.0, &"sleep": 1.0, &"rumination": 0.0}, false, true
	)
	_check(is_equal_approx(worst.apply_phrase_seconds(5.0), 3.0), "a phrase never lasts less than 3 s")
	_check(is_equal_approx(worst.apply_phrase_seconds(7.5), 3.5), "a total above 3 s is kept")
	var calm: StateModifiers = _eval(CALM)
	_check(is_equal_approx(calm.apply_phrase_seconds(2.0), 3.0), "the floor applies even with no penalty")
	_check(
		is_equal_approx(calm.apply_phrase_seconds(BASE_PHRASE_SECONDS + 0.5), 8.5),
		"the communication bonus is part of the base"
	)


func _test_thresholds_tolerate_float_drift() -> void:
	var drifted: float = 0.5 + 0.1 + 0.1
	_check(is_equal_approx(drifted, 0.7), "the sum is 0.7 within float tolerance")
	_check(is_equal_approx(_eval(_with(&"stress", drifted)).zone_multiplier, 0.85), "a drifted 0.7 still reaches stress 70")
	_check(StateModifiersScript.reaches(0.9, 0.9), "reaches() is inclusive")
	_check(not StateModifiersScript.reaches(0.89, 0.9), "reaches() rejects a lower value")


func _test_debuffed_bars() -> void:
	_check(StateModifiersScript.debuffed_bars(CALM, false, false).is_empty(), "calm bars debuff nothing")
	var stressed: Dictionary = StateModifiersScript.debuffed_bars(_with(&"stress", 0.7), false, false)
	_check(stressed.keys() == [&"stress"], "stress at 70 debuffs only the stress bar")
	var sleepy: Dictionary = StateModifiersScript.debuffed_bars(_with(&"sleep", 0.75), false, false)
	_check(sleepy.keys() == [&"sleep"], "sleep at 75 debuffs only the sleep bar")
	var low: Dictionary = StateModifiersScript.debuffed_bars(_with(&"dopamine", 0.2), false, false)
	_check(low.keys() == [&"dopamine"], "dopamine below 25 shortens the phrase: a dopamine debuff")
	var high: Dictionary = StateModifiersScript.debuffed_bars(_with(&"dopamine", 0.8), false, false)
	_check(high.is_empty(), "a dopamine bonus is not a debuff")
	_check(StateModifiersScript.debuffed_bars(_with(&"stress", 0.8), true, false).is_empty(), "the buff lifts the zone penalties")
	var mad: Dictionary = StateModifiersScript.debuffed_bars(_with(&"sleep", 0.95), false, true)
	_check(mad.has(&"sleep") and not mad.has(&"rumination"), "psychosis shows on the sleep bar")
	_check(StateModifiersScript.debuffed_bars(_with(&"rumination", 1.0), false, false).is_empty(), "rumination never carries a debuff")


func _eval(bars: Dictionary) -> StateModifiers:
	return StateModifiersScript.evaluate(bars, false, false)


func _with(bar: StringName, value: float) -> Dictionary:
	var bars: Dictionary = CALM.duplicate()
	bars[bar] = value
	return bars


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  FAIL: %s" % message)
