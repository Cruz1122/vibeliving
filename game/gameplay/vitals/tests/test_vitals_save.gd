extends SceneTree
## Headless test for the well-being save section (#207, SAV-002).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/vitals/tests/test_vitals_save.gd

const VitalsStateScript: GDScript = preload("res://game/gameplay/vitals/vitals_state.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

const SECTION_ID: StringName = &"vitals"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _emissions: int = 0
var _reentrant_target: VitalsState
var _reentrant_save: Dictionary = {}
var _reentrant_results: Array[bool] = []


func _initialize() -> void:
	_test_round_trip_restores_every_value()
	_test_restore_keeps_a_reduced_capacity()
	_test_restore_is_idempotent_and_detached()
	_test_malformed_sections_are_rejected()
	_test_restore_during_value_changed_is_rejected()
	_test_round_trip_through_save_service()

	if _failures == 0:
		print("PASS test_vitals_save")
	else:
		printerr("FAIL test_vitals_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _played_vitals() -> VitalsState:
	var vitals: VitalsState = VitalsStateScript.new()
	vitals.set_bar_value(&"dopamine", 1.0 / 3.0)
	vitals.set_bar_value(&"sleep", 0.1)
	vitals.set_bar_value(&"stress", 0.75)
	vitals.set_attribute_value(&"vibecoding", 0.4)
	vitals.set_attribute_value(&"stamina", 0.9)
	return vitals


func _watched_vitals() -> VitalsState:
	_emissions = 0
	var vitals: VitalsState = VitalsStateScript.new()
	vitals.value_changed.connect(
		func(_c: StringName, _i: StringName, _v: float, _b: StringName, _bv: float, _bc: float) -> void:
			_emissions += 1
	)
	return vitals


func _test_round_trip_restores_every_value() -> void:
	var saved: Dictionary = _played_vitals().to_save()
	var restored: VitalsState = _watched_vitals()

	_check(restored.from_save(saved), "a saved section is accepted")
	_check(restored.get_bar_value(&"dopamine") == 1.0 / 3.0, "a bar keeps every digit")
	_check(restored.get_bar_value(&"stress") == 0.75, "the stress bar comes back")
	_check(restored.get_attribute_value(&"stamina") == 0.9, "an attribute comes back")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(_emissions == 0, "restoring emits no value_changed")


func _test_restore_keeps_a_reduced_capacity() -> void:
	var saved: Dictionary = _played_vitals().to_save()
	saved["capacities"][&"sleep"] = 0.5
	saved["bars"][&"sleep"] = 0.4
	var restored: VitalsState = VitalsStateScript.new()

	_check(restored.from_save(saved), "a bar under a reduced capacity is accepted")
	_check(restored.get_bar_capacity(&"sleep") == 0.5, "the reduced capacity comes back")
	restored.set_bar_value(&"sleep", 0.9)
	_check(restored.get_bar_value(&"sleep") == 0.5, "the restored capacity still clamps the bar")


func _test_restore_is_idempotent_and_detached() -> void:
	var saved: Dictionary = _played_vitals().to_save()
	var bytes: PackedByteArray = var_to_bytes(saved)
	var restored: VitalsState = VitalsStateScript.new()

	restored.from_save(saved)
	restored.set_bar_value(&"stress", 0.0)
	_check(var_to_bytes(saved) == bytes, "the state keeps no reference to the loaded section")
	_check(restored.from_save(saved), "the same section loads twice")
	_check(var_to_bytes(restored.to_save()) == bytes, "a second load gives the same state")


func _test_malformed_sections_are_rejected() -> void:
	var valid: Dictionary = _played_vitals().to_save()
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"missing attributes": _without(valid, "attributes"),
		"extra key": _with(valid, "vices", {}),
		"bars as an array": _with(valid, "bars", [0.1, 0.2, 0.3, 0.4]),
		"missing bar": _without_nested(valid, "bars", &"rumination"),
		"unknown bar": _with_entry(valid, "bars", &"hunger", 0.5),
		"int bar value": _with_entry(valid, "bars", &"sleep", 1),
		"bar above 1": _with_entry(valid, "bars", &"sleep", 1.5),
		"negative attribute": _with_entry(valid, "attributes", &"sawing", -0.1),
		"NaN capacity": _with_entry(valid, "capacities", &"stress", NAN),
		"bar above its capacity": _with_entry(_with_entry(valid, "capacities", &"stress", 0.5), "bars", &"stress", 0.75),
	}
	for label: String in cases:
		var vitals: VitalsState = _watched_vitals()
		vitals.from_save(valid)
		var before: PackedByteArray = var_to_bytes(vitals.to_save())
		_check(not vitals.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(vitals.to_save()) == before, "%s changes nothing" % label)
		_check(_emissions == 0, "%s emits nothing" % label)


func _test_restore_during_value_changed_is_rejected() -> void:
	_reentrant_save = _played_vitals().to_save()
	_reentrant_target = VitalsStateScript.new()
	_reentrant_results.clear()
	_reentrant_target.value_changed.connect(_restore_reentrantly)
	_reentrant_target.set_bar_value(&"rumination", 0.2)
	_check(
		_reentrant_results.size() == 1 and not _reentrant_results[0],
		"a restore from inside value_changed is refused"
	)
	_check(_reentrant_target.get_bar_value(&"stress") == 0.0, "the refused restore changed nothing")
	_reentrant_target = null


func _restore_reentrantly(
	_category: StringName,
	_id: StringName,
	_new_value: float,
	_affected_bar_id: StringName,
	_affected_bar_value: float,
	_affected_bar_capacity: float
) -> void:
	_reentrant_results.append(_reentrant_target.from_save(_reentrant_save))


func _test_round_trip_through_save_service() -> void:
	var save_path: String = "user://test_vitals_save_%d.save" % OS.get_process_id()
	var original: VitalsState = _played_vitals()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: VitalsState = _watched_vitals()
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same bars")
	_check(_emissions == 0, "loading the file emits no value_changed")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


## Copy of [param source] whose [param key] map, made untyped so it can hold an
## ill-typed value, has [param entry] set to [param value].
static func _with_entry(source: Dictionary, key: String, entry: Variant, value: Variant) -> Dictionary:
	var values: Dictionary = {}
	values.merge(source[key])
	values[entry] = value
	return _with(source, key, values)


static func _without(source: Dictionary, key: String) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy.erase(key)
	return copy


static func _without_nested(source: Dictionary, key: String, nested_key: StringName) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key].erase(nested_key)
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
