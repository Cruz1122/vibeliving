extends SceneTree
## Headless unit tests for office workstation billing (5-day licences, no rent).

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
	_test_five_day_cycle()
	_test_unpayable_base_renewal_drops_to_contingency()
	_test_level_iv_renewals_with_partial_funds()
	_test_removed_station_stops_renewing()
	_test_no_office_rent()
	_test_save_round_trip_and_validation()
	_test_v1_0_billing_section_loads()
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
	_check(economy.get_balance() == 9920, "installation buys the first 5-day term")
	_check(billing.get_renewal_day(&"player") == 6, "initial license is due five days later")
	billing.advance_day(5)
	_check(economy.get_balance() == 9920, "no charge before the due day")
	billing.advance_day(6)
	_check(economy.get_balance() == 9840, "first renewal five days after purchase")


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
	_check(billing.register_station(&"desk", 10, 0), "register staff station")
	_check(billing.change_tool(&"desk", 3), "install premium tier")
	_check(economy.get_balance() == 250, "startup fee and level III term leave 250")
	billing.advance_day(5)
	_check(billing.get_tool_tier(&"desk", 0) == 3, "no premature renewal")
	billing.advance_day(6)
	_check(billing.get_tool_tier(&"desk", 0) == 1, "base paid, unaffordable premium degrades to level I")
	_check(economy.get_balance() == 170, "failed premium costs no premium fee")

	_setup(10000)
	progression.try_promote(&"startup", 1)
	billing.register_station(&"first", 11, 3)
	billing.register_station(&"second", 12, 3)
	economy.charge_obligation(5000, &"test_balance_setup")
	economy.credit(300, &"test_income")
	billing.advance_day(6)
	_check(economy.get_balance() == 140, "both base renewals charge before premium attempts")
	_check(billing.get_tool_tier(&"first", 0) == 1 and billing.get_tool_tier(&"second", 0) == 1,
		"all bases precede premium attempts")


func _test_five_day_cycle() -> void:
	_setup()
	_check(billing.register_station(&"player", OfficeBilling.PERSONAL_UNIT), "register personal station")
	_check(billing.change_tool(&"player", 1), "buy level I on day 1")
	var charged_days: Array[int] = []
	var previous := economy.get_balance()
	for day in range(2, 17):
		billing.advance_day(day)
		if economy.get_balance() != previous:
			charged_days.append(day)
			_check(previous - economy.get_balance() == 80, "each renewal costs one level I term")
			previous = economy.get_balance()
	_check(charged_days == [6, 11, 16], "renewals fall on days 6, 11 and 16, got %s" % [charged_days])


func _test_unpayable_base_renewal_drops_to_contingency() -> void:
	_setup(50)
	billing.register_station(&"desk", 10, 1)
	var due := billing.get_renewal_day(&"desk")
	billing.advance_day(due)
	_check(billing.get_tool_tier(&"desk", 1) == 0, "station that cannot pay level I drops to contingency")
	_check(economy.get_balance() == 50, "no renewal is charged into debt")
	billing.advance_day(due + 5)
	_check(economy.get_balance() == 50, "contingency station is not billed again")
	economy.credit(1000, &"test_income")
	_check(billing.change_tool(&"desk", 1), "player can buy level I again")
	_check(billing.get_tool_tier(&"desk", 0) == 1, "paying restores the tier")


func _test_level_iv_renewals_with_partial_funds() -> void:
	_setup(10000)
	for unit in range(10, 15):
		billing.register_station(StringName("desk_%d" % unit), unit, 4)
	economy.charge_obligation(economy.get_balance() - 2240, &"test_balance_setup")
	var due := billing.get_renewal_day(&"desk_10")
	billing.advance_day(due)
	var kept := 0
	var dropped := 0
	for unit in range(10, 15):
		var tier := billing.get_tool_tier(StringName("desk_%d" % unit), 0)
		kept += int(tier == 4)
		dropped += int(tier == 1)
	_check(kept == 2 and dropped == 3, "2,240 lucas keep two level IV and drop three, got %d/%d" % [kept, dropped])
	_check(economy.get_balance() == 0, "partial funds are spent without debt")


func _test_removed_station_stops_renewing() -> void:
	_setup()
	billing.register_station(&"desk", 10, 1)
	billing.register_station(&"other", 11, 1)
	var due := billing.get_renewal_day(&"desk")
	billing.sync_stations({&"other": 11})
	billing.advance_day(due)
	_check(economy.get_balance() == 9920, "only the remaining station renews")
	billing.advance_day(due + 5)
	_check(economy.get_balance() == 9840, "removed station is not billed in later cycles")
	billing.sync_stations({&"desk": 10, &"other": 11})
	_check(billing.get_tool_tier(&"desk", 1) == 0, "a returning desk starts in contingency")


func _test_no_office_rent() -> void:
	_setup()
	var fee := progression.get_promotion_fee(&"startup")
	economy.charge_obligation(10000 - fee, &"test_balance_setup")
	_check(progression.try_promote(&"startup", 7), "promote with exactly the fee")
	_check(economy.get_balance() == 0, "buying the office leaves 0, no rent")
	for day in range(8, 20):
		billing.advance_day(day)
	_check(economy.get_balance() == 0, "no rent is charged on later days")
	_check(not billing.to_save().has("rent_stage") and not billing.to_save().has("rent_day"), "no rent state is saved")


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
	_check(economy.get_balance() == 10000, "loaded clock charges nothing before the due day")
	restored.advance_day(6)
	_check(economy.get_balance() == 9920, "loaded licence renews on its due day")


func _test_v1_0_billing_section_loads() -> void:
	_setup()
	var v1_0 := {
		"day": 10, "licenses": {7: {"tier": 1, "due_day": 14}, -2: {"tier": 0, "due_day": 10}},
		"station_units": {&"desk_unit_7": 7, &"computer": -2}, "rent_stage": &"startup",
		"rent_day": 10, "purchases": 3,
	}
	_check(billing.from_save(v1_0), "v1.0.0 section with rent fields and due day + 4 loads")
	_check(billing.get_renewal_day(&"desk_unit_7") == 14, "v1.0.0 due day is kept")
	billing.advance_day(13)
	_check(economy.get_balance() == 10000, "nothing charged before the saved due day")
	billing.advance_day(14)
	_check(economy.get_balance() == 9920, "renews on the saved due day")
	_check(billing.get_renewal_day(&"desk_unit_7") == 19, "then every five days")
	var future := v1_0.duplicate(true)
	future["licenses"][7]["due_day"] = 16
	_check(not billing.from_save(future), "a due day beyond one term is rejected")


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	failures += 1
	printerr("  failed: %s" % message)
