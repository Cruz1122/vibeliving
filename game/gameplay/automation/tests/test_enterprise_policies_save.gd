extends SceneTree
## Headless test for the Enterprise policies save section (#124, #207).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/automation/tests/test_enterprise_policies_save.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const EnterprisePoliciesScript: GDScript = preload("res://game/gameplay/automation/enterprise_policies.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

const SECTION_ID: StringName = &"policies"
const MIN_PROFIT: StringName = EnterprisePolicies.POLICY_MIN_PROFIT
const MAX_DIFFICULTY: StringName = EnterprisePolicies.POLICY_MAX_DIFFICULTY

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _emissions: int = 0


func _initialize() -> void:
	_test_round_trip_restores_every_policy()
	_test_malformed_sections_are_rejected()
	_test_round_trip_through_save_service()

	if _failures == 0:
		print("PASS test_enterprise_policies_save")
	else:
		printerr("FAIL test_enterprise_policies_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_round_trip_restores_every_policy() -> void:
	var original: EnterprisePolicies = _played_policies()
	var saved: Dictionary = original.to_save()
	var restored: EnterprisePolicies = _watched_policies()

	_check(restored.from_save(saved), "a saved section is accepted")
	_check(restored.get_policies() == original.get_policies(), "every value, toggle and range comes back")
	_check(restored.is_policy_enabled(MIN_PROFIT), "the minimum profit stays enabled")
	_check(restored.get_policy(MAX_DIFFICULTY)["value"] == 3, "the maximum difficulty keeps its value while disabled")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(_emissions == 0, "restoring emits no policy_changed")


func _test_malformed_sections_are_rejected() -> void:
	var valid: Dictionary = _played_policies().to_save()
	var missing: Dictionary = valid.duplicate(true)
	missing["policies"].erase(MAX_DIFFICULTY)
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"extra key": _with(valid, "log", []),
		"missing policy": missing,
		"value over the range": _with_policy(valid, MIN_PROFIT, "value", 20500),
		"value under the range": _with_policy(valid, MAX_DIFFICULTY, "value", 0),
		"float value": _with_policy(valid, MIN_PROFIT, "value", 500.0),
		"int toggle": _with_policy(valid, MIN_PROFIT, "enabled", 1),
	}
	for label: String in cases:
		var policies: EnterprisePolicies = _watched_policies()
		policies.from_save(valid)
		var before: PackedByteArray = var_to_bytes(policies.to_save())
		_check(not policies.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(policies.to_save()) == before, "%s changes nothing" % label)
		_check(_emissions == 0, "%s emits nothing" % label)


func _test_round_trip_through_save_service() -> void:
	var original: EnterprisePolicies = _played_policies()
	var save_path: String = "user://test_enterprise_policies_save_%d.save" % OS.get_process_id()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: EnterprisePolicies = _watched_policies()
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same policies")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


# --- Fixtures ---


## Saving reads no collaborator, so the policies run without a company.
func _played_policies() -> EnterprisePolicies:
	var policies: EnterprisePolicies = EnterprisePoliciesScript.new(null, ContractsStateScript.new(), _never_error)
	_check(policies.set_policy(MIN_PROFIT, 1500, true), "setup: the minimum profit is enabled")
	_check(policies.set_policy(MAX_DIFFICULTY, 3, false), "setup: the maximum difficulty is set but disabled")
	return policies


func _watched_policies() -> EnterprisePolicies:
	_emissions = 0
	var policies: EnterprisePolicies = EnterprisePoliciesScript.new(null, ContractsStateScript.new(), _never_error)
	policies.policy_changed.connect(func(_id: StringName, _value: int, _enabled: bool) -> void: _emissions += 1)
	return policies


func _never_error(_chance: float) -> bool:
	return false


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


static func _with_policy(source: Dictionary, policy_id: StringName, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy["policies"][policy_id][key] = value
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
