extends SceneTree
## Headless unit tests for office rent and workstation billing.

const EconomyScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript = preload("res://game/gameplay/progression/company_progression.gd")
const BillingScript = preload("res://game/gameplay/company/office_billing.gd")

var failures := 0
var economy: EconomyState
var progression: CompanyProgression
var billing: OfficeBilling


func _initialize() -> void:
	_test_initial_and_contingency()
	_test_legacy_migration_and_station_identity()
	_test_legacy_clock_initialization()
	_test_ai_renewal_and_premium_degrade()
	_test_rent_schedule_and_stage_reset()
	_test_save_round_trip_and_validation()
	if failures == 0:
		print("PASS test_office_billing")
	else:
		printerr("FAIL test_office_billing: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _setup(balance: int = 10000) -> void:
	economy = EconomyScript.new(balance)
	progression = ProgressionScript.new(economy)
	billing = BillingScript.new(economy, progression)


func _test_initial_and_contingency() -> void:
	_setup()
	_check(billing.register_station(&"player", OfficeBilling.PERSONAL_UNIT), "register personal station")
	_check(billing.get_tool_tier(&"player", 1) == 0, "unsubscribed station uses contingency, not level I")
	_check(billing.change_tool(&"player", 1), "install level I without a project")
	_check(economy.get_balance() == 9920, "installation buys first 4-day cycle")
	_check(billing.get_renewal_day(&"player") == 5, "initial license expires on day five")
	billing.advance_day(4)
	_check(economy.get_balance() == 9920, "no charge before expiration")
	billing.advance_day(5)
	_check(economy.get_balance() == 9840, "first renewal after four days")


func _test_legacy_migration_and_station_identity() -> void:
	_setup()
	_check(billing.register_station(&"desk_unit_7", 7, 3), "legacy level migrates")
	_check(billing.get_tool_tier(&"desk_unit_7", 1) == 3, "legacy tier retained")
	_check(economy.get_balance() == 10000, "migration charges nothing retroactively")
	_check(not billing.register_station(&"desk_unit_7", 8, 1), "station binding cannot jump to another desk")
	billing.sync_stations({&"desk_unit_7": 8, &"new_desk": 9})
	_check(billing.get_tool_tier(&"desk_unit_7", 0) == 0, "moving station reads destination license")
	_check(billing.get_tool_tier(&"new_desk", 1) == 0, "new desk starts in contingency")
	billing.sync_stations({&"desk_unit_7": 7})
	_check(billing.get_tool_tier(&"desk_unit_7", 0) == 3, "license follows its unit when station returns")
	billing.sync_stations({&"desk_unit_7": 9})
	_check(billing.get_tool_tier(&"desk_unit_7", 0) == 0, "replacement unit has independent license")


func _test_legacy_clock_initialization() -> void:
	_setup()
	_check(billing.initialize_legacy(20), "legacy clock initializes before registration")
	billing.sync_stations({&"legacy": 14})
	_check(billing.get_renewal_day(&"legacy") == 20, "legacy unit has no retroactive renewal")
	_check(billing.register_station(&"legacy", 14, 3), "known unit registration is accepted")
	_check(billing.get_tool_tier(&"legacy", 0) == 0, "known unit license is not overwritten")
	_check(economy.get_balance() == 10000, "legacy initialization charges nothing")


func _test_ai_renewal_and_premium_degrade() -> void:
	_setup(5550)
	progression.try_promote(&"startup", 1)
	billing.begin_stage(1)
	_check(billing.register_station(&"desk", 10, 0), "register staff station")
	_check(billing.change_tool(&"desk", 3), "install premium tier")
	billing.advance_day(4)
	_check(billing.get_tool_tier(&"desk", 0) == 3, "no premature renewal")
	billing.advance_day(5)
	_check(billing.get_tool_tier(&"desk", 0) == 1, "base obligation paid, failed premium degrades to level I")
	_check(economy.get_balance() == -80, "failed premium costs no premium fee")

	_setup(10000)
	progression.try_promote(&"startup", 1)
	billing.begin_stage(1)
	billing.register_station(&"first", 11, 3)
	billing.register_station(&"second", 12, 3)
	economy.charge_obligation(4750, &"test_balance_setup")
	economy.credit(300, &"test_income")
	billing.advance_day(5)
	_check(economy.get_balance() == 140, "both base obligations charge before premium attempts")
	_check(billing.get_tool_tier(&"first", 0) == 1 and billing.get_tool_tier(&"second", 0) == 1,
		"all bases precede premium attempts")


func _test_rent_schedule_and_stage_reset() -> void:
	_setup()
	for day in range(2, 7):
		billing.advance_day(day)
	_check(economy.get_balance() == 10000, "freelancer rent is zero")
	_check(progression.try_promote(&"startup", 7), "promote to startup")
	billing.begin_stage(7)
	_check(economy.get_balance() == 4750, "stage rent charged immediately")
	for day in range(8, 12):
		billing.advance_day(day)
	_check(economy.get_balance() == 4750, "stage rent cycle restarts on promotion")
	billing.advance_day(12)
	_check(economy.get_balance() == 4500, "next startup rent due five days later")


func _test_save_round_trip_and_validation() -> void:
	_setup()
	billing.register_station(&"desk", 42, 1)
	billing.advance_day(3)
	var saved: Dictionary = bytes_to_var(var_to_bytes(billing.to_save()))
	var restored: OfficeBilling = BillingScript.new(economy, progression)
	_check(restored.from_save(saved), "valid save restores day and due date")
	_check(restored.to_save() == saved, "save round trip stable")
	_check(not restored.from_save({"day": 1}), "malformed save rejected")
	restored.advance_day(5)
	_check(economy.get_balance() == 9920, "loaded clock prevents retroactive charge")


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	failures += 1
	printerr("  failed: %s" % message)
