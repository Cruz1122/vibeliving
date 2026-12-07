extends SceneTree
## Headless test for the scope change save section (#163, #207, SAV-010).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/contracts/tests/test_scope_changes_save.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const ScopeChangesScript: GDScript = preload("res://game/gameplay/contracts/scope_changes.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

const SECTION_ID: StringName = &"scope_changes"
const PROJECT_A: StringName = &"project_a"
const PROJECT_B: StringName = &"project_b"
const PROJECT_C: StringName = &"project_c"
const CLIENT: StringName = &"client_a"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _emissions: int = 0


func _initialize() -> void:
	_test_round_trip_restores_every_request()
	_test_restored_projects_never_get_a_second_request()
	_test_malformed_sections_are_rejected()
	_test_round_trip_through_save_service()

	if _failures == 0:
		print("PASS test_scope_changes_save")
	else:
		printerr("FAIL test_scope_changes_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_round_trip_restores_every_request() -> void:
	var contracts: ContractsState = _new_contracts()
	var original: ScopeChanges = _played_changes(contracts)
	var saved: Dictionary = original.to_save()
	var work_a: float = contracts.get_work_required(PROJECT_A)
	var restored: ScopeChanges = _watched_changes(contracts)

	_check(restored.from_save(saved), "a saved section is accepted")
	var requests: Array[ScopeChanges.ScopeChangeRequest] = restored.get_requests()
	_check(requests.size() == 2, "both requests come back in arrival order")
	_check(requests[0].get_state() == ScopeChanges.STATE_ACCEPTED, "the accepted request stays accepted")
	_check(requests[1].get_state() == ScopeChanges.STATE_PENDING, "a request saved during its negotiation comes back pending")
	_check(is_equal_approx(contracts.get_work_required(PROJECT_A), work_a), "loading does not apply the answer again")
	_check(_emissions == 0, "restoring emits nothing")
	var reloaded: ScopeChanges = _watched_changes(contracts)
	reloaded.from_save(restored.to_save())
	_check(var_to_bytes(reloaded.to_save()) == var_to_bytes(restored.to_save()), "a restored section reloads byte-identical")


func _test_restored_projects_never_get_a_second_request() -> void:
	var contracts: ContractsState = _new_contracts()
	var saved: Dictionary = _played_changes(contracts).to_save()
	var restored: ScopeChanges = _watched_changes(contracts)
	restored.from_save(saved)

	_check(restored.has_request_for(PROJECT_A) and restored.has_request_for(PROJECT_B), "both projects used their request")
	_add_active(contracts, PROJECT_C)
	var created: Array[ScopeChanges.ScopeChangeRequest] = restored.roll_day(5, true)
	_check(created.size() == 1 and created[0].get_contract_id() == PROJECT_C, "only the new project receives a request")
	_check(created.size() == 1 and restored.get_request(created[0].get_id()) == created[0], "the new request id does not collide")
	_check(restored.get_requests().size() == 3, "the saved requests are kept")
	_check(restored.reject(restored.get_requests()[1].get_id()), "the restored pending request can still be answered")


func _test_malformed_sections_are_rejected() -> void:
	var contracts: ContractsState = _new_contracts()
	var valid: Dictionary = _played_changes(contracts).to_save()
	var first: Dictionary = valid["requests"][0]
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"extra key": _with(valid, "count", 2),
		"requests as a dictionary": _with(valid, "requests", {}),
		"unknown state": _with_request(valid, 0, "state", &"cancelled"),
		"day zero": _with_request(valid, 0, "day", 0),
		"empty project": _with_request(valid, 0, "contract_id", &""),
		"String id": _with_request(valid, 0, "id", "scope_4_1"),
		"repeated id": _with_request(valid, 1, "id", first["id"]),
		"second request for a project": _with_request(valid, 1, "contract_id", first["contract_id"]),
	}
	for label: String in cases:
		var changes: ScopeChanges = _watched_changes(contracts)
		changes.from_save(valid)
		var before: PackedByteArray = var_to_bytes(changes.to_save())
		_check(not changes.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(changes.to_save()) == before, "%s changes nothing" % label)
		_check(_emissions == 0, "%s emits nothing" % label)


func _test_round_trip_through_save_service() -> void:
	var contracts: ContractsState = _new_contracts()
	var original: ScopeChanges = _played_changes(contracts)
	var expected: Dictionary = _with_request(original.to_save(), 1, "state", ScopeChanges.STATE_PENDING)
	var save_path: String = "user://test_scope_changes_save_%d.save" % OS.get_process_id()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: ScopeChanges = _watched_changes(contracts)
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(expected), "the file restores the same requests")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


# --- Fixtures ---


## Day 4: project A accepted its request and project B is negotiating.
func _played_changes(contracts: ContractsState) -> ScopeChanges:
	var changes: ScopeChanges = ScopeChangesScript.new(contracts, {}, _always_roll)
	var created: Array[ScopeChanges.ScopeChangeRequest] = changes.roll_day(4, true)
	_check(created.size() == 2, "setup: both projects receive a request")
	if created.size() == 2:
		_check(changes.accept(created[0].get_id()), "setup: the first request is accepted")
		_check(changes.begin_negotiation(created[1].get_id()), "setup: the second request is negotiating")
	return changes


func _watched_changes(contracts: ContractsState) -> ScopeChanges:
	_emissions = 0
	var changes: ScopeChanges = ScopeChangesScript.new(contracts, {}, _always_roll)
	changes.scope_change_requested.connect(
		func(_id: StringName, _contract: StringName, _work: int, _price: int, _esteem: int) -> void: _emissions += 1
	)
	changes.request_answered.connect(func(_id: StringName, _state: StringName) -> void: _emissions += 1)
	changes.negotiation_requested.connect(func(_id: StringName, _contract: StringName) -> void: _emissions += 1)
	return changes


func _new_contracts() -> ContractsState:
	var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3, "starting_quality": 80.0})
	_add_active(contracts, PROJECT_A)
	_add_active(contracts, PROJECT_B)
	return contracts


## An active project at half its work, inside the 30-80 % window.
func _add_active(contracts: ContractsState, contract_id: StringName) -> void:
	contracts.add_offer({
		"id": contract_id,
		"client_id": CLIENT,
		"work_required": 100.0,
		"agreed_price": 1000,
		"deadline_days": 5,
		"quality_expected": 80.0,
	})
	contracts.accept(contract_id, 1)
	contracts.add_work(contract_id, 50.0)


func _always_roll(_chance: float) -> bool:
	return true


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


static func _with_request(source: Dictionary, index: int, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy["requests"][index][key] = value
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
