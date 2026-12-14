extends SceneTree
## Headless test for the economy save section (#207, SAV-002, SAV-010).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/economy/tests/test_economy_save.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")
## The day 3 autosave of VibeLiving 1.0.0: its economy section has no day.
const GAME_FIXTURE_PATH: String = "res://game/core/save/tests/fixtures/game_v1_0_0.save"

const SECTION_ID: StringName = &"economy"
const ID_DELIVERY: StringName = &"contract_delivery:intro"
const ID_PURCHASE: StringName = &"shop_food_1"
const ID_RENT: StringName = &"rent:day3"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _emissions: int = 0


func _initialize() -> void:
	_test_round_trip_restores_balance_and_applied_ids()
	_test_restored_account_never_repeats_a_movement()
	_test_restore_is_idempotent_and_detached()
	_test_malformed_sections_are_rejected()
	_test_round_trip_through_save_service()
	_test_round_trip_keeps_yesterday()
	_test_v1_0_0_section_loads_as_today()

	if _failures == 0:
		print("PASS test_economy_save")
	else:
		printerr("FAIL test_economy_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _played_account() -> EconomyState:
	var economy: EconomyState = EconomyStateScript.new()
	economy.credit(500, ID_DELIVERY)
	economy.try_purchase(30, ID_PURCHASE)
	economy.charge_obligation(200, ID_RENT)
	return economy


func _watched_account() -> EconomyState:
	_emissions = 0
	var economy: EconomyState = EconomyStateScript.new()
	economy.balance_changed.connect(func(_balance: int) -> void: _emissions += 1)
	return economy


func _test_round_trip_restores_balance_and_applied_ids() -> void:
	var original: EconomyState = _played_account()
	var saved: Dictionary = original.to_save()
	var restored: EconomyState = _watched_account()

	_check(restored.from_save(saved), "a saved section is accepted")
	_check(restored.get_balance() == 190, "the balance comes back: -80 + 500 - 30 - 200")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(_emissions == 0, "restoring emits no balance_changed")


func _test_restored_account_never_repeats_a_movement() -> void:
	var restored: EconomyState = EconomyStateScript.new()
	restored.from_save(_played_account().to_save())

	_check(not restored.credit(500, ID_DELIVERY), "a delivery already paid is not paid again")
	_check(not restored.charge_obligation(200, ID_RENT), "rent already charged is not charged again")
	_check(not restored.try_purchase(30, ID_PURCHASE), "a purchase already made is not made again")
	_check(restored.get_balance() == 190, "replaying the saved day leaves the balance alone")
	_check(restored.charge_obligation(200, &"rent:day4"), "a new obligation still charges")


func _test_restore_is_idempotent_and_detached() -> void:
	var saved: Dictionary = _played_account().to_save()
	var bytes: PackedByteArray = var_to_bytes(saved)
	var restored: EconomyState = EconomyStateScript.new()

	restored.from_save(saved)
	restored.credit(10, &"after_load")
	_check(var_to_bytes(saved) == bytes, "the account keeps no reference to the loaded section")
	_check(restored.from_save(saved), "the same section loads twice")
	_check(var_to_bytes(restored.to_save()) == bytes, "a second load gives the same state")
	_check(restored.credit(10, &"after_load"), "the second load dropped the movement made after the first")


func _test_malformed_sections_are_rejected() -> void:
	var valid: Dictionary = _played_account().to_save()
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"missing applied_ids": {"balance": 10},
		"extra key": _with(valid, "stage", &"freelancer"),
		"float balance": _with(valid, "balance", 10.0),
		"string balance": _with(valid, "balance", "10"),
		"applied_ids as a dictionary": _with(valid, "applied_ids", {ID_RENT: true}),
		"String id": _with(valid, "applied_ids", ["rent:day3"]),
		"empty id": _with(valid, "applied_ids", [&""]),
		"duplicate id": _with(valid, "applied_ids", [ID_RENT, ID_RENT]),
		"previous_ids not an array": _with(valid, "previous_ids", {ID_RENT: true}),
		"String previous id": _with(valid, "previous_ids", ["rent:day2"]),
		"id applied today and yesterday": _with(valid, "previous_ids", [ID_RENT]),
		"float day": _with(valid, "day", 3.0),
		"negative day": _with(valid, "day", -2),
	}
	for label: String in cases:
		var economy: EconomyState = _watched_account()
		economy.from_save(valid)
		var before: PackedByteArray = var_to_bytes(economy.to_save())
		_check(not economy.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(economy.to_save()) == before, "%s changes nothing" % label)
		_check(_emissions == 0, "%s emits nothing" % label)


func _test_round_trip_through_save_service() -> void:
	var save_path: String = "user://test_economy_save_%d.save" % OS.get_process_id()
	var original: EconomyState = _played_account()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: EconomyState = _watched_account()
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same account")
	_check(_emissions == 0, "loading the file emits no balance_changed")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


## A07-008: the save keeps yesterday's ids apart, so a load rejects their
## replay and still prunes them on the next day change.
func _test_round_trip_keeps_yesterday() -> void:
	var original: EconomyState = EconomyStateScript.new(1000)
	original.begin_day(4)
	original.charge_obligation(40, &"company_payroll_4")
	original.begin_day(5)
	original.charge_obligation(40, &"company_payroll_5")
	var saved: Dictionary = original.to_save()

	var restored: EconomyState = EconomyStateScript.new()
	_check(restored.from_save(saved), "a section with yesterday's ids loads")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "yesterday's ids round-trip byte for byte")
	_check(not restored.charge_obligation(40, &"company_payroll_4"), "yesterday's payroll is not charged after a load")
	_check(not restored.charge_obligation(40, &"company_payroll_5"), "today's payroll is not charged after a load")
	restored.begin_day(5)
	_check(not restored.charge_obligation(40, &"company_payroll_4"), "replaying the saved day keeps yesterday")
	restored.begin_day(6)
	_check(not restored.charge_obligation(40, &"company_payroll_5"), "the saved day is yesterday on the next day")
	var kept: Dictionary = restored.to_save()
	_check(not kept["applied_ids"].has(&"company_payroll_4") and not kept["previous_ids"].has(&"company_payroll_4"),
		"day 4 ids are pruned on day 6")


## A v1.0.0 section is a flat id list without a day: every id counts as applied
## today, so its replay stays rejected for that day and the next one.
func _test_v1_0_0_section_loads_as_today() -> void:
	var sections: Dictionary = SaveService._parse(FileAccess.get_file_as_string(GAME_FIXTURE_PATH)).sections
	var legacy: Dictionary = sections[SECTION_ID]
	var legacy_ids: Array = legacy["applied_ids"]
	_check(not legacy_ids.is_empty(), "the v1.0.0 economy section has applied ids")
	var economy: EconomyState = _watched_account()
	_check(economy.from_save(legacy), "the v1.0.0 economy section loads")
	_check(economy.get_balance() == legacy["balance"], "the v1.0.0 balance is restored")
	_check(_emissions == 0, "loading the v1.0.0 section emits nothing")
	economy.begin_day(4)
	for id: StringName in legacy_ids:
		_check(not economy.credit(1, id), "v1.0.0 id '%s' is not applied again the next day" % id)
	economy.begin_day(5)
	var kept: Dictionary = economy.to_save()
	for id: StringName in legacy_ids:
		_check(not kept["applied_ids"].has(id) and not kept["previous_ids"].has(id), "v1.0.0 id '%s' is pruned two days later" % id)


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
