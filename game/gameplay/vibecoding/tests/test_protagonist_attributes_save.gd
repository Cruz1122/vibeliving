extends SceneTree
## Headless test for the protagonist attributes save section (#207, SAV-002).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/vibecoding/tests/test_protagonist_attributes_save.gd

const ProtagonistAttributesScript: GDScript = preload("res://game/gameplay/vibecoding/protagonist_attributes.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

const SECTION_ID: StringName = &"protagonist_attributes"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0


func _initialize() -> void:
	_test_round_trip_restores_counters_and_levels()
	_test_restore_is_idempotent()
	_test_malformed_sections_are_rejected()
	_test_round_trip_through_save_service()

	if _failures == 0:
		print("PASS test_protagonist_attributes_save")
	else:
		printerr("FAIL test_protagonist_attributes_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _played_attributes() -> ProtagonistAttributes:
	var attributes: ProtagonistAttributes = ProtagonistAttributesScript.new()
	for _delivery: int in 7:
		attributes.register_delivery()
	for _meeting: int in 11:
		attributes.register_meeting_won()
	return attributes


func _test_round_trip_restores_counters_and_levels() -> void:
	var saved: Dictionary = _played_attributes().to_save()
	var restored: ProtagonistAttributes = ProtagonistAttributesScript.new()

	_check(restored.from_save(saved), "a saved section is accepted")
	_check(restored.get_delivered_contracts() == 7, "the delivery count comes back")
	_check(restored.get_won_meetings() == 11, "the meeting count comes back")
	_check(restored.get_work_capacity_level() == 2, "the work capacity level follows the count")
	_check(restored.get_communication_level() == 3, "the communication level follows the count")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")


func _test_restore_is_idempotent() -> void:
	var saved: Dictionary = _played_attributes().to_save()
	var restored: ProtagonistAttributes = ProtagonistAttributesScript.new()

	restored.from_save(saved)
	restored.register_delivery()
	_check(restored.from_save(saved), "the same section loads twice")
	_check(restored.get_delivered_contracts() == 7, "a second load drops the delivery made after the first")


func _test_malformed_sections_are_rejected() -> void:
	var valid: Dictionary = _played_attributes().to_save()
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"missing won_meetings": {"delivered_contracts": 7},
		"extra key": _with(valid, "level", 2),
		"float counter": _with(valid, "delivered_contracts", 7.0),
		"string counter": _with(valid, "won_meetings", "11"),
		"negative counter": _with(valid, "won_meetings", -1),
	}
	for label: String in cases:
		var attributes: ProtagonistAttributes = ProtagonistAttributesScript.new()
		attributes.from_save(valid)
		_check(not attributes.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(attributes.to_save()) == var_to_bytes(valid), "%s changes nothing" % label)


func _test_round_trip_through_save_service() -> void:
	var save_path: String = "user://test_protagonist_attributes_save_%d.save" % OS.get_process_id()
	var original: ProtagonistAttributes = _played_attributes()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: ProtagonistAttributes = ProtagonistAttributesScript.new()
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same counters")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
