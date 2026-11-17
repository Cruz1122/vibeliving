extends SceneTree
## Headless unit test for the vitals state module (#36).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/vitals/tests/test_vitals_state.gd

const VitalsStateScript: GDScript = preload("res://game/gameplay/vitals/vitals_state.gd")

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_SLEEP: StringName = &"sleep"
const BAR_STRESS: StringName = &"stress"
const BAR_RUMINATION: StringName = &"rumination"
const ATTRIBUTE_VIBECODING: StringName = &"vibecoding"
const ATTRIBUTE_SAWING: StringName = &"sawing"
const UNKNOWN_ID: StringName = &"hunger"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _bar_events: Array = []
var _attribute_events: Array = []


func _initialize() -> void:
	_test_initial_state()
	_test_bar_clamping_and_events()
	_test_adjust_bar_value()
	_test_unknown_and_nan()
	_test_attributes()
	_test_instance_independence()

	if _failures == 0:
		print("PASS test_vitals_state")
	else:
		printerr("FAIL test_vitals_state: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_state() -> VitalsState:
	_bar_events.clear()
	_attribute_events.clear()
	var vitals: VitalsState = VitalsStateScript.new()
	vitals.bar_changed.connect(_on_bar_changed)
	vitals.attribute_changed.connect(_on_attribute_changed)
	return vitals


func _on_bar_changed(bar_id: StringName, new_value: float) -> void:
	_bar_events.append([bar_id, new_value])


func _on_attribute_changed(attribute_id: StringName, new_value: float) -> void:
	_attribute_events.append([attribute_id, new_value])


func _test_initial_state() -> void:
	var vitals: VitalsState = _new_state()
	for bar_id: StringName in VitalsStateScript.BAR_IDS:
		_check(is_equal_approx(vitals.get_bar_value(bar_id), 0.0), "%s starts at 0.0" % bar_id)
		_check(is_equal_approx(vitals.get_bar_capacity(bar_id), 1.0), "%s capacity starts at 1.0" % bar_id)
	for attribute_id: StringName in VitalsStateScript.ATTRIBUTE_IDS:
		_check(is_equal_approx(vitals.get_attribute_value(attribute_id), 0.0), "%s starts at 0.0" % attribute_id)
	_check(_bar_events.is_empty(), "initialization emits no bar events")
	_check(_attribute_events.is_empty(), "initialization emits no attribute events")


func _test_bar_clamping_and_events() -> void:
	var vitals: VitalsState = _new_state()

	_check(vitals.set_bar_value(BAR_DOPAMINE, 0.42), "known bar id accepted")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.42), "value stored")
	_check(_bar_events.size() == 1, "bar_changed emitted once")
	_check(_bar_events[0] == [BAR_DOPAMINE, 0.42], "bar_changed carries id and new value")

	_check(vitals.set_bar_value(BAR_DOPAMINE, 0.42), "same value is accepted")
	_check(_bar_events.size() == 1, "no signal when the value does not change")

	_check(vitals.set_bar_value(BAR_STRESS, 1.7), "value above range accepted and clamped")
	_check(is_equal_approx(vitals.get_bar_value(BAR_STRESS), 1.0), "value above range clamped to 1.0")
	_check(vitals.set_bar_value(BAR_SLEEP, 0.5), "sleep moved away from zero before the underflow case")
	_check(vitals.set_bar_value(BAR_SLEEP, -3.0), "value below range accepted and clamped")
	_check(is_equal_approx(vitals.get_bar_value(BAR_SLEEP), 0.0), "value below range clamped to 0.0")
	_check(_bar_events.size() == 4, "clamped changes emit one event each")

	_check(is_equal_approx(vitals.get_bar_capacity(BAR_STRESS), 1.0), "effective capacity stays 1.0")
	_check(vitals.get_bar_value(BAR_STRESS) <= vitals.get_bar_capacity(BAR_STRESS), "value never exceeds capacity")


func _test_adjust_bar_value() -> void:
	var vitals: VitalsState = _new_state()

	_check(vitals.adjust_bar_value(BAR_DOPAMINE, 0.25), "positive delta accepted")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.25), "positive delta applied")
	_check(vitals.adjust_bar_value(BAR_DOPAMINE, 2.0), "large positive delta accepted")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 1.0), "large positive delta clamped to capacity")
	_check(vitals.adjust_bar_value(BAR_DOPAMINE, -5.0), "large negative delta accepted")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.0), "large negative delta clamped to 0.0")
	_check(_bar_events.size() == 3, "adjust emits only on actual change")


func _test_unknown_and_nan() -> void:
	var vitals: VitalsState = _new_state()
	vitals.set_bar_value(BAR_RUMINATION, 0.5)
	var events_before: int = _bar_events.size()

	_check(is_equal_approx(vitals.get_bar_value(UNKNOWN_ID), 0.0), "unknown bar read returns 0.0")
	_check(not vitals.set_bar_value(UNKNOWN_ID, 0.5), "unknown bar write rejected")
	_check(not vitals.adjust_bar_value(UNKNOWN_ID, 0.1), "unknown bar delta rejected")
	_check(not vitals.set_attribute_value(UNKNOWN_ID, 0.5), "unknown attribute write rejected")
	_check(_bar_events.size() == events_before, "unknown ids emit no signals")

	_check(not vitals.set_bar_value(BAR_STRESS, NAN), "NaN bar value rejected")
	_check(is_equal_approx(vitals.get_bar_value(BAR_STRESS), 0.0), "NaN does not modify the bar")
	_check(not vitals.set_attribute_value(ATTRIBUTE_SAWING, NAN), "NaN attribute value rejected")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_SAWING), 0.0), "NaN does not modify the attribute")
	_check(_bar_events.size() == events_before, "NaN emits no signals")


func _test_attributes() -> void:
	var vitals: VitalsState = _new_state()

	_check(vitals.set_attribute_value(ATTRIBUTE_VIBECODING, 0.7), "known attribute id accepted")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_VIBECODING), 0.7), "attribute value stored")
	_check(_attribute_events.size() == 1, "attribute_changed emitted once")
	_check(_attribute_events[0] == [ATTRIBUTE_VIBECODING, 0.7], "attribute_changed carries id and new value")
	_check(_bar_events.is_empty(), "attribute change does not emit bar_changed")

	_check(vitals.set_attribute_value(ATTRIBUTE_VIBECODING, 1.9), "attribute above range accepted and clamped")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_VIBECODING), 1.0), "attribute clamped to 1.0")
	_check(vitals.set_attribute_value(ATTRIBUTE_SAWING, -1.0), "attribute below range accepted and clamped")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_SAWING), 0.0), "attribute clamped to 0.0")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.0), "attributes are independent from bars")


func _test_instance_independence() -> void:
	var first: VitalsState = _new_state()
	var second: VitalsState = VitalsStateScript.new()

	first.set_bar_value(BAR_DOPAMINE, 0.8)
	first.set_attribute_value(ATTRIBUTE_VIBECODING, 0.6)

	_check(is_equal_approx(first.get_bar_value(BAR_DOPAMINE), 0.8), "first instance keeps its value")
	_check(is_equal_approx(second.get_bar_value(BAR_DOPAMINE), 0.0), "second instance is not affected")
	_check(is_equal_approx(second.get_attribute_value(ATTRIBUTE_VIBECODING), 0.0), "second instance attributes are independent")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
