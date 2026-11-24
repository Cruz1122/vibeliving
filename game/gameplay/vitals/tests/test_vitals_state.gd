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

const CATEGORY_BAR: StringName = &"bar"
const CATEGORY_ATTRIBUTE: StringName = &"attribute"
const EMPTY_NAME: StringName = &""
const UNUSED_VALUE: float = -1.0

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _events: Array = []
var _reentrant_target: VitalsState
var _reentrant_results: Array[bool] = []
var _observed_values_during_emission: Array[float] = []


func _initialize() -> void:
	_test_initial_state()
	_test_bar_clamping_and_events()
	_test_adjust_bar_value()
	_test_unknown_and_non_finite_inputs()
	_test_attributes()
	_test_reentrant_mutations_are_rejected()
	_test_instance_independence()

	if _failures == 0:
		print("PASS test_vitals_state")
	else:
		printerr("FAIL test_vitals_state: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_state() -> VitalsState:
	_events.clear()
	var vitals: VitalsState = VitalsStateScript.new()
	vitals.value_changed.connect(_on_value_changed)
	return vitals


func _on_value_changed(
	category: StringName,
	id: StringName,
	new_value: float,
	affected_bar_id: StringName,
	affected_bar_value: float,
	affected_bar_capacity: float
) -> void:
	_events.append([
		category,
		id,
		new_value,
		affected_bar_id,
		affected_bar_value,
		affected_bar_capacity,
	])


func _test_initial_state() -> void:
	var vitals: VitalsState = _new_state()
	for bar_id: StringName in VitalsStateScript.BAR_IDS:
		_check(is_equal_approx(vitals.get_bar_value(bar_id), 0.0), "%s starts at 0.0" % bar_id)
		_check(is_equal_approx(vitals.get_bar_capacity(bar_id), 1.0), "%s capacity starts at 1.0" % bar_id)
	for attribute_id: StringName in VitalsStateScript.ATTRIBUTE_IDS:
		_check(is_equal_approx(vitals.get_attribute_value(attribute_id), 0.0), "%s starts at 0.0" % attribute_id)
	_check(_events.is_empty(), "initialization emits no events")


func _test_bar_clamping_and_events() -> void:
	var vitals: VitalsState = _new_state()

	_check(vitals.set_bar_value(BAR_DOPAMINE, 0.42), "known bar id accepted")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.42), "bar value stored")
	_check(_events.size() == 1, "bar mutation emits one event")
	_check(
		_events[0] == [CATEGORY_BAR, BAR_DOPAMINE, 0.42, BAR_DOPAMINE, 0.42, 1.0],
		"bar event carries canonical category, id, value, and capacity"
	)

	_check(vitals.set_bar_value(BAR_DOPAMINE, 0.42), "same bar value is accepted")
	_check(_events.size() == 1, "same value emits no event")

	_check(vitals.set_bar_value(BAR_STRESS, 1.7), "finite value above range is accepted and clamped")
	_check(is_equal_approx(vitals.get_bar_value(BAR_STRESS), 1.0), "bar value above range clamps to 1.0")
	_check(vitals.set_bar_value(BAR_SLEEP, 0.5), "bar can be moved away from its minimum")
	_check(vitals.set_bar_value(BAR_SLEEP, -3.0), "finite value below range is accepted and clamped")
	_check(is_equal_approx(vitals.get_bar_value(BAR_SLEEP), 0.0), "bar value below range clamps to 0.0")
	_check(_events.size() == 4, "each actual clamped change emits one event")

	var events_before_no_op_clamp: int = _events.size()
	_check(vitals.set_bar_value(BAR_STRESS, 2.0), "out-of-range no-op is accepted after clamping")
	_check(_events.size() == events_before_no_op_clamp, "clamped no-op emits no event")

	_check(is_equal_approx(vitals.get_bar_capacity(BAR_STRESS), 1.0), "base effective capacity is 1.0")
	_check(vitals.get_bar_value(BAR_STRESS) <= vitals.get_bar_capacity(BAR_STRESS), "bar value never exceeds capacity")


func _test_adjust_bar_value() -> void:
	var vitals: VitalsState = _new_state()

	_check(vitals.adjust_bar_value(BAR_DOPAMINE, 0.25), "positive delta accepted")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.25), "positive delta applied")
	_check(vitals.adjust_bar_value(BAR_DOPAMINE, 2.0), "large positive delta accepted and clamped")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 1.0), "positive overflow clamps to capacity")
	_check(vitals.adjust_bar_value(BAR_DOPAMINE, -5.0), "large negative delta accepted and clamped")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.0), "negative overflow clamps to 0.0")
	_check(_events.size() == 3, "adjust emits only for actual changes")


func _test_unknown_and_non_finite_inputs() -> void:
	var vitals: VitalsState = _new_state()
	vitals.set_bar_value(BAR_RUMINATION, 0.5)
	var events_before: int = _events.size()

	_check(is_equal_approx(vitals.get_bar_value(UNKNOWN_ID), 0.0), "unknown bar read returns 0.0")
	_check(is_equal_approx(vitals.get_bar_capacity(UNKNOWN_ID), 1.0), "unknown bar capacity returns neutral 1.0")
	_check(is_equal_approx(vitals.get_attribute_value(UNKNOWN_ID), 0.0), "unknown attribute read returns 0.0")
	_check(not vitals.set_bar_value(UNKNOWN_ID, 0.5), "unknown bar write is rejected")
	_check(not vitals.adjust_bar_value(UNKNOWN_ID, 0.1), "unknown bar delta is rejected")
	_check(not vitals.set_attribute_value(UNKNOWN_ID, 0.5), "unknown attribute write is rejected")
	_check(_events.size() == events_before, "unknown ids do not emit events")

	_check(not vitals.set_bar_value(BAR_STRESS, NAN), "NaN bar value is rejected")
	_check(not vitals.set_bar_value(BAR_STRESS, INF), "positive infinity bar value is rejected")
	_check(not vitals.set_bar_value(BAR_STRESS, -INF), "negative infinity bar value is rejected")
	_check(not vitals.adjust_bar_value(BAR_STRESS, NAN), "NaN bar delta is rejected")
	_check(not vitals.set_attribute_value(ATTRIBUTE_SAWING, NAN), "NaN attribute value is rejected")
	_check(not vitals.set_attribute_value(ATTRIBUTE_SAWING, INF), "infinite attribute value is rejected")
	_check(is_equal_approx(vitals.get_bar_value(BAR_STRESS), 0.0), "invalid inputs do not change bars")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_SAWING), 0.0), "invalid inputs do not change attributes")
	_check(_events.size() == events_before, "non-finite inputs do not emit events")


func _test_attributes() -> void:
	var vitals: VitalsState = _new_state()

	_check(vitals.set_attribute_value(ATTRIBUTE_VIBECODING, 0.7), "known attribute id accepted")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_VIBECODING), 0.7), "attribute value stored")
	_check(_events.size() == 1, "attribute mutation emits one event")
	_check(
		_events[0] == [
			CATEGORY_ATTRIBUTE,
			ATTRIBUTE_VIBECODING,
			0.7,
			EMPTY_NAME,
			UNUSED_VALUE,
			UNUSED_VALUE,
		],
		"attribute event carries canonical category, id, value, and sentinels"
	)

	_check(vitals.set_attribute_value(ATTRIBUTE_VIBECODING, 1.9), "attribute above range is accepted and clamped")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_VIBECODING), 1.0), "attribute clamps to 1.0")
	_check(vitals.set_attribute_value(ATTRIBUTE_SAWING, -1.0), "attribute below range is accepted and clamped")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_SAWING), 0.0), "attribute clamps to 0.0")
	_check(_events.size() == 2, "only actual attribute changes emit events")
	_check(is_equal_approx(vitals.get_bar_value(BAR_DOPAMINE), 0.0), "attributes are independent from bars")


func _test_reentrant_mutations_are_rejected() -> void:
	var vitals: VitalsState = _new_state()
	_reentrant_target = vitals
	_reentrant_results.clear()
	_observed_values_during_emission.clear()
	vitals.value_changed.connect(_on_reentrant_mutation_probe)

	_check(vitals.set_bar_value(BAR_DOPAMINE, 0.5), "outer mutation succeeds")
	_check(
		_observed_values_during_emission == [0.5],
		"listeners observe updated authoritative state during synchronous emission"
	)
	_check(_reentrant_results == [false, false, false], "nested bar set, bar adjust, and attribute set are rejected")
	_check(is_equal_approx(vitals.get_bar_value(BAR_STRESS), 0.0), "reentrant bar mutations do not alter state")
	_check(is_equal_approx(vitals.get_attribute_value(ATTRIBUTE_VIBECODING), 0.0), "reentrant attribute mutation does not alter state")
	_check(_events.size() == 1, "rejected reentrant mutations emit no additional events")
	_reentrant_target = null


func _on_reentrant_mutation_probe(
	_category: StringName,
	id: StringName,
	new_value: float,
	_affected_bar_id: StringName,
	_affected_bar_value: float,
	_affected_bar_capacity: float
) -> void:
	_observed_values_during_emission.append(_reentrant_target.get_bar_value(id))
	_reentrant_results.append(_reentrant_target.set_bar_value(BAR_STRESS, 0.7))
	_reentrant_results.append(_reentrant_target.adjust_bar_value(BAR_STRESS, 0.1))
	_reentrant_results.append(_reentrant_target.set_attribute_value(ATTRIBUTE_VIBECODING, 0.8))
	_check(is_equal_approx(_reentrant_target.get_bar_value(id), new_value), "getter reflects emitted value during callback")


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
