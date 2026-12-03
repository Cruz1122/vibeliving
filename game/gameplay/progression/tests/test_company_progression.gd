extends SceneTree
## Headless unit test for company stages and the ending countdown (#120).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/progression/tests/test_company_progression.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")

const STARTUP: StringName = &"startup"
const ENTERPRISE: StringName = &"enterprise"
const FREELANCER: StringName = &"freelancer"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _endings: int = 0


func _initialize() -> void:
	_test_new_game_starts_in_freelancer()
	_test_startup_needs_the_full_fee()
	_test_promotion_charges_once()
	_test_stages_cannot_be_skipped_or_lowered()
	_test_enterprise_needs_its_fee()
	_test_debt_never_lowers_the_stage()
	_test_ending_fires_once_fourteen_days_after_enterprise()
	_test_ending_ignores_balance()
	_test_no_ending_without_enterprise()
	_test_reload_never_fires_the_ending_twice()
	_test_reload_before_the_ending_still_fires_it()
	_test_restore_is_quiet_and_charges_nothing()
	_test_restore_rejects_impossible_states()
	_test_signal_exposes_no_countdown()

	if _failures == 0:
		print("PASS test_company_progression")
	else:
		printerr("FAIL test_company_progression: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_economy(balance: int) -> EconomyState:
	return EconomyStateScript.new(balance)


func _new_progression(economy: EconomyState) -> CompanyProgression:
	_endings = 0
	var progression: CompanyProgression = ProgressionScript.new(economy)
	progression.ending_triggered.connect(_on_ending_triggered)
	return progression


func _on_ending_triggered() -> void:
	_endings += 1


## Enterprise bought on [param day] from a fresh Startup save.
func _enterprise_on(day: int, balance: int = 100000) -> CompanyProgression:
	var economy: EconomyState = _new_economy(5000 + balance)
	var progression: CompanyProgression = _new_progression(economy)
	_check(progression.try_promote(STARTUP, 1), "setup: Startup is bought")
	_check(progression.try_promote(ENTERPRISE, day), "setup: Enterprise is bought on day %d" % day)
	return progression


## The real save encoding (core_save.md): binary Variant, types preserved.
func _round_trip(data: Dictionary) -> Dictionary:
	return bytes_to_var(var_to_bytes(data))


func _test_new_game_starts_in_freelancer() -> void:
	var progression: CompanyProgression = _new_progression(_new_economy(-80))

	_check(progression.get_stage() == FREELANCER, "a new game is Freelancer")
	_check(progression.has_reached(FREELANCER), "Freelancer is always owned")
	_check(not progression.has_reached(STARTUP), "the Startup building starts closed")
	_check(progression.get_next_stage() == STARTUP, "the next stage is Startup")
	_check(progression.get_promotion_fee(STARTUP) == 5000, "Startup costs 5,000")
	_check(progression.get_promotion_fee(ENTERPRISE) == 100000, "Enterprise costs 100,000")
	_check(not progression.is_ending_triggered(), "a new game has no ending")


func _test_startup_needs_the_full_fee() -> void:
	var economy: EconomyState = _new_economy(4999)
	var progression: CompanyProgression = _new_progression(economy)

	_check(not progression.try_promote(STARTUP, 3), "4,999 lucas cannot buy Startup")
	_check(economy.get_balance() == 4999, "a rejected promotion charges nothing")
	_check(progression.get_stage() == FREELANCER, "a rejected promotion keeps Freelancer")

	_check(economy.credit(1, &"test_income"), "one more luca arrives")
	_check(progression.try_promote(STARTUP, 3), "5,000 lucas buy Startup")
	_check(economy.get_balance() == 0, "the purchase leaves no reserve and is allowed")
	_check(progression.get_stage() == STARTUP, "the company is a Startup")
	_check(progression.has_reached(STARTUP), "the Startup building is open")
	_check(not progression.has_reached(ENTERPRISE), "the Enterprise building stays closed")


func _test_promotion_charges_once() -> void:
	var economy: EconomyState = _new_economy(20000)
	var progression: CompanyProgression = _new_progression(economy)

	_check(progression.try_promote(STARTUP, 2), "the first door press buys Startup")
	_check(not progression.try_promote(STARTUP, 2), "a repeated press is rejected")
	_check(economy.get_balance() == 15000, "repeated input charges the fee once")


func _test_stages_cannot_be_skipped_or_lowered() -> void:
	var economy: EconomyState = _new_economy(500000)
	var progression: CompanyProgression = _new_progression(economy)

	_check(not progression.try_promote(ENTERPRISE, 1), "Freelancer cannot jump to Enterprise")
	_check(not progression.try_promote(FREELANCER, 1), "Freelancer cannot buy itself")
	_check(not progression.try_promote(&"unicorn", 1), "an unknown stage is rejected")
	_check(not progression.try_promote(STARTUP, 0), "day 0 is rejected")
	_check(economy.get_balance() == 500000, "rejected promotions charge nothing")

	_check(progression.try_promote(STARTUP, 1), "Startup is bought")
	_check(not progression.try_promote(FREELANCER, 2), "the stage never goes down")
	_check(progression.try_promote(ENTERPRISE, 2), "Enterprise follows Startup")
	_check(progression.get_next_stage() == &"", "nothing follows Enterprise")
	_check(not progression.try_promote(&"", 3), "an empty stage is rejected in Enterprise")
	_check(economy.get_balance() == 395000, "both fees were charged exactly once")


func _test_enterprise_needs_its_fee() -> void:
	var economy: EconomyState = _new_economy(5000 + 99999)
	var progression: CompanyProgression = _new_progression(economy)
	progression.try_promote(STARTUP, 1)

	_check(not progression.try_promote(ENTERPRISE, 4), "99,999 lucas cannot buy Enterprise")
	_check(economy.credit(1, &"test_income"), "one more luca arrives")
	_check(progression.try_promote(ENTERPRISE, 4), "100,000 lucas buy Enterprise")
	_check(economy.get_balance() == 0, "Enterprise leaves the balance at 0")


func _test_debt_never_lowers_the_stage() -> void:
	var economy: EconomyState = _new_economy(5000)
	var progression: CompanyProgression = _new_progression(economy)
	progression.try_promote(STARTUP, 1)

	_check(economy.charge_obligation(50000, &"test_payroll"), "a large debt is charged")
	for day in range(2, 30):
		progression.advance_day(day)
	_check(progression.get_stage() == STARTUP, "debt keeps the Startup stage")
	_check(progression.has_reached(STARTUP), "debt keeps the Startup building")


func _test_ending_fires_once_fourteen_days_after_enterprise() -> void:
	var progression: CompanyProgression = _enterprise_on(10)

	for day in range(11, 24):
		progression.advance_day(day)
	_check(_endings == 0, "days 11 to 23 do not fire the ending")
	progression.advance_day(24)
	_check(_endings == 1, "the day change to day 24 completes 14 days and fires once")
	_check(progression.is_ending_triggered(), "the ending is recorded")
	progression.advance_day(24)
	progression.advance_day(25)
	progression.advance_day(40)
	_check(_endings == 1, "replays and later days never fire again")


func _test_ending_ignores_balance() -> void:
	var rich: CompanyProgression = _enterprise_on(5, 900000)
	rich.advance_day(19)
	_check(_endings == 1, "a high balance reaches the ending")

	var economy: EconomyState = _new_economy(105000)
	var poor: CompanyProgression = _new_progression(economy)
	poor.try_promote(STARTUP, 1)
	poor.try_promote(ENTERPRISE, 5)
	economy.charge_obligation(250000, &"test_payroll")
	poor.advance_day(19)
	_check(_endings == 1, "a negative balance reaches the same ending")


func _test_no_ending_without_enterprise() -> void:
	var economy: EconomyState = _new_economy(5000)
	var progression: CompanyProgression = _new_progression(economy)
	progression.try_promote(STARTUP, 1)

	for day in range(2, 100):
		progression.advance_day(day)
	_check(_endings == 0, "Startup alone never ends the game")


func _test_reload_never_fires_the_ending_twice() -> void:
	var progression: CompanyProgression = _enterprise_on(1)
	progression.advance_day(15)
	_check(_endings == 1, "the ending fires on day 15")
	var saved: Dictionary = _round_trip(progression.to_save())

	var reloaded: CompanyProgression = _new_progression(_new_economy(0))
	_check(reloaded.from_save(saved), "the finished save loads")
	reloaded.advance_day(15)
	reloaded.advance_day(16)
	_check(_endings == 0, "a reload on the ending day does not fire it again")
	_check(reloaded.is_ending_triggered(), "the reload keeps the completion flag")


func _test_reload_before_the_ending_still_fires_it() -> void:
	var progression: CompanyProgression = _enterprise_on(3)
	progression.advance_day(16)
	var saved: Dictionary = _round_trip(progression.to_save())

	var reloaded: CompanyProgression = _new_progression(_new_economy(0))
	_check(reloaded.from_save(saved), "a save inside the interval loads")
	_check(reloaded.get_stage() == ENTERPRISE, "the stage survives the load")
	reloaded.advance_day(16)
	_check(_endings == 0, "replaying the saved day keeps the countdown")
	reloaded.advance_day(17)
	_check(_endings == 1, "the reload does not restart the interval")
	_check(reloaded.to_save()[CompanyProgression.KEY_ENTERPRISE_DAY] == 3, "the milestone never moves")


func _test_restore_is_quiet_and_charges_nothing() -> void:
	var economy: EconomyState = _new_economy(200000)
	var progression: CompanyProgression = _new_progression(economy)
	progression.try_promote(STARTUP, 1)
	var startup_save: Dictionary = _round_trip(progression.to_save())

	var fresh_economy: EconomyState = _new_economy(5000)
	var reloaded: CompanyProgression = _new_progression(fresh_economy)
	_check(reloaded.from_save(startup_save), "a Startup save loads")
	_check(fresh_economy.get_balance() == 5000, "loading charges nothing")
	_check(not reloaded.try_promote(STARTUP, 2), "a loaded Startup cannot be bought again")
	_check(fresh_economy.get_balance() == 5000, "the repeated door press after a load charges nothing")

	var default_save: Dictionary = _round_trip(_new_progression(_new_economy(0)).to_save())
	_check(reloaded.from_save(default_save), "the default state is a valid save")
	_check(reloaded.get_stage() == FREELANCER, "the default save restores Freelancer")


func _test_restore_rejects_impossible_states() -> void:
	var progression: CompanyProgression = _enterprise_on(7)
	var baseline: Dictionary = progression.to_save()
	var invalid: Array[Dictionary] = [
		{},
		{"stage": &"unicorn", "enterprise_day": -1, "ending_triggered": false},
		{"stage": "startup", "enterprise_day": -1, "ending_triggered": false},
		{"stage": &"startup", "enterprise_day": -1.0, "ending_triggered": false},
		{"stage": &"startup", "enterprise_day": -1, "ending_triggered": 0},
		{"stage": &"enterprise", "enterprise_day": -1, "ending_triggered": false},
		{"stage": &"enterprise", "enterprise_day": 0, "ending_triggered": false},
		{"stage": &"startup", "enterprise_day": 4, "ending_triggered": false},
		{"stage": &"startup", "enterprise_day": -5, "ending_triggered": false},
		{"stage": &"startup", "enterprise_day": -1, "ending_triggered": true},
	]
	for data in invalid:
		_check(not progression.from_save(data), "rejects %s" % [data])
	_check(progression.to_save() == baseline, "rejected saves leave the state untouched")


func _test_signal_exposes_no_countdown() -> void:
	var progression: CompanyProgression = _new_progression(_new_economy(0))
	for entry in progression.get_signal_list():
		_check(entry["args"].is_empty(), "signal '%s' carries no payload" % entry["name"])
	for method in progression.get_method_list():
		var method_name: String = method["name"]
		_check(not method_name.contains("remaining") and not method_name.contains("countdown"),
			"no public method exposes the countdown: %s" % method_name)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  failed: %s" % message)
