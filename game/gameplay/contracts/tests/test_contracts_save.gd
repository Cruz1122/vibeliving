extends SceneTree
## Headless test for the contract lifecycle and client esteem save sections
## (#207, SAV-002, SAV-010).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/contracts/tests/test_contracts_save.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const ClientRelationsScript: GDScript = preload("res://game/gameplay/contracts/client_relations.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

const CLIENT_A: StringName = &"client_a"
const CLIENT_B: StringName = &"client_b"
## One contract per reachable status, cancelled both before and after acceptance.
const OFFER_ID: StringName = &"c_offer"
const ACTIVE_ID: StringName = &"c_active"
const READY_ID: StringName = &"c_ready"
const LATE_ID: StringName = &"c_late"
const DELIVERED_ID: StringName = &"c_delivered"
const LOST_ID: StringName = &"c_lost"
const CANCELLED_OFFER_ID: StringName = &"c_cancelled_offer"
const CANCELLED_ACTIVE_ID: StringName = &"c_cancelled_active"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _emissions: int = 0


func _initialize() -> void:
	_test_every_status_round_trips()
	_test_a_negotiation_that_ended_round_trips()
	_test_a_v1_0_0_record_without_a_deadline_hour_loads()
	_test_restored_contracts_never_pay_twice()
	_test_contracts_restore_is_idempotent_and_detached()
	_test_malformed_contract_sections_are_rejected()
	_test_esteem_round_trips_without_signals()
	_test_malformed_esteem_sections_are_rejected()
	_test_round_trip_through_save_service()

	if _failures == 0:
		print("PASS test_contracts_save")
	else:
		printerr("FAIL test_contracts_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _definition(id: StringName, client_id: StringName, deadline_days: int = 3) -> Dictionary:
	return {
		"id": id,
		"client_id": client_id,
		"work_required": 1.0,
		"agreed_price": 300,
		"deadline_days": deadline_days,
		"quality_expected": 70.0,
	}


## A game with one contract in every status. Work arrives in float steps, the
## way vibecoding hits add it.
func _played_contracts(economy: EconomyState) -> ContractsState:
	var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3})
	var ids: Array[StringName] = [
		OFFER_ID, ACTIVE_ID, READY_ID, DELIVERED_ID, LOST_ID, CANCELLED_OFFER_ID, CANCELLED_ACTIVE_ID,
	]
	for index: int in ids.size():
		contracts.add_offer(_definition(ids[index], CLIENT_A if index % 2 == 0 else CLIENT_B))
	contracts.add_offer(_definition(LATE_ID, CLIENT_B, 2))
	for id: StringName in [ACTIVE_ID, READY_ID, DELIVERED_ID, LOST_ID, CANCELLED_ACTIVE_ID]:
		contracts.accept(id, 1)
	contracts.accept(LATE_ID, 0)
	contracts.add_work(ACTIVE_ID, 0.45)
	contracts.apply_quality_delta(ACTIVE_ID, -12.5)
	for _hit: int in 12:
		contracts.add_work(READY_ID, 0.1)
		contracts.add_work(DELIVERED_ID, 0.1)
	contracts.deliver(DELIVERED_ID, economy)
	contracts.mark_lost(LOST_ID)
	contracts.cancel(CANCELLED_OFFER_ID)
	contracts.cancel(CANCELLED_ACTIVE_ID)
	contracts.advance_day(3)
	return contracts


func _watched_contracts() -> ContractsState:
	_emissions = 0
	var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3})
	contracts.contract_status_changed.connect(_count_emission.unbind(2))
	contracts.work_added.connect(_count_emission.unbind(3))
	contracts.quality_changed.connect(_count_emission.unbind(2))
	contracts.meeting_requested.connect(_count_emission.unbind(1))
	contracts.delivered.connect(_count_emission.unbind(2))
	contracts.get_clients().esteem_changed.connect(_count_emission.unbind(2))
	return contracts


func _count_emission() -> void:
	_emissions += 1


func _test_every_status_round_trips() -> void:
	var original: ContractsState = _played_contracts(EconomyStateScript.new())
	var expected: Dictionary[StringName, StringName] = {
		OFFER_ID: &"offer", ACTIVE_ID: &"active", READY_ID: &"ready", LATE_ID: &"late",
		DELIVERED_ID: &"delivered", LOST_ID: &"lost",
		CANCELLED_OFFER_ID: &"cancelled", CANCELLED_ACTIVE_ID: &"cancelled",
	}
	for id: StringName in expected:
		_check(original.get_status(id) == expected[id], "the fixture holds %s as %s" % [id, expected[id]])
	var saved: Dictionary = original.to_save()
	var restored: ContractsState = _watched_contracts()

	_check(restored.from_save(saved), "a section with every status is accepted")
	for id: StringName in expected:
		_check(restored.get_status(id) == expected[id], "%s comes back %s" % [id, expected[id]])
	_check(restored.get_work_done(ACTIVE_ID) == 0.45, "work in progress comes back")
	_check(restored.get_quality(ACTIVE_ID) == 87.5, "quality comes back")
	_check(restored.get_deadline_day(LATE_ID) == 2, "the deadline comes back")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(_emissions == 0, "restoring emits no contract or esteem signal")


## A negotiation has an accepted day and no deadline. Cancelling it or losing it
## at the meeting must leave a record the loader still accepts, or the whole
## contracts section is rejected on the next load.
func _test_a_negotiation_that_ended_round_trips() -> void:
	for ending: StringName in [&"cancelled", &"lost"]:
		var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3})
		contracts.add_offer(_definition(ACTIVE_ID, CLIENT_A))
		contracts.add_offer(_definition(READY_ID, CLIENT_B))
		contracts.schedule_offer(ACTIVE_ID, 2)
		contracts.schedule_offer(READY_ID, 2)
		var ended: bool = contracts.cancel(ACTIVE_ID) if ending == &"cancelled" else contracts.mark_lost(ACTIVE_ID)
		_check(ended, "a negotiation is %s" % ending)
		_check(contracts.get_status(ACTIVE_ID) == ending, "its status is %s" % ending)
		var saved: Dictionary = contracts.to_save()
		var restored: ContractsState = _watched_contracts()
		_check(restored.from_save(saved), "a section holding a %s negotiation loads" % ending)
		_check(restored.get_status(ACTIVE_ID) == ending, "the %s negotiation comes back %s" % [ending, ending])
		_check(restored.get_status(READY_ID) == &"negotiation", "a pending negotiation next to it comes back")
		_check(restored.to_save() == saved, "the restored section equals the saved one")
		_check(restored.get_deadline_hour(ACTIVE_ID) == -1 and restored.get_deadline_day(ACTIVE_ID) == -1,
			"an ended negotiation has no deadline day or hour")
		if ending == &"cancelled":
			_check(restored.get_accepted_day(ACTIVE_ID) == -1, "a cancelled negotiation is no longer accepted")
## v1.0.0 saved deadlines by day only. Such a record loads and its deadline hour
## is the end of that workday (04:00), which is what the day-granular deadline
## meant, so a loaded game behaves as it did before.
func _test_a_v1_0_0_record_without_a_deadline_hour_loads() -> void:
	var current: Dictionary = _played_contracts(EconomyStateScript.new()).to_save()
	var legacy: Dictionary = current.duplicate(true)
	for id: StringName in legacy["contracts"]:
		_check(legacy["contracts"][id].has("deadline_hour"), "%s saves its deadline hour" % id)
		legacy["contracts"][id].erase("deadline_hour")
	var restored: ContractsState = _watched_contracts()
	_check(restored.from_save(legacy), "a section whose records have no deadline_hour loads")
	_check(restored.get_deadline_hour(LATE_ID) == 44, "a day-2 deadline becomes 04:00 of day 2 (hour 44)")
	_check(restored.get_deadline_hour(OFFER_ID) == -1, "an offer without a deadline keeps none")
	_check(restored.get_deadline_day(ACTIVE_ID) == original_deadline_day(current, ACTIVE_ID), "the deadline day is unchanged")
	_check(restored.to_save() == current, "the migrated section equals the current one")
	var tampered: Dictionary = current.duplicate(true)
	tampered["contracts"][ACTIVE_ID]["deadline_hour"] = 5
	_check(not _watched_contracts().from_save(tampered), "a deadline hour that disagrees with its day is rejected")
	var float_hour: Dictionary = current.duplicate(true)
	float_hour["contracts"][ACTIVE_ID]["deadline_hour"] = 68.0
	_check(not _watched_contracts().from_save(float_hour), "a float deadline hour is rejected")


func original_deadline_day(section: Dictionary, id: StringName) -> int:
	return int(section["contracts"][id]["deadline_day"])


func _test_restored_contracts_never_pay_twice() -> void:
	var economy: EconomyState = EconomyStateScript.new()
	var original: ContractsState = _played_contracts(economy)
	var restored_economy: EconomyState = EconomyStateScript.new()
	restored_economy.from_save(economy.to_save())
	var restored: ContractsState = ContractsStateScript.new()
	restored.from_save(original.to_save())
	var balance: int = restored_economy.get_balance()

	_check(not restored.deliver(DELIVERED_ID, restored_economy), "a delivered contract is not delivered again")
	_check(restored_economy.get_balance() == balance, "the restored economy is not paid again")
	_check(restored.deliver(READY_ID, restored_economy), "a ready contract still delivers after a load")
	_check(restored_economy.get_balance() == balance + 300, "and pays its price once")


func _test_contracts_restore_is_idempotent_and_detached() -> void:
	var saved: Dictionary = _played_contracts(EconomyStateScript.new()).to_save()
	var bytes: PackedByteArray = var_to_bytes(saved)
	var restored: ContractsState = ContractsStateScript.new()

	restored.from_save(saved)
	restored.add_work(ACTIVE_ID, 0.2)
	restored.cancel(OFFER_ID)
	_check(var_to_bytes(saved) == bytes, "the state keeps no reference to the loaded section")
	_check(restored.from_save(saved), "the same section loads twice")
	_check(var_to_bytes(restored.to_save()) == bytes, "a second load gives the same contracts")


func _test_malformed_contract_sections_are_rejected() -> void:
	var valid: Dictionary = _played_contracts(EconomyStateScript.new()).to_save()
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"extra key": _with(valid, "offers", {}),
		"contracts as an array": {"contracts": []},
		"String contract id": _with_record(valid, ACTIVE_ID, "id", "c_active", "c_active"),
		"record missing a field": _without_field(valid, ACTIVE_ID, "quality"),
		"record with an extra field": _with_record(valid, ACTIVE_ID, "notes", ""),
		"float price": _with_record(valid, ACTIVE_ID, "agreed_price", 300.0),
		"String status": _with_record(valid, ACTIVE_ID, "status", "active"),
		"NaN quality": _with_record(valid, ACTIVE_ID, "quality", NAN),
		"quality above 100": _with_record(valid, ACTIVE_ID, "quality", 120.0),
		"esteem below 0": _with_record(valid, ACTIVE_ID, "client_esteem", -1.0),
		"id that differs from its key": _with_record(valid, ACTIVE_ID, "id", &"c_other"),
		"empty client": _with_record(valid, ACTIVE_ID, "client_id", &""),
		"no work required": _with_record(valid, ACTIVE_ID, "work_required", 0.0),
		"negative work done": _with_record(valid, ACTIVE_ID, "work_done", -0.1),
		"no deadline days": _with_record(valid, ACTIVE_ID, "deadline_days", 0),
		"unknown status": _with_record(valid, ACTIVE_ID, "status", &"paused"),
		"active but never accepted": _with_days(valid, ACTIVE_ID, -1, -1),
		"offer already accepted": _with_days(valid, OFFER_ID, 1, 4),
		"deadline that does not follow the acceptance": _with_days(valid, ACTIVE_ID, 1, 9),
	}
	for label: String in cases:
		var contracts: ContractsState = _watched_contracts()
		contracts.from_save(valid)
		var before: PackedByteArray = var_to_bytes(contracts.to_save())
		_check(not contracts.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(contracts.to_save()) == before, "%s changes nothing" % label)
		_check(_emissions == 0, "%s emits nothing" % label)


func _test_esteem_round_trips_without_signals() -> void:
	var original: ClientRelations = ClientRelationsScript.new()
	original.register_client(CLIENT_A)
	original.adjust_esteem(CLIENT_A, -38.5)
	original.register_client(CLIENT_B, 91.25)
	var saved: Dictionary = original.to_save()
	var restored: ClientRelations = ClientRelationsScript.new()
	restored.register_client(&"client_from_another_game", 10.0)
	var emissions: Array[int] = [0]
	restored.esteem_changed.connect(func(_id: StringName, _esteem: float) -> void: emissions[0] += 1)

	_check(restored.from_save(saved), "a saved esteem section is accepted")
	_check(restored.get_esteem(CLIENT_A) == 11.5, "a client's esteem comes back")
	_check(not restored.can_offer(CLIENT_A), "a client below the offer threshold still offers nothing")
	_check(not restored.has_client(&"client_from_another_game"), "clients not in the save are dropped")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(emissions[0] == 0, "restoring emits no esteem_changed")
	restored.adjust_esteem(CLIENT_B, 1.0)
	_check(restored.from_save(saved) and restored.get_esteem(CLIENT_B) == 91.25, "a second load gives the same esteem")


func _test_malformed_esteem_sections_are_rejected() -> void:
	var valid: Dictionary = {"esteem": {CLIENT_A: 40.0}}
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"extra key": {"esteem": {}, "reputation": 50.0},
		"esteem as an array": {"esteem": [40.0]},
		"String client id": {"esteem": {"client_a": 40.0}},
		"empty client id": {"esteem": {&"": 40.0}},
		"int esteem": {"esteem": {CLIENT_A: 40}},
		"esteem above 100": {"esteem": {CLIENT_A: 100.5}},
		"NaN esteem": {"esteem": {CLIENT_A: NAN}},
	}
	for label: String in cases:
		var clients: ClientRelations = ClientRelationsScript.new()
		clients.from_save(valid)
		_check(not clients.from_save(cases[label]), "esteem %s is rejected" % label)
		_check(clients.get_esteem(CLIENT_A) == 40.0 and clients.get_client_ids().size() == 1, "esteem %s changes nothing" % label)


## Registers the sections the way the integration does: the contracts, the
## esteem registry those contracts use, and the economy their deliveries pay.
func _register(service: SaveService, contracts: ContractsState, economy: EconomyState) -> void:
	service.register_provider(&"economy", economy)
	service.register_provider(&"contracts", contracts)
	service.register_provider(&"client_esteem", contracts.get_clients())


func _test_round_trip_through_save_service() -> void:
	var save_path: String = "user://test_contracts_save_%d.save" % OS.get_process_id()
	var economy: EconomyState = EconomyStateScript.new()
	var original: ContractsState = _played_contracts(economy)
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	_register(writer, original, economy)
	_check(writer.save_now() == OK, "the real service saves contracts, esteem and money together")
	writer.free()

	var restored_economy: EconomyState = EconomyStateScript.new()
	var restored: ContractsState = _watched_contracts()
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	_register(reader, restored, restored_economy)
	_check(reader.load_game() == OK, "the real service loads the three sections")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same contracts")
	_check(
		var_to_bytes(restored.get_clients().to_save()) == var_to_bytes(original.get_clients().to_save()),
		"the file restores the same esteem"
	)
	_check(
		restored.get_client_esteem(DELIVERED_ID) == original.get_client_esteem(DELIVERED_ID),
		"restored contracts read the restored esteem"
	)
	_check(restored_economy.get_balance() == economy.get_balance(), "the file restores the paid balance")
	_check(_emissions == 0, "loading the file emits no contract or esteem signal")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


## Copy of a contracts section, made untyped so it can hold ill-typed values,
## with one field of one record replaced, optionally under another key.
static func _with_record(
	source: Dictionary, contract_id: StringName, field: String, value: Variant, new_key: Variant = null
) -> Dictionary:
	var contracts: Dictionary = {}
	contracts.merge(source["contracts"].duplicate(true))
	var record: Dictionary = contracts[contract_id]
	record[field] = value
	if new_key != null:
		contracts.erase(contract_id)
		contracts[new_key] = record
	return {"contracts": contracts}


static func _without_field(source: Dictionary, contract_id: StringName, field: String) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy["contracts"][contract_id].erase(field)
	return copy


static func _with_days(source: Dictionary, contract_id: StringName, accepted_day: int, deadline_day: int) -> Dictionary:
	return _with_record(_with_record(source, contract_id, "accepted_day", accepted_day), contract_id, "deadline_day", deadline_day)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
