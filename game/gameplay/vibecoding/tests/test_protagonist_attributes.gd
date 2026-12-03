extends SceneTree
## Headless unit test for the protagonist attributes module (#161).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/vibecoding/tests/test_protagonist_attributes.gd

const ProtagonistAttributesScript: GDScript = preload("res://game/gameplay/vibecoding/protagonist_attributes.gd")

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_new_protagonist_starts_at_level_one()
	_test_five_deliveries_raise_work_capacity()
	_test_work_capacity_caps_at_level_five()
	_test_five_meetings_raise_communication()
	_test_communication_caps_at_level_three()
	_test_levels_are_read_from_config()
	_test_invalid_config_is_rejected()
	_test_instances_are_independent()

	if _failures == 0:
		print("PASS test_protagonist_attributes")
	else:
		printerr("FAIL test_protagonist_attributes: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_attributes() -> ProtagonistAttributes:
	return ProtagonistAttributesScript.new()


func _test_new_protagonist_starts_at_level_one() -> void:
	var attributes: ProtagonistAttributes = _new_attributes()

	_check(attributes.is_configured(), "the reference config is accepted")
	_check(attributes.get_work_capacity_level() == 1, "a new protagonist has work capacity level 1")
	_check(attributes.get_communication_level() == 1, "a new protagonist has communication level 1")
	_check(is_equal_approx(attributes.get_work_multiplier(), 1.0), "level 1 adds no work bonus")
	_check(is_equal_approx(attributes.get_phrase_bonus_seconds(), 0.0), "level 1 adds no phrase time")


func _test_five_deliveries_raise_work_capacity() -> void:
	var attributes: ProtagonistAttributes = _new_attributes()

	for delivery: int in range(4):
		attributes.register_delivery()
	_check(attributes.get_work_capacity_level() == 1, "four deliveries are still level 1")
	_check(is_equal_approx(attributes.get_work_multiplier(), 1.0), "four deliveries add no bonus")

	attributes.register_delivery()
	_check(attributes.get_work_capacity_level() == 2, "the fifth delivery raises work capacity to level 2")
	_check(is_equal_approx(attributes.get_work_multiplier(), 1.05), "each capacity level adds 5 percent")

	for delivery: int in range(5):
		attributes.register_delivery()
	_check(attributes.get_work_capacity_level() == 3, "ten deliveries raise work capacity to level 3")
	_check(is_equal_approx(attributes.get_work_multiplier(), 1.10), "level 3 adds 10 percent")


func _test_work_capacity_caps_at_level_five() -> void:
	var attributes: ProtagonistAttributes = _new_attributes()

	for delivery: int in range(40):
		attributes.register_delivery()

	_check(attributes.get_work_capacity_level() == 5, "work capacity stops at level 5")
	_check(is_equal_approx(attributes.get_work_multiplier(), 1.20), "level 5 adds 20 percent")


func _test_five_meetings_raise_communication() -> void:
	var attributes: ProtagonistAttributes = _new_attributes()

	for meeting: int in range(5):
		attributes.register_meeting_won()
	_check(attributes.get_communication_level() == 2, "the fifth won meeting raises communication to level 2")
	_check(is_equal_approx(attributes.get_phrase_bonus_seconds(), 0.5), "each communication level adds half a second per phrase")

	for meeting: int in range(5):
		attributes.register_meeting_won()
	_check(attributes.get_communication_level() == 3, "ten won meetings raise communication to level 3")
	_check(is_equal_approx(attributes.get_phrase_bonus_seconds(), 1.0), "level 3 adds one second per phrase")


func _test_communication_caps_at_level_three() -> void:
	var attributes: ProtagonistAttributes = _new_attributes()

	for meeting: int in range(30):
		attributes.register_meeting_won()

	_check(attributes.get_communication_level() == 3, "communication stops at level 3")
	_check(is_equal_approx(attributes.get_phrase_bonus_seconds(), 1.0), "level 3 stays at one second")


func _test_levels_are_read_from_config() -> void:
	var attributes: ProtagonistAttributes = ProtagonistAttributesScript.new({
		"work_capacity_levels": 4,
		"work_bonus_per_level": 0.1,
		"communication_levels": 2,
		"communication_bonus_seconds": 0.25,
		"deliveries_per_level": 3,
		"meetings_per_level": 2,
	})

	for delivery: int in range(3):
		attributes.register_delivery()
	_check(attributes.get_work_capacity_level() == 2, "the custom delivery threshold raises a level at 3")
	_check(is_equal_approx(attributes.get_work_multiplier(), 1.1), "the custom work bonus is read from config")

	for meeting: int in range(2):
		attributes.register_meeting_won()
	_check(attributes.get_communication_level() == 2, "the custom meeting threshold raises a level at 2")
	_check(is_equal_approx(attributes.get_phrase_bonus_seconds(), 0.25), "the custom phrase bonus is read from config")


func _test_invalid_config_is_rejected() -> void:
	_check(not ProtagonistAttributesScript.new({"deliveries_per_level": 0}).is_configured(), "a zero delivery threshold is rejected")
	_check(not ProtagonistAttributesScript.new({"meetings_per_level": 0}).is_configured(), "a zero meeting threshold is rejected")
	_check(not ProtagonistAttributesScript.new({"work_bonus_per_level": -0.05}).is_configured(), "a negative work bonus is rejected")
	_check(not ProtagonistAttributesScript.new({"communication_bonus_seconds": -0.5}).is_configured(), "a negative phrase bonus is rejected")
	_check(not ProtagonistAttributesScript.new({"work_capacity_levels": 0}).is_configured(), "zero capacity levels are rejected")
	_check(not ProtagonistAttributesScript.new({"communication_levels": 0}).is_configured(), "zero communication levels are rejected")


func _test_instances_are_independent() -> void:
	var first: ProtagonistAttributes = _new_attributes()
	var second: ProtagonistAttributes = _new_attributes()

	for delivery: int in range(5):
		first.register_delivery()

	_check(first.get_work_capacity_level() == 2, "the first protagonist keeps its level")
	_check(second.get_work_capacity_level() == 1, "the second protagonist is unaffected")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
