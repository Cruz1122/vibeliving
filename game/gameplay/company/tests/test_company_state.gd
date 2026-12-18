extends SceneTree
## Headless unit test for stations, tool subscriptions and staff (#118, #119),
## and the Startup path of #112 with the real economy, stages and contracts.
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/company/tests/test_company_state.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")

class BillingStub extends RefCounted:
	var tier: int = 0

	func get_tool_tier(_station_id: StringName, _legacy_tier: int) -> int:
		return tier

	func change_tool(_station_id: StringName, next_tier: int) -> bool:
		tier = next_tier
		return true

	func advance_day(_day: int) -> void:
		pass

const OFFICE: StringName = &"startup_office"
const HALL: StringName = &"startup_hall"
const HOME: StringName = &"apartment"
const PROJECT: StringName = &"project_landing"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _economy: EconomyState = null
var _progression: CompanyProgression = null
var _contracts: ContractsState = null
var _resigned: Array[StringName] = []
## What the injected distraction roll answers.
var _distracted: bool = false


func _initialize() -> void:
	_test_player_station_renews_on_day_six()
	_test_fifteen_level_four_stations_cost_fifteen_thousand()
	_test_short_balance_keeps_what_it_can_pay()
	_test_no_money_leaves_contingency()
	_test_tool_change_charges_full_price_and_restarts()
	_test_billing_tier_overrides_legacy_tier()
	_test_tool_levels_follow_the_stage()
	_test_hiring_needs_startup_and_a_free_station()
	_test_three_stations_hire_three()
	_test_enterprise_candidates_fill_with_developers_after_policy_roles()
	_test_seeded_startup_candidates_vary_and_avoid_clones()
	_test_employee_works_inside_the_workday()
	_test_physical_office_workday_starts_at_nine()
	_test_departure_times_follow_oq34_thresholds()
	_test_finished_project_leaves_the_employee_idle()
	_test_precise_work_advancement_is_idempotent()
	_test_level_scale_and_no_high_dependency_penalty()
	_test_employee_work_hours_do_not_add_tier_quality_bonus()
	_test_station_computer_equipment_factor_and_fallback()
	_test_experience_and_wellbeing_in_productivity_formula()
	_test_estimate_offer_hours_experience_equipment_and_stress()
	_test_no_work_without_project_tool_or_shift()
	_test_distraction_and_startle()
	_test_payroll_once_and_before_renewals()
	_test_resignation_keeps_work_and_frees_station()
	_test_pay_box_resignation_newest_one_per_day()
	_test_deposit_pay_reasons()
	_test_stress_resignation_at_day_change()
	_test_stress_resignation_deterministic_and_combined()
	_test_fire_frees_station_and_stops_salary()
	_test_assignment_needs_an_active_project()
	_test_legacy_admin_roles_migrate()
	_test_startup_employee_completes_a_project_alone()
	_test_hypothetical_project_eta_in_days()
	_test_unique_hire_labels_and_v1_snapshot_restore()
	_test_eta_skips_employees_who_cannot_work()
	_test_done_project_eta_says_listo()
	_test_legacy_duplicate_labels_never_collide()
	_test_save_round_trip()
	_test_save_rejects_invalid_data()

	if _failures == 0:
		print("PASS test_company_state")
	else:
		printerr("FAIL test_company_state: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


## A company at [param stage] whose balance is [param balance] once the stage
## fees are paid.
func _new_company(balance: int, stage: StringName = &"startup") -> CompanyState:
	var fees: int = 0
	for paid in [&"startup", &"enterprise"]:
		if CompanyProgression.STAGES.find(paid) <= CompanyProgression.STAGES.find(stage):
			fees += CompanyProgression.STAGE_FEES[paid]
	_economy = EconomyStateScript.new(balance + fees)
	_progression = ProgressionScript.new(_economy)
	for next in [&"startup", &"enterprise"]:
		if fees > 0 and _progression.get_stage() != stage:
			_progression.try_promote(next, 1)
	_contracts = ContractsStateScript.new()
	_resigned.clear()
	_distracted = false
	var company: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	company.employee_resigned.connect(func(employee_id: StringName) -> void: _resigned.append(employee_id))
	return company


func _roll(_chance: float) -> bool:
	return _distracted


func _active_project(work: float = 1000.0) -> StringName:
	_contracts.add_offer({
		"id": PROJECT, "client_id": &"client_a", "work_required": work,
		"agreed_price": 2400, "deadline_days": 6,
	})
	_contracts.accept(PROJECT, 1)
	return PROJECT


## A company with one tooled staff station in OFFICE and one hire on it.
func _staffed_company(tier: int = 1) -> CompanyState:
	var company: CompanyState = _new_company(100000)
	company.add_station(&"desk_1", OFFICE)
	company.change_tool(&"desk_1", tier)
	var employee: StringName = company.hire(_candidate(company, &"junior"))
	_check(employee == &"employee_1", "setup: the junior is hired")
	return company


func _candidate(company: CompanyState, level: StringName) -> StringName:
	for candidate in company.get_candidates():
		if candidate["level"] == level:
			return candidate["id"]
	return &""


func _employee(company: CompanyState, employee_id: StringName = &"employee_1") -> Dictionary:
	for employee in company.get_employees():
		if employee["id"] == employee_id:
			return employee
	return {}


func _station(company: CompanyState, station_id: StringName) -> Dictionary:
	for station in company.get_stations():
		if station["id"] == station_id:
			return station
	return {}


func _hours(company: CompanyState, hours: Array) -> void:
	for hour in hours:
		company.advance_hour(hour)


func _round_trip(data: Dictionary) -> Dictionary:
	return bytes_to_var(var_to_bytes(data))


func _test_player_station_renews_on_day_six() -> void:
	var company: CompanyState = _new_company(1000, &"freelancer")
	_check(company.add_player_station(&"laptop", HOME), "the initial station is placed")
	_check(company.get_tool_tier(&"laptop") == 1, "the initial station starts at level I")

	for day in range(2, 6):
		company.advance_day(day)
	_check(_economy.get_balance() == 1000, "days 2 to 5 charge no renewal: the -80 paid them")
	company.advance_day(6)
	_check(_economy.get_balance() == 920, "day 6 charges the first renewal of 80")
	for day in range(7, 11):
		company.advance_day(day)
	_check(_economy.get_balance() == 920, "days 7 to 10 charge nothing")
	company.advance_day(11)
	_check(_economy.get_balance() == 840, "day 11 charges the next renewal")


func _test_fifteen_level_four_stations_cost_fifteen_thousand() -> void:
	var company: CompanyState = _new_company(15000 + 15000, &"enterprise")
	for i in 15:
		var id: StringName = StringName("desk_%d" % i)
		company.add_station(id, OFFICE)
		_check(company.change_tool(id, 4), "station %d buys level IV" % i)
	_check(_economy.get_balance() == 15000, "15 level IV tools cost 15,000 up front")

	for day in range(2, 6):
		company.advance_day(day)
	_check(_economy.get_balance() == 15000, "no renewal before day 6")
	company.advance_day(6)
	_check(_economy.get_balance() == 0, "15 stations at level IV renew for 15,000")
	for station in company.get_stations():
		_check(station["tier"] == 4, "station %s keeps level IV" % station["id"])


func _test_short_balance_keeps_what_it_can_pay() -> void:
	var company: CompanyState = _new_company(0)
	var stations: Dictionary = {}
	for i in 5:
		stations[StringName("desk_%d" % i)] = {"room": OFFICE, "tier": 4, "renewal_day": 6, "player": false}
	var save: Dictionary = {
		"day": 5, "stations": stations, "employees": {}, "hired_today": [],
		"next_employee": 1, "tool_purchases": 5, "negative_days": 0,
	}
	_check(company.from_save(save), "a hand-built save with 5 level IV stations loads")
	_economy.credit(2240, &"test_income")

	company.advance_day(6)
	var tiers: Array = company.get_stations().map(func(station: Dictionary) -> int: return station["tier"])
	_check(tiers == [4, 4, 1, 1, 1], "2 stations keep level IV and 3 drop to level I, got %s" % [tiers])
	_check(_economy.get_balance() == 0, "the 2,240 lucas are spent exactly")


func _test_no_money_leaves_contingency() -> void:
	var company: CompanyState = _new_company(0, &"freelancer")
	company.add_player_station(&"laptop", HOME)

	company.advance_day(2)
	company.advance_day(6)
	_check(company.get_tool_tier(&"laptop") == 0, "with 0 lucas the station drops to contingency")
	_check(_economy.get_balance() == 0, "an unpaid renewal charges nothing")
	company.advance_day(7)
	company.advance_day(11)
	_check(_economy.get_balance() == 0, "a contingency station is not renewed again")
	_check(company.change_tool(&"laptop", 1) == false, "a tool cannot be bought without money")
	_economy.credit(80, &"test_income")
	_check(company.change_tool(&"laptop", 1), "the player can buy level I again later")


func _test_tool_change_charges_full_price_and_restarts() -> void:
	var company: CompanyState = _new_company(1000)
	company.add_player_station(&"laptop", HOME)
	company.advance_day(2)
	company.advance_day(3)

	_check(company.change_tool(&"laptop", 3), "level III is bought on day 3")
	_check(_economy.get_balance() == 700, "the change charges the full price of 300")
	_check(not company.change_tool(&"laptop", 3), "the current level cannot be bought again")
	for day in range(4, 8):
		company.advance_day(day)
	_check(_economy.get_balance() == 700, "the old day-6 renewal no longer applies")
	company.advance_day(8)
	_check(_economy.get_balance() == 400, "the restarted 5 days renew level III on day 8")
	_check(company.get_tool_tier(&"laptop") == 3, "level III is kept")

	_economy.credit(1000, &"test_income")
	_check(company.change_tool(&"laptop", 2), "level II on day 8")
	_check(company.change_tool(&"laptop", 3), "back to level III on day 8")
	_check(company.change_tool(&"laptop", 2), "level II again on day 8")
	_check(_economy.get_balance() == 1400 - 150 - 300 - 150, "each change is charged under its own id")


func _test_billing_tier_overrides_legacy_tier() -> void:
	var company: CompanyState = _new_company(100000)
	company.add_station(&"desk_1", OFFICE)
	_check(company.change_tool(&"desk_1", 1), "legacy station tier is level I")
	var billing := BillingStub.new()
	company.use_office_billing(billing)
	_check(company.get_tool_tier(&"desk_1") == 0, "billing contingency overrides legacy level I")
	_check(_station(company, &"desk_1")["tier"] == 0, "station snapshot reports billing tier")
	_check(company.change_tool(&"desk_1", 1), "billing can replace legacy-equal tier after contingency")
	_check(company.get_tool_tier(&"desk_1") == 1, "billing tier updates after replacement")
	_check(_station(company, &"desk_1")["tier"] == 1, "station snapshot reports replacement tier")


func _test_tool_levels_follow_the_stage() -> void:
	var company: CompanyState = _new_company(100000, &"freelancer")
	company.add_player_station(&"laptop", HOME)

	_check(not company.change_tool(&"laptop", 3), "level III is locked in Freelancer")
	_check(not company.change_tool(&"laptop", 0), "contingency cannot be bought")
	_check(not company.change_tool(&"laptop", 5), "there is no level V")
	_check(not company.change_tool(&"missing", 2), "an unknown station is rejected")
	_check(_economy.get_balance() == 100000, "rejected changes charge nothing")
	_check(company.change_tool(&"laptop", 2), "level II is open in Freelancer")

	var startup: CompanyState = _new_company(100000)
	startup.add_station(&"desk_1", OFFICE)
	_check(not startup.change_tool(&"desk_1", 4), "level IV is locked in Startup")
	_check(startup.change_tool(&"desk_1", 3), "level III is open in Startup")


func _test_hiring_needs_startup_and_a_free_station() -> void:
	var freelancer: CompanyState = _new_company(1000, &"freelancer")
	freelancer.add_player_station(&"laptop", HOME)
	_check(freelancer.get_candidates().is_empty(), "Freelancer has no candidates")

	var company: CompanyState = _new_company(1000)
	company.add_player_station(&"laptop", HOME)
	var candidates: Array[Dictionary] = company.get_candidates()
	_check(candidates.size() == 3, "Startup shows 3 candidates a day")
	for candidate in candidates:
		_check(candidate["level"] != &"senior", "Startup offers no seniors")
		_check(candidate["role"] == &"development", "candidates are developers")
		_check(candidate["attributes"].has("discipline"), "attributes go to the team view")
	_check(company.hire(candidates[0]["id"]) == &"", "the player's own station is never free")
	_check(company.hire(&"candidate_99_nobody") == &"", "an unknown candidate is rejected")

	company.add_station(&"desk_1", OFFICE)
	_check(_station(company, &"desk_1")["free"], "a placed station without a tool is free")
	_check(company.hire(candidates[0]["id"]) == &"employee_1", "a placed station allows a hire")
	_check(not _station(company, &"desk_1")["free"], "the station is taken")
	_check(_economy.get_balance() == 1000, "hiring costs nothing up front")
	_check(company.get_candidates().size() == 2, "a hired candidate leaves today's list")


func _test_three_stations_hire_three() -> void:
	var company: CompanyState = _new_company(100000)
	for i in 3:
		company.add_station(StringName("desk_%d" % i), OFFICE)

	for candidate in company.get_candidates():
		_check(company.hire(candidate["id"]) != &"", "%s is hired" % candidate["id"])
	_check(company.get_employees().size() == 3, "3 stations take 3 people")
	company.advance_day(2)
	var fourth: StringName = company.get_candidates()[0]["id"]
	_check(company.hire(fourth) == &"", "the fourth hire is rejected")
	company.add_station(&"desk_3", OFFICE)
	_check(company.hire(fourth) == &"employee_4", "a new station takes the fourth")


## T-419 (A06-020, A28-019): Enterprise lists unhired policy roles first, then
## fills remaining slots up to CANDIDATES_PER_DAY (3) with rotating developers.
func _test_enterprise_candidates_fill_with_developers_after_policy_roles() -> void:
	_check(CompanyState.CANDIDATES_PER_DAY == 3, "CANDIDATES_PER_DAY is 3")
	var company: CompanyState = _new_company(100000, &"enterprise")
	for i in 6:
		company.add_station(StringName("desk_%d" % i), OFFICE)

	# Day 1, no policy roles hired: 2 administrative + 1 developer = 3.
	var day1: Array[Dictionary] = company.get_candidates()
	_check(day1.size() == 3, "Enterprise day 1 lists 3 candidates, got %d" % day1.size())
	var coord_id: StringName = &""
	for c: Dictionary in day1:
		if String(c["id"]).contains("coordinador_reuniones"):
			coord_id = c["id"]
	_check(coord_id != &"", "Enterprise day 1 offers coordination role")
	var coord_emp: StringName = company.hire(coord_id)
	_check(coord_emp != &"", "coordination role hired")
	_check(company.get_candidates().size() == 2, "hiring 1 candidate leaves 2 remaining today")

	# Reassigning admin_duty on the coordinator (to operations or NONE) must NOT
	# bring back the coordinator candidate or hide the unhired acquisition expert.
	_check(company.assign_admin_duty(coord_emp, CompanyState.DUTY_OPERATIONS), "coordinator reassigned to operations")
	company.advance_day(2)
	var day2: Array[Dictionary] = company.get_candidates()
	_check(day2.size() == 3, "Enterprise day 2 keeps 3 candidates, got %d" % day2.size())
	var day2_admins: int = 0
	var day2_devs: int = 0
	var acq_id: StringName = &""
	var coord_reappeared := false
	for c: Dictionary in day2:
		if String(c["id"]).contains("coordinador_reuniones"):
			coord_reappeared = true
		if c["role"] == CompanyState.ROLE_ADMINISTRATIVE:
			day2_admins += 1
			if String(c["id"]).contains("experto_parecer_productivo"):
				acq_id = c["id"]
		elif c["role"] == CompanyState.ROLE_DEVELOPMENT:
			day2_devs += 1
	_check(not coord_reappeared, "reassigned coordinator does not reappear as a candidate")
	_check(day2_admins == 1 and acq_id != &"", "day 2 still offers only the unhired acquisition role (got %d admins)" % day2_admins)
	_check(day2_devs == 2, "day 2 replaces coordination slot with a second developer (got %d devs)" % day2_devs)
	_check(company.assign_admin_duty(coord_emp, &""), "coordinator reassigned to NONE")
	var day2_none_admins := company.get_candidates().filter(func(c: Dictionary) -> bool:
		return c["role"] == CompanyState.ROLE_ADMINISTRATIVE)
	_check(day2_none_admins.size() == 1 and String(day2_none_admins[0]["id"]).contains("experto_parecer_productivo"),
		"coordinator with NONE duty still stays hidden and acquisition stays offered")

	var acq_emp: StringName = company.hire(acq_id)
	_check(acq_emp != &"", "acquisition role hired")
	_check(company.assign_admin_duty(acq_emp, &"crews"), "acquisition expert reassigned to crews duty")
	# Save/load preserves archetype_id across duty reassignments.
	var reassigned_save: Dictionary = company.to_save()
	var reloaded_ent: CompanyState = _new_company(100000, &"enterprise")
	_check(reloaded_ent.from_save(reassigned_save), "enterprise save with archetype_id loads")
	company = reloaded_ent

	# Day 3, both policy roles hired (even with swapped duties): 0 administrative + 3 rotating developers.
	company.advance_day(3)
	var day3: Array[Dictionary] = company.get_candidates()
	_check(day3.size() == 3, "Enterprise day 3 keeps 3 candidates, got %d" % day3.size())
	var day3_devs: int = 0
	for c: Dictionary in day3:
		if c["role"] == CompanyState.ROLE_DEVELOPMENT:
			day3_devs += 1
	_check(day3_devs == 3, "day 3 fills all 3 slots with developers (got %d)" % day3_devs)
	# All 3 developer slots on day 3 can be hired, then the list is empty.
	for c: Dictionary in day3:
		_check(company.hire(c["id"]) != &"", "Enterprise day 3 developer %s is hireable" % c["id"])
	_check(company.get_candidates().is_empty(), "after hiring all 3 candidates today's list is empty")

	# Firing coordination restores the coordination slot on the next day.
	_check(company.fire(coord_emp), "coordination employee fired")
	company.advance_day(4)
	var day4: Array[Dictionary] = company.get_candidates()
	_check(day4.size() == 3, "Enterprise day 4 keeps 3 candidates")
	var coord_back: bool = day4.any(func(c: Dictionary) -> bool: return String(c["id"]).contains("coordinador_reuniones"))
	_check(coord_back, "firing coordination restores it to the candidate pool")

	# v1.0.0 employee record without archetype_id still loads cleanly.
	var legacy_arch_save: Dictionary = company.to_save()
	for emp_record: Dictionary in legacy_arch_save["employees"].values():
		emp_record.erase("archetype_id")
	var legacy_ent: CompanyState = _new_company(100000, &"enterprise")
	_check(legacy_ent.from_save(legacy_arch_save), "v1.0.0 employee records without archetype_id load")


## T-419 handoff A06-021: seeded Startup candidate pools vary by day and hired
## employees are distinct (unique display names + seeded +/-10% attribute jitter),
## while v1.0.0 saves without run_seed load cleanly.
func _test_seeded_startup_candidates_vary_and_avoid_clones() -> void:
	_check(is_equal_approx(CompanyState.CANDIDATE_ATTRIBUTE_JITTER, 0.10), "candidate attribute jitter is 10 %")
	var company: CompanyState = _new_company(100000, &"startup")
	company.set_run_seed(1337)
	for i in 6:
		company.add_station(StringName("desk_%d" % i), OFFICE)

	var seen_signatures: Dictionary = {}
	var hired_names: Dictionary = {}
	var hired_attr_sets: Dictionary = {}
	for day in range(1, 6):
		if day > 1:
			company.advance_day(day)
		var daily: Array[Dictionary] = company.get_candidates()
		_check(daily.size() == 3, "seeded Startup day %d has 3 candidates" % day)
		var sig_parts: PackedStringArray = []
		for c: Dictionary in daily:
			sig_parts.append("%s:%s:%s" % [c["display_name"], c["level"], str(c["attributes"])])
		seen_signatures["|".join(sig_parts)] = true
		var emp_id: StringName = company.hire(daily[0]["id"])
		_check(emp_id != &"", "hired seeded candidate on day %d" % day)
		var emp: Dictionary = _employee(company, emp_id)
		_check(emp["attributes"] == daily[0]["attributes"], "hired employee keeps candidate card attributes")
		_check(not hired_names.has(emp["display_name"]),
			"hired employee display_name '%s' is unique" % emp["display_name"])
		hired_names[emp["display_name"]] = true
		hired_attr_sets[str(emp["attributes"])] = true
	_check(seen_signatures.size() >= 3, "Startup candidate pool varies across days (saw %d distinct days)" % seen_signatures.size())
	_check(hired_attr_sets.size() >= 3, "hires are not identical attribute clones (saw %d distinct sets)" % hired_attr_sets.size())

	# Same run seed reproduces identical day 1 candidates, and hiring slot 0 leaves
	# the remaining candidates' display names unchanged.
	var twin_a: CompanyState = _new_company(100000, &"startup")
	twin_a.set_run_seed(4242)
	twin_a.add_station(&"desk_0", OFFICE)
	var twin_b: CompanyState = _new_company(100000, &"startup")
	twin_b.set_run_seed(4242)
	var before_hire: Array[Dictionary] = twin_a.get_candidates()
	_check(before_hire == twin_b.get_candidates(), "same run_seed produces deterministic candidates")
	_check(twin_a.hire(before_hire[0]["id"]) != &"", "setup: hire first seeded candidate")
	var after_hire: Array[Dictionary] = twin_a.get_candidates()
	_check(after_hire.size() == 2 and after_hire[0]["display_name"] == before_hire[1]["display_name"]
		and after_hire[1]["display_name"] == before_hire[2]["display_name"],
		"hiring one candidate does not shift remaining candidates' display names")

	# Save round-trip preserves run_seed; v1.0.0 save without run_seed loads cleanly.
	var saved: Dictionary = company.to_save()
	_check(saved.get("run_seed") == 1337, "to_save stores run_seed")
	var restored: CompanyState = _new_company(100000, &"startup")
	_check(restored.from_save(saved) and restored.get_run_seed() == 1337, "from_save restores run_seed")
	var legacy: Dictionary = saved.duplicate(true)
	legacy.erase("run_seed")
	var legacy_company: CompanyState = _new_company(100000, &"startup")
	legacy_company.set_run_seed(999)
	_check(legacy_company.from_save(legacy) and legacy_company.get_run_seed() == CompanyState.NO_RUN_SEED,
		"v1.0.0 save without run_seed loads with NO_RUN_SEED")


func _test_employee_works_inside_the_workday() -> void:
	var company: CompanyState = _staffed_company()
	company.assign(&"employee_1", _active_project())
	company.set_player_room(OFFICE)

	company.advance_hour(9)
	_check(_contracts.get_work_done(PROJECT) == 0.0, "08:00 to 09:00 adds nothing")
	_check(_employee(company)["status"] == &"working", "at 09:00 the junior is working")
	company.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 4.4), "an observed junior adds 4 x 1.1")
	_hours(company, range(11, 19))
	# Shipped employee_vitals_config.tres: +25% experience cap at 40 h (+0.625%/h).
	# Sum of 4.4 * (1 + 0.00625 * h) for h=0..8 = 40.59; +0.5 h at h=9 = 42.91375.
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 40.59),
		"09:00 to 18:00 adds 9 hours with shipped experience curve (40.59)")
	company.advance_hour(19)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 42.91375), "discipline 0.75 leaves at 18:30 (42.91375)")
	_check(_employee(company)["status"] == &"off_shift", "after 18:30 the junior is off shift")
	_hours(company, [20, 21, 22, 23, 0, 1, 2, 3, 4])
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 42.91375), "from 19:01 nobody adds work")


## Both office modes share WORK_START_MINUTE = 09:00 (BAL-D6, OQ-34, T-415).
## Between 08:00 and 09:00 employees are off shift and produce zero work.
func _test_physical_office_workday_starts_at_nine() -> void:
	_check(CompanyState.WORK_START_MINUTE == 9 * 60, "WORK_START_MINUTE is 09:00 (540)")
	var company: CompanyState = _new_company(100000)
	company.use_physical_offices()
	company.add_station(&"desk_unit_0", &"startup_f0_front")
	company.sync_workstations({&"desk_unit_0": &"startup_f0_front"})
	var emp: StringName = company.hire(_candidate(company, &"junior"))
	_check(company.assign_workstation(emp, &"desk_unit_0"), "setup: junior seated")
	_check(company.deposit_pay(emp, int(_employee(company, emp)["salary"])), "setup: pay box funded")
	_check(company.change_tool(&"desk_unit_0", 1), "setup: tool tier I bought")
	var project: StringName = _active_project()
	_check(company.assign(emp, project), "setup: project assigned")

	_check(_employee(company, emp)["status"] == CompanyState.STATUS_OFF_SHIFT, "physical 08:00 is off_shift")
	company.advance_work_to(8 * 60 + 30)
	_check(_employee(company, emp)["status"] == CompanyState.STATUS_OFF_SHIFT, "physical 08:30 is off_shift")
	_check(_contracts.get_work_done(project) == 0.0, "physical 08:00-08:30 adds no work")
	company.advance_work_to(CompanyState.WORK_START_MINUTE)
	_check(_employee(company, emp)["status"] == CompanyState.STATUS_WORKING, "physical 09:00 is working")
	_check(_contracts.get_work_done(project) == 0.0, "physical 08:00-09:00 adds no work")
	company.advance_work_to(10 * 60)
	_check(_employee(company, emp)["status"] == CompanyState.STATUS_WORKING, "physical 10:00 is working")
	_check(_contracts.get_work_done(project) > 0.0, "physical 09:00-10:00 adds work")


## Departure thresholds match OQ-34 exactly (T-519, A06-023):
## <20 -> 17:00, >=20 -> 17:30, >=40 -> 18:00, >=60 -> 18:30, >=80 -> 19:00.
func _test_departure_times_follow_oq34_thresholds() -> void:
	_check(CompanyState.EARLIEST_DEPARTURE_MINUTE == 17 * 60, "earliest departure is 17:00")
	_check(CompanyState.DEPARTURE_STEP_MINUTES == 30, "departure step is 30 min")
	_check(CompanyState.DEPARTURE_STEPS == 4, "4 departure steps reach 19:00")
	_check(CompanyState.DEPARTURE_DISCIPLINE_STEP == 20, "each step spans 20 discipline points")
	var cases: Array[Dictionary] = [
		{"discipline": 0.00, "expected": 17 * 60},
		{"discipline": 0.19, "expected": 17 * 60},
		{"discipline": 0.20, "expected": 17 * 60 + 30},
		{"discipline": 0.39, "expected": 17 * 60 + 30},
		{"discipline": 0.40, "expected": 18 * 60},
		{"discipline": 0.59, "expected": 18 * 60},
		{"discipline": 0.60, "expected": 18 * 60 + 30},
		{"discipline": 0.79, "expected": 18 * 60 + 30},
		{"discipline": 0.80, "expected": 19 * 60},
		{"discipline": 1.00, "expected": 19 * 60},
	]
	var company: CompanyState = _staffed_company()
	for case_data: Dictionary in cases:
		var saved: Dictionary = company.to_save()
		saved["employees"][&"employee_1"]["discipline"] = case_data["discipline"]
		_check(company.from_save(saved), "setup: load discipline %.2f" % case_data["discipline"])
		var departure: int = int(_employee(company)["departure_minute"])
		_check(departure == int(case_data["expected"]),
			"discipline %.2f leaves at %d min (expected %d)" % [
				case_data["discipline"], departure, int(case_data["expected"]),
			])


## A project with no work left no longer needs development, so its developer
## reports idle for the rest of the shift instead of working (T-112).
func _test_finished_project_leaves_the_employee_idle() -> void:
	var company: CompanyState = _staffed_company()
	company.assign(&"employee_1", _active_project(6.0))
	company.set_player_room(OFFICE)
	company.advance_hour(10)
	_check(_employee(company)["status"] == &"working", "a project with work left keeps the developer working")
	_hours(company, range(11, 19))
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 6.0), "the project stops at its required work")
	_check(_employee(company)["status"] == &"idle", "a finished project leaves the developer idle at 18:00")


func _test_precise_work_advancement_is_idempotent() -> void:
	var company: CompanyState = _staffed_company()
	company.assign(&"employee_1", _active_project())
	company.set_player_room(OFFICE)
	company.advance_work_to(570.0)
	var progressed: float = _contracts.get_work_done(PROJECT)
	_check(is_equal_approx(progressed, 2.2), "30 precise minutes add half an observed hour")
	company.advance_hour(10)
	# Second half-hour runs at 0.5 h experience (x1.003125): 2.2 + 2.206875 = 4.406875.
	# Next hour at 1.0 h experience runs at 4.4 * 1.00625 = 4.4275 u/h.
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 4.406875),
		"legacy hour call adds only unprocessed time (4.406875)")
	company.advance_work_to(570.0)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 4.406875),
		"replaying a minute is idempotent")
	_check(is_equal_approx(company.estimate_project_hours(&"employee_1", PROJECT),
		_contracts.get_remaining_work(PROJECT) / 4.4275),
		"estimate reports remaining focused hours at 4.4275 u/h")

	var late_assignment: CompanyState = _staffed_company()
	late_assignment.set_player_room(OFFICE)
	late_assignment.advance_work_to(570.0)
	late_assignment.assign(&"employee_1", _active_project())
	late_assignment.advance_work_to(600.0)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 2.2), "assignment does not receive retroactive time")

	var dependency: CompanyState = _staffed_company()
	dependency.set_player_room(HALL)
	dependency.assign(&"employee_1", _active_project(20.0))
	_check(is_equal_approx(dependency.estimate_project_hours(&"employee_1", PROJECT), 5.0),
		"focused junior estimates 5 hours")
	var saved: Dictionary = dependency.to_save()
	saved["employees"][&"employee_1"]["scrolltok"] = 0.8
	_check(dependency.from_save(saved), "high-dependency junior state loads")
	# BAL-D5 A: unobserved focused employees always use OQ-39 factor 1.0 regardless of ScrollTok dependence.
	_check(is_equal_approx(dependency.estimate_project_hours(&"employee_1", PROJECT), 5.0),
		"high-dependency unobserved junior still estimates 5 hours when focused")
	dependency.advance_work_to(600.0)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 4.0),
		"high-dependency unobserved junior progresses at full 1.0 rate when focused")

	var buff_company: CompanyState = _staffed_company()
	buff_company.assign(&"employee_1", _active_project())
	var buff_save: Dictionary = buff_company.to_save()
	buff_save["employees"][&"employee_1"]["rumination_buff_hours"] = 2
	_check(buff_company.from_save(buff_save), "active buff state loads")
	buff_company.set_player_room(OFFICE)
	buff_company.advance_work_to(542.0)
	# T-418 (A06-028): the buff drains with elapsed game time, so two minutes cost two minutes.
	_check(is_equal_approx(buff_company.to_save()["employees"][&"employee_1"]["rumination_buff_hours"], 2.0 - 2.0 / 60.0),
		"a fractional frame advance consumes only the elapsed buff time")
	buff_company.advance_work_to(600.0)
	_check(is_equal_approx(buff_company.to_save()["employees"][&"employee_1"]["rumination_buff_hours"], 1.0),
		"one completed work hour consumes one buff hour")


## BAL-D5 A / T-407: output uses work_units_per_hour with productivity
## normalised per level (no double level multiplier) and OQ-39 factors only.
func _test_level_scale_and_no_high_dependency_penalty() -> void:
	var company: CompanyState = _new_company(100000, &"enterprise")
	company.advance_day(2)
	company.add_station(&"desk_1", OFFICE)
	company.change_tool(&"desk_1", 1)
	var senior_candidate: StringName = _candidate(company, &"senior")
	_check(senior_candidate != &"", "setup: Enterprise offers a senior developer")
	var senior: StringName = company.hire(senior_candidate)
	_check(senior != &"", "setup: the senior is hired")
	var project: StringName = _active_project(90.0)
	_check(is_equal_approx(company.estimate_offer_hours(senior, 90.0), 10.0),
		"nominal senior rate at tool I is 9.0 u/h (90 u -> 10 h)")
	company.assign(senior, project)
	company.set_player_room(HALL)
	_distracted = false
	_check(is_equal_approx(company.estimate_project_hours(senior, project), 10.0),
		"unobserved focused senior estimates 10 hours for 90 units")
	company.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(project), 9.0),
		"unobserved focused senior hour at tool I equals 9.0 (got %.3f)" % _contracts.get_work_done(project))

	company.set_player_room(OFFICE)
	company.advance_hour(11)
	# Hour 11 at 1 h exp (x1.00625): 9.0 + 9.9 * 1.00625 = 18.961875.
	_check(is_equal_approx(_contracts.get_work_done(project), 18.961875),
		"observed senior hour at tool I at 1 h exp totals 18.961875")

	company.set_player_room(HALL)
	_distracted = true
	company.advance_hour(12)
	# Hour 12 at 2 h exp (x1.0125): 18.961875 + 0.9 * 1.0125 = 19.873125.
	_check(is_equal_approx(_contracts.get_work_done(project), 19.873125),
		"distracted senior hour at tool I at 2 h exp totals 19.873125")

	# Intermediate archetypes normalize productivity against 0.55 with no extra level factor,
	# and scrolltok >= 0.8 applies factor 1.0 when unobserved and focused.
	var startup: CompanyState = _new_company(100000, &"startup")
	startup.add_station(&"desk_1", OFFICE)
	startup.add_station(&"desk_2", OFFICE)
	startup.change_tool(&"desk_1", 1)
	startup.change_tool(&"desk_2", 1)
	var coord_candidate: StringName = &""
	var expert_candidate: StringName = &""
	for candidate: Dictionary in startup.get_candidates():
		if String(candidate["id"]).contains("coordinador_reuniones"):
			coord_candidate = candidate["id"]
		elif String(candidate["id"]).contains("experto_parecer_productivo"):
			expert_candidate = candidate["id"]
	_check(coord_candidate != &"" and expert_candidate != &"", "setup: Startup offers both intermediate archetypes")
	var coord: StringName = startup.hire(coord_candidate, &"desk_1")
	var expert: StringName = startup.hire(expert_candidate, &"desk_2")
	_contracts.add_offer({"id": &"proj_coord", "client_id": &"client_a", "work_required": 100.0, "agreed_price": 1000, "deadline_days": 6})
	_contracts.accept(&"proj_coord", 1)
	_contracts.add_offer({"id": &"proj_expert", "client_id": &"client_a", "work_required": 100.0, "agreed_price": 1000, "deadline_days": 6})
	_contracts.accept(&"proj_expert", 1)
	startup.assign(coord, &"proj_coord")
	startup.assign(expert, &"proj_expert")
	startup.set_player_room(HALL)
	_distracted = false
	startup.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(&"proj_coord"), 6.0 * (0.6 / 0.55)),
		"unobserved coordinator adds 6.0 x (0.6 / 0.55) with no extra level factor")
	_check(is_equal_approx(_contracts.get_work_done(&"proj_expert"), 6.0 * (0.5 / 0.55)),
		"unobserved focused high-dependency expert adds 6.0 x (0.5 / 0.55) with factor 1.0")


## BAL-D5 A / T-408: working hours never apply a per-tier quality bonus;
## employee quality changes happen solely through the OQ-38 day-close effect.
func _test_employee_work_hours_do_not_add_tier_quality_bonus() -> void:
	var company: CompanyState = _new_company(100000, &"enterprise")
	company.use_physical_offices()
	company.add_station(&"desk_unit_0", &"enterprise_f0_front")
	company.sync_workstations({&"desk_unit_0": &"enterprise_f0_front"})
	company.change_tool(&"desk_unit_0", 4)
	company.advance_day(2)
	var senior_candidate: StringName = _candidate(company, &"senior")
	_check(senior_candidate != &"", "setup: Enterprise offers a senior for tier quality test")
	var senior: StringName = company.hire(senior_candidate)
	_check(senior != &"" and company.assign_workstation(senior, &"desk_unit_0"),
		"setup: senior seated at physical tier IV desk")
	_check(company.deposit_pay(senior, int(_employee(company, senior)["salary"])),
		"setup: senior pay box funded")
	var project: StringName = _active_project(5000.0)
	_check(company.assign(senior, project), "setup: senior assigned to project")
	company.set_player_room(&"enterprise_f0_front")
	# Quality starts at 100 and clamps there (OQ-52 amended in 1.1), so lower it
	# first to leave room for the +1 the calm senior adds at day close.
	_check(_contracts.apply_quality_delta(project, -5.0), "setup: project quality lowered below 100")
	var starting_quality: float = _contracts.get_quality(project)

	_hours(company, range(10, 15))
	_check(_contracts.get_work_done(project) > 0.0, "setup: senior produced work at tier IV")
	_check(is_equal_approx(_contracts.get_quality(project), starting_quality),
		"working hours at tool tier IV leave project quality unchanged (got %.3f vs %.3f)" % [
			_contracts.get_quality(project), starting_quality,
		])

	company.advance_day(3)
	_check(is_equal_approx(_contracts.get_quality(project), starting_quality + 1.0),
		"day close applies only the OQ-38 calm-senior +1 quality delta (got %.3f vs %.3f)" % [
			_contracts.get_quality(project), starting_quality + 1.0,
		])


## T-505 / T-406 (VIB-022, OQ-19): station computer equipment_factor scales
## employee output and estimates; unrecognised or missing computers fall back to 1.0.
func _test_station_computer_equipment_factor_and_fallback() -> void:
	_check(CompanyState.computer_tier_for_product(&"computer_basic_laptop") == 1, "laptop resolves to tier 1")
	_check(CompanyState.computer_tier_for_product(&"computer_desktop") == 2, "desktop resolves to tier 2")
	_check(CompanyState.computer_tier_for_product(&"computer_workstation") == 3, "workstation resolves to tier 3")
	_check(CompanyState.computer_tier_for_product(&"computer_high_end_tower") == 4, "tower resolves to tier 4")
	_check(CompanyState.computer_tier_for_product(&"unknown_computer") == 1, "unknown product falls back to tier 1")
	_check(is_equal_approx(CompanyState.computer_equipment_factor_for_product(&"unknown_computer"), 1.0),
		"unknown product falls back to equipment_factor 1.0")

	var company: CompanyState = _staffed_company(1)
	_check(is_equal_approx(company.get_station_equipment_factor(&"desk_1"), 1.0),
		"station without explicit computer defaults to 1.0")
	_check(not company.set_station_computer(&"missing_desk", &"computer_workstation"),
		"setting computer on unknown station is rejected")
	_check(company.set_station_computer(&"desk_1", &"computer_workstation"),
		"workstation assigned to desk_1")
	_check(company.get_station_computer_tier(&"desk_1") == 3, "desk_1 reports computer tier 3")
	_check(is_equal_approx(company.get_station_equipment_factor(&"desk_1"), 1.5),
		"workstation equipment_factor is 1.5")

	var project: StringName = _active_project(120.0)
	_check(is_equal_approx(company.estimate_offer_hours(&"employee_1", 120.0), 20.0),
		"junior on workstation (4 x 1.5 = 6 u/h) estimates 20 h for 120 u")
	company.assign(&"employee_1", project)
	company.set_player_room(HALL)
	_check(is_equal_approx(company.estimate_project_hours(&"employee_1", project), 20.0),
		"assigned project estimate includes workstation factor 1.5")
	company.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(project), 4.0 * 1.5),
		"unobserved junior hour on workstation adds 1.5x laptop work (got %.3f)" % _contracts.get_work_done(project))

	# Save round-trip keeps station_computers; v1.0.0 save without it falls back to 1.0.
	var saved: Dictionary = _round_trip(company.to_save())
	var restored: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(restored.from_save(saved), "save with station_computers loads")
	_check(is_equal_approx(restored.get_station_equipment_factor(&"desk_1"), 1.5),
		"restored save keeps workstation equipment_factor")

	var legacy: Dictionary = saved.duplicate(true)
	legacy.erase("station_computers")
	var v1: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(v1.from_save(legacy), "v1.0.0 save without station_computers loads")
	_check(is_equal_approx(v1.get_station_equipment_factor(&"desk_1"), 1.0),
		"v1.0.0 save without station_computers defaults to basic laptop 1.0")

	_check(company.set_station_computer(&"desk_1", &"unrecognised_box"),
		"unrecognised product id is accepted and falls back safely")
	_check(is_equal_approx(company.get_station_equipment_factor(&"desk_1"), 1.0),
		"unrecognised computer falls back to 1.0")


## GDD-D3 / T-515 (EMP-010, EMP-011): experience raises work per hour up to
## the +25% cap at 40 hours, stress >= 70 applies x0.9, sleep is display-only,
## idle admins gain 0 experience, and estimate_project_hours matches _work.
func _test_experience_and_wellbeing_in_productivity_formula() -> void:
	# 1. Experience raises work per hour up to +25% at 40 hours and caps there.
	for case_data: Dictionary in [
		{"exp": 0.0, "expected": 4.0, "label": "0 h experience -> 1.00x (4.0)"},
		{"exp": 20.0, "expected": 4.5, "label": "20 h experience -> 1.125x (4.5)"},
		{"exp": 40.0, "expected": 5.0, "label": "40 h experience -> 1.25x cap (5.0)"},
		{"exp": 100.0, "expected": 5.0, "label": "100 h experience stays capped at 1.25x (5.0)"},
	]:
		var company: CompanyState = _staffed_company(1)
		var project: StringName = _active_project(100.0)
		company.assign(&"employee_1", project)
		var saved: Dictionary = company.to_save()
		saved["employees"][&"employee_1"]["experience"] = case_data["exp"]
		_check(company.from_save(saved), "setup: load experience %.1f" % case_data["exp"])
		company.set_player_room(HALL)
		company.advance_hour(10)
		_check(is_equal_approx(_contracts.get_work_done(project), case_data["expected"]),
			"%s (got %.3f)" % [case_data["label"], _contracts.get_work_done(project)])

	# 2. Idle administrative employee gains 0 experience over a full workday.
	var ent: CompanyState = _new_company(100000, &"enterprise")
	ent.add_station(&"desk_1", OFFICE)
	var admin_candidate: StringName = &""
	for candidate: Dictionary in ent.get_candidates():
		if candidate["role"] == CompanyState.ROLE_ADMINISTRATIVE:
			admin_candidate = candidate["id"]
			break
	_check(admin_candidate != &"", "setup: Enterprise offers an administrative candidate")
	var admin: StringName = ent.hire(admin_candidate, &"desk_1")
	_check(ent.assign_admin_duty(admin, &""), "setup: admin has no duty assigned (idle)")
	ent.set_player_room(OFFICE)
	_hours(ent, range(10, 19))
	_check(is_equal_approx(ent.get_employee_experience(admin), 0.0),
		"idle admin gains 0 experience over a workday (got %.3f)" % ent.get_employee_experience(admin))

	# 3. Stress >= 70 applies wellbeing factor x0.9; stress < 70 and high sleep stay x1.0.
	var calm: CompanyState = _staffed_company(1)
	var calm_proj: StringName = _active_project(100.0)
	calm.assign(&"employee_1", calm_proj)
	var calm_save: Dictionary = calm.to_save()
	calm_save["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 0.69
	calm_save["employees"][&"employee_1"]["vitals"]["bars"][&"sleep"] = 0.95
	_check(calm.from_save(calm_save), "setup: load stress 69 / sleep 95")
	calm.set_player_room(HALL)
	calm.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(calm_proj), 4.0),
		"stress 69 and sleep 95 keep 1.0 wellbeing factor (got %.3f)" % _contracts.get_work_done(calm_proj))

	var stressed: CompanyState = _staffed_company(1)
	var stressed_proj: StringName = _active_project(100.0)
	stressed.assign(&"employee_1", stressed_proj)
	var stressed_save: Dictionary = stressed.to_save()
	stressed_save["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 0.70
	_check(stressed.from_save(stressed_save), "setup: load stress 70")
	stressed.set_player_room(HALL)
	stressed.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(stressed_proj), 4.0 * 0.9),
		"stress 70 applies 0.9 wellbeing factor (got %.3f)" % _contracts.get_work_done(stressed_proj))

	# 4. Shared rate function: estimate_project_hours matches _work with all factors combined.
	var combined: CompanyState = _staffed_company(1)
	_check(combined.set_station_computer(&"desk_1", &"computer_workstation"), "setup: workstation x1.5")
	var combined_proj: StringName = _active_project(100.0)
	combined.assign(&"employee_1", combined_proj)
	var combined_save: Dictionary = combined.to_save()
	combined_save["employees"][&"employee_1"]["experience"] = 20.0
	combined_save["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 0.75
	_check(combined.from_save(combined_save), "setup: load combined state")
	combined.set_player_room(OFFICE)
	var expected_rate: float = 4.0 * 1.0 * 1.5 * 1.0 * 1.125 * 0.9 * 1.1
	var eta: float = combined.estimate_project_hours(&"employee_1", combined_proj)
	_check(is_equal_approx(eta, 100.0 / expected_rate),
		"estimate_project_hours uses all six factors (got %.4f vs %.4f)" % [eta, 100.0 / expected_rate])
	combined.advance_hour(10)
	var worked: float = _contracts.get_work_done(combined_proj)
	_check(is_equal_approx(worked, expected_rate),
		"_work matches estimate_project_hours rate (worked=%.4f vs rate=%.4f)" % [worked, expected_rate])


## Literal-number pins for estimate_offer_hours (nominal rate):
## includes experience and equipment factor, and intentionally ignores transient
## stress >= 70 so policies do not reject offers over a temporary stress spike.
func _test_estimate_offer_hours_experience_equipment_and_stress() -> void:
	var company: CompanyState = _staffed_company(1)
	# Junior base 4.0 u/h on basic laptop (x1.0) at 20 h experience (x1.125) -> 4.5 u/h.
	var saved: Dictionary = company.to_save()
	saved["employees"][&"employee_1"]["experience"] = 20.0
	_check(company.from_save(saved), "setup: load junior with 20 h experience")
	_check(is_equal_approx(company.estimate_offer_hours(&"employee_1", 90.0), 20.0),
		"20 h experience (4.5 u/h): 90 units estimate exactly 20.0 hours")

	# At 40 h experience cap (x1.25) -> 5.0 u/h.
	saved["employees"][&"employee_1"]["experience"] = 40.0
	_check(company.from_save(saved), "setup: load junior at 40 h experience cap")
	_check(is_equal_approx(company.estimate_offer_hours(&"employee_1", 100.0), 20.0),
		"40 h experience cap (5.0 u/h): 100 units estimate exactly 20.0 hours")

	# Workstation (x1.5) + 20 h experience (x1.125) -> 6.75 u/h nominal -> 121.5 u = 18.0 h.
	saved["employees"][&"employee_1"]["experience"] = 20.0
	_check(company.from_save(saved), "setup: restore 20 h experience")
	_check(company.set_station_computer(&"desk_1", &"computer_workstation"), "setup: workstation x1.5")
	_check(is_equal_approx(company.estimate_offer_hours(&"employee_1", 121.5), 18.0),
		"workstation x1.5 + 20 h experience (6.75 u/h): 121.5 units estimate exactly 18.0 hours")

	# Stress >= 70 is intentionally ignored by nominal estimate_offer_hours (stays 18.0 h),
	# while assigned estimate_project_hours reflects the x0.9 stress penalty (6.075 u/h -> 20.0 h).
	var stressed_save: Dictionary = company.to_save()
	stressed_save["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 0.70
	_check(company.from_save(stressed_save), "setup: load stress 70 on workstation junior")
	_check(is_equal_approx(company.estimate_offer_hours(&"employee_1", 121.5), 18.0),
		"estimate_offer_hours intentionally ignores stress >= 70 (stays 18.0 hours)")
	var project: StringName = _active_project(121.5)
	_check(company.assign(&"employee_1", project), "setup: assign stressed junior")
	company.set_player_room(HALL)
	_check(is_equal_approx(company.estimate_project_hours(&"employee_1", project), 20.0),
		"estimate_project_hours applies x0.9 stress penalty (6.075 u/h -> 20.0 hours)")


func _test_no_work_without_project_tool_or_shift() -> void:
	var idle: CompanyState = _staffed_company()
	_active_project()
	_hours(idle, range(9, 19))
	_check(_contracts.get_work_done(PROJECT) == 0.0, "without a project the employee adds 0")
	_check(_employee(idle)["status"] == &"idle", "without a project the employee is idle")

	var untooled: CompanyState = _new_company(1000)
	untooled.add_station(&"desk_1", OFFICE)
	untooled.hire(_candidate(untooled, &"junior"))
	untooled.assign(&"employee_1", _active_project())
	untooled.advance_hour(10)
	_check(_contracts.get_work_done(PROJECT) == 0.0, "a station in contingency adds 0 (OQ-03)")
	_check(_employee(untooled)["status"] == &"idle", "an employee without a tool is idle")

	var early: CompanyState = _staffed_company()
	early.assign(&"employee_1", _active_project())
	early.advance_hour(9)
	_check(_contracts.get_work_done(PROJECT) == 0.0, "before 09:00 the employee adds 0")


func _test_distraction_and_startle() -> void:
	var company: CompanyState = _staffed_company()
	company.assign(&"employee_1", _active_project())
	company.set_player_room(HALL)
	_distracted = true
	company.advance_hour(9)
	company.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 0.4), "a distracted junior adds 4 x 0.1")
	_check(_employee(company)["status"] == &"distracted", "the team view shows the distraction")

	company.set_player_room(OFFICE)
	_check(not company.startle_employee(&"employee_999"), "an unknown employee cannot be startled")
	_check(company.startle_employee(&"employee_1"), "the player walking up startles the employee")
	_check(_employee(company)["status"] == &"working", "the startle returns the employee to work")
	company.advance_hour(11)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 0.4 + 4.4), "observed again it adds 4 x 1.1")

	_distracted = false
	company.set_player_room(HALL)
	company.advance_hour(12)
	# Hour 10 distracted (0.4, 0 exp) + hour 11 observed (4.4, -> 1 h exp)
	# + hour 12 unobserved at 1 h exp (4.0 * 1.00625 = 4.025) = 8.825.
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 8.825),
		"unobserved and focused at 1 h exp totals 8.825")


func _test_payroll_once_and_before_renewals() -> void:
	var company: CompanyState = _new_company(10000)
	company.add_station(&"desk_1", OFFICE)
	company.add_station(&"desk_2", OFFICE)
	company.hire(_candidate(company, &"junior"))
	company.hire(company.get_candidates()[0]["id"])
	var payroll: int = 0
	for employee in company.get_employees():
		payroll += employee["salary"]

	company.advance_day(2)
	_check(_economy.get_balance() == 10000 - payroll, "the day change charges the payroll once")
	company.advance_day(2)
	company.advance_day(1)
	_check(_economy.get_balance() == 10000 - payroll, "replaying a day charges nothing")
	var reloaded: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(reloaded.from_save(_round_trip(company.to_save())), "the save loads")
	reloaded.advance_day(2)
	_check(_economy.get_balance() == 10000 - payroll, "a reload on the same day charges nothing")

	# 200 lucas cover the renewal of 80 alone, but not after a payroll of 150.
	var tight: CompanyState = _new_company(4 * 150 + 200)
	tight.add_player_station(&"laptop", HOME)
	tight.add_station(&"desk_1", OFFICE)
	tight.hire(_candidate(tight, &"junior"))
	for day in range(2, 6):
		tight.advance_day(day)
	_check(_economy.get_balance() == 200, "four days of junior payroll leave 200")
	tight.advance_day(6)
	_check(tight.get_tool_tier(&"laptop") == 0, "payroll goes first and leaves the renewal unpaid")
	_check(_economy.get_balance() == 50, "only the payroll was charged")


func _test_resignation_keeps_work_and_frees_station() -> void:
	var company: CompanyState = _staffed_company()
	company.add_station(&"desk_2", OFFICE)
	company.change_tool(&"desk_2", 1)
	company.hire(company.get_candidates()[0]["id"])
	company.assign(&"employee_2", _active_project())
	company.set_player_room(OFFICE)
	company.advance_hour(10)
	var done: float = _contracts.get_work_done(PROJECT)
	_check(done > 0.0, "the second hire worked on the project")
	_economy.charge_obligation(_economy.get_balance() + 1, &"test_debt")

	company.advance_day(2)
	_check(_resigned.is_empty(), "the first negative day keeps everybody")
	company.advance_day(3)
	_check(_resigned == [&"employee_2"], "the second negative day: the last hire resigns")
	_check(_contracts.get_work_done(PROJECT) == done, "the resignation keeps the work done")
	_check(_station(company, &"desk_2")["free"], "the resignation frees the station")
	_check(company.get_employees().size() == 1, "the first hire stays")


## Physical-office pay boxes (GDD-D1, ECO-014, OQ-04): when multiple seated
## employees stay unpaid across day changes, only the most recently hired unpaid
## employee resigns per day, keeping project work and freeing their station.
func _test_pay_box_resignation_newest_one_per_day() -> void:
	_check(CompanyState.PAY_BOX_WARNING_HOUR == 9, "pay-box warning fires at 09:00")
	_check(CompanyState.MAX_PAY_BOX_RESIGNATIONS_PER_DAY == 1, "at most 1 unpaid employee resigns per day")
	var company: CompanyState = _new_company(100000)
	company.use_physical_offices()
	company.add_station(&"desk_unit_0", &"startup_f0_front")
	company.add_station(&"desk_unit_1", &"startup_f0_front")
	company.sync_workstations({
		&"desk_unit_0": &"startup_f0_front",
		&"desk_unit_1": &"startup_f0_front",
	})
	var candidates: Array[Dictionary] = company.get_candidates()
	var emp_1: StringName = company.hire(candidates[0]["id"])
	var emp_2: StringName = company.hire(candidates[1]["id"])
	_check(company.assign_workstation(emp_1, &"desk_unit_0"), "first hire seated")
	_check(company.assign_workstation(emp_2, &"desk_unit_1"), "second hire seated")
	_check(company.change_tool(&"desk_unit_0", 1) and company.change_tool(&"desk_unit_1", 1), "tools active")
	# Both start unpaid on day 1; query lists both in hire order.
	var unpaid_day1: Array[Dictionary] = company.get_unpaid_pay_boxes()
	_check(unpaid_day1.size() == 2 and unpaid_day1[0]["id"] == emp_1 and unpaid_day1[1]["id"] == emp_2,
		"get_unpaid_pay_boxes lists seated unpaid employees in hire order, got %s" % [unpaid_day1])
	# Deposit 1 luca (less than salary) into newest employee's box to verify refund on resignation.
	_check(company.deposit_pay(emp_2, 1), "partial deposit accepted")
	var balance_before_resign: int = _economy.get_balance()

	# Unpaid day 1 (day change 1 -> 2): both marked missed, nobody resigns yet.
	company.advance_day(2)
	_check(_resigned.is_empty(), "first unpaid day change keeps both employees")
	_check(company.get_pay_box(emp_1)["missed"] == 2 and company.get_pay_box(emp_2)["missed"] == 2,
		"both boxes record missed day 2")

	# Unpaid day 2 (day change 2 -> 3): only the newest unpaid employee resigns.
	company.advance_day(3)
	_check(_resigned == [emp_2], "second unpaid day change resigns only newest unpaid (%s), got %s" % [emp_2, _resigned])
	_check(company.get_employees().size() == 1 and company.get_employees()[0]["id"] == emp_1,
		"older unpaid employee stays after day 2")
	_check(_station(company, &"desk_unit_1")["free"], "resigned employee's station is free")
	_check(_economy.get_balance() == balance_before_resign + 1, "partial pay-box balance is refunded")

	# Unpaid day 3 (day change 3 -> 4): the remaining unpaid employee resigns.
	company.advance_day(4)
	_check(_resigned == [emp_2, emp_1], "third unpaid day change resigns the remaining unpaid employee, got %s" % [_resigned])
	_check(company.get_employees().is_empty(), "no employees left after third unpaid day")
	_check(_station(company, &"desk_unit_0")["free"], "remaining station is free")


## Pay-box deposit returns specific failure reasons while keeping deposit_pay bool-compatible (T-315).
func _test_deposit_pay_reasons() -> void:
	var no_office: CompanyState = _new_company(500)
	no_office.add_station(&"desk_1", OFFICE)
	var no_office_emp: StringName = no_office.hire(no_office.get_candidates()[0]["id"], &"desk_1")
	_check(no_office.deposit_pay_with_reason(no_office_emp, 10) == CompanyState.DEPOSIT_REASON_NO_OFFICES,
		"non-physical mode reports no_physical_offices")
	_check(not no_office.deposit_pay(no_office_emp, 10), "bool wrapper returns false when offices disabled")

	var company: CompanyState = _new_company(50)
	company.use_physical_offices()
	company.add_station(&"desk_1", &"startup_f0_front")
	company.sync_workstations({&"desk_1": &"startup_f0_front"})
	var emp: StringName = company.hire(company.get_candidates()[0]["id"])
	_check(company.deposit_pay_with_reason(&"ghost", 10) == CompanyState.DEPOSIT_REASON_UNKNOWN_EMPLOYEE,
		"unknown employee reports unknown_employee")
	_check(company.deposit_pay_with_reason(emp, 0) == CompanyState.DEPOSIT_REASON_ZERO_AMOUNT,
		"zero amount reports zero_amount")
	_check(company.deposit_pay_with_reason(emp, -5) == CompanyState.DEPOSIT_REASON_ZERO_AMOUNT,
		"negative amount reports zero_amount")
	_check(company.deposit_pay_with_reason(emp, 10) == CompanyState.DEPOSIT_REASON_STATION_NOT_READY,
		"unseated employee reports station_not_ready")
	_check(company.assign_workstation(emp, &"desk_1"), "seat employee at ready desk")
	_check(company.deposit_pay_with_reason(emp, 100) == CompanyState.DEPOSIT_REASON_INSUFFICIENT_FUNDS,
		"amount above wallet reports insufficient_funds")
	_check(not company.deposit_pay(emp, 100), "bool wrapper returns false on insufficient funds")
	_check(company.deposit_pay_with_reason(emp, 10) == CompanyState.DEPOSIT_OK,
		"valid deposit returns DEPOSIT_OK")
	_check(company.deposit_pay(emp, 10), "bool wrapper returns true on valid deposit")


## Extreme-stress resignation at day change before overnight recovery (T-509,
## EMP-017, OQ-39): stress < 85 stays, 85..99 resigns at 50 % (injectable roll),
## 100 always resigns; project work_done is preserved and the station is freed.
func _test_stress_resignation_at_day_change() -> void:
	_check(is_equal_approx(CompanyState.STRESS_RESIGN_THRESHOLD, 85.0), "stress resignation starts at 85")
	_check(is_equal_approx(CompanyState.STRESS_RESIGN_CERTAIN_THRESHOLD, 100.0), "stress 100 resigns certainly")
	_check(is_equal_approx(CompanyState.STRESS_RESIGN_CHANCE, 0.5), "stress 85..99 resignation chance is 50 %")
	for physical: bool in [false, true]:
		var mode: String = "physical" if physical else "non-physical"
		var cases: Array[Dictionary] = [
			{"stress": 0.84, "roll": 0.0, "expect_resign": false, "label": "stress 84 stays"},
			{"stress": 0.85, "roll": 0.6, "expect_resign": false, "label": "stress 85 with roll 0.6 stays"},
			{"stress": 0.85, "roll": 0.4, "expect_resign": true, "label": "stress 85 with roll 0.4 resigns"},
			{"stress": 0.92, "roll": 0.99, "expect_resign": false, "label": "stress 92 with roll 0.99 stays"},
			{"stress": 0.92, "roll": 0.4, "expect_resign": true, "label": "stress 92 with roll 0.4 resigns"},
			{"stress": 1.00, "roll": 0.99, "expect_resign": true, "label": "stress 100 always resigns"},
		]
		for case_data: Dictionary in cases:
			var company: CompanyState
			var station_id: StringName
			var emp_id: StringName
			if physical:
				company = _new_company(100000)
				company.use_physical_offices()
				station_id = &"desk_unit_0"
				company.add_station(station_id, &"startup_f0_front")
				company.sync_workstations({station_id: &"startup_f0_front"})
				emp_id = company.hire(_candidate(company, &"junior"))
				_check(company.assign_workstation(emp_id, station_id), "%s setup: seated" % mode)
				var salary: int = int(_employee(company, emp_id)["salary"])
				_check(company.deposit_pay(emp_id, salary * 3), "%s setup: pay box funded" % mode)
				_check(company.change_tool(station_id, 1), "%s setup: tool tier I" % mode)
			else:
				company = _staffed_company(1)
				station_id = &"desk_1"
				emp_id = &"employee_1"
			var project: StringName = _active_project(100.0)
			_check(company.assign(emp_id, project), "%s setup: assigned" % mode)
			company.advance_hour(10)
			var done: float = _contracts.get_work_done(project)
			_check(done > 0.0, "%s setup: employee produced work" % mode)
			var saved: Dictionary = company.to_save()
			saved["employees"][emp_id]["vitals"]["bars"][&"stress"] = case_data["stress"]
			_check(company.from_save(saved), "%s setup: load stress %.2f" % [mode, case_data["stress"]])
			var roll_value: float = float(case_data["roll"])
			company.set_stress_resignation_roll(func() -> float: return roll_value)
			_resigned.clear()
			company.advance_day(2)
			var expect_resign: bool = bool(case_data["expect_resign"])
			if expect_resign:
				_check(_resigned == [emp_id], "%s (%s): resigned=%s" % [mode, case_data["label"], _resigned])
				_check(company.get_employees().is_empty(), "%s (%s): employee removed" % [mode, case_data["label"]])
				_check(_station(company, station_id)["free"], "%s (%s): station freed" % [mode, case_data["label"]])
				_check(is_equal_approx(_contracts.get_work_done(project), done),
					"%s (%s): work_done unchanged" % [mode, case_data["label"]])
			else:
				_check(_resigned.is_empty(), "%s (%s): stayed, resigned=%s" % [mode, case_data["label"], _resigned])
				_check(company.get_employees().size() == 1, "%s (%s): employee remains" % [mode, case_data["label"]])


## T-509 review fixes:
## 1. 85..99 stress resignation is deterministic across save/load per (run_seed, day, employee_id).
## 2. Multiple stressed employees all resign in one day change (independent of 1/day pay-box cap).
## 3. Pay-box resignation + stress resignation can happen on the same day with distinct reasons.
func _test_stress_resignation_deterministic_and_combined() -> void:
	# Find one run_seed that resigns and one that stays at stress 90 on day 2.
	var resign_seed: int = -1
	var stay_seed: int = -1
	for candidate_seed in range(1, 50):
		var probe: CompanyState = _staffed_company(1)
		probe.set_run_seed(candidate_seed)
		var saved_probe: Dictionary = probe.to_save()
		saved_probe["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 0.90
		_check(probe.from_save(saved_probe), "probe load")
		_resigned.clear()
		probe.advance_day(2)
		if _resigned == [&"employee_1"] and resign_seed == -1:
			resign_seed = candidate_seed
		elif _resigned.is_empty() and stay_seed == -1:
			stay_seed = candidate_seed
		if resign_seed != -1 and stay_seed != -1:
			break
	_check(resign_seed != -1 and stay_seed != -1,
		"seeded stress roll produces both resign (%d) and stay (%d) outcomes across seeds" % [resign_seed, stay_seed])

	# Reloading the saved 08:00 state produces the exact same outcome (never rerolls).
	for check_seed: int in [resign_seed, stay_seed]:
		var expect_resign: bool = check_seed == resign_seed
		var original: CompanyState = _staffed_company(1)
		original.set_run_seed(check_seed)
		var saved: Dictionary = original.to_save()
		saved["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 0.90
		for attempt in 3:
			var reloaded: CompanyState = _new_company(100000)
			_check(reloaded.from_save(saved), "reload %d succeeds" % attempt)
			_check(reloaded.get_run_seed() == check_seed, "run_seed preserved across reload")
			_resigned.clear()
			reloaded.advance_day(2)
			_check((_resigned == [&"employee_1"]) == expect_resign,
				"seed %d reload %d keeps deterministic outcome (expect_resign=%s, got=%s)" % [
					check_seed, attempt, expect_resign, _resigned,
				])

	# v1.0.0 save without run_seed loads with NO_RUN_SEED and stays deterministic across reloads.
	var legacy_src: CompanyState = _staffed_company(1)
	var legacy_save: Dictionary = legacy_src.to_save()
	legacy_save.erase("run_seed")
	legacy_save["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 0.90
	var first_legacy_outcome: Array[StringName] = []
	for attempt in 2:
		var loaded: CompanyState = _new_company(100000)
		loaded.set_run_seed(999)
		_check(loaded.from_save(legacy_save), "v1.0.0 save without run_seed loads")
		_check(loaded.get_run_seed() == CompanyState.NO_RUN_SEED, "missing run_seed defaults to NO_RUN_SEED")
		_resigned.clear()
		loaded.advance_day(2)
		if attempt == 0:
			first_legacy_outcome = _resigned.duplicate()
		else:
			_check(_resigned == first_legacy_outcome, "legacy save without run_seed stays deterministic across reloads")

	# Two employees at stress 100 on the same day both resign (emission count == 2).
	var pair: CompanyState = _staffed_company(1)
	pair.add_station(&"desk_2", OFFICE)
	pair.change_tool(&"desk_2", 1)
	var second: StringName = pair.hire(pair.get_candidates()[0]["id"])
	var pair_save: Dictionary = pair.to_save()
	pair_save["employees"][&"employee_1"]["vitals"]["bars"][&"stress"] = 1.0
	pair_save["employees"][second]["vitals"]["bars"][&"stress"] = 1.0
	_check(pair.from_save(pair_save), "setup: both employees at stress 100")
	_resigned.clear()
	pair.advance_day(2)
	_check(_resigned.size() == 2 and _resigned.has(&"employee_1") and _resigned.has(second),
		"two employees at stress 100 both resign on the same day, got %s" % [_resigned])

	# Combined: 1 overdue pay-box resignation + 1 stress resignation on the same day
	# (stress resignations are independent of MAX_PAY_BOX_RESIGNATIONS_PER_DAY = 1).
	var combined: CompanyState = _new_company(100000)
	combined.use_physical_offices()
	combined.add_station(&"desk_unit_0", &"startup_f0_front")
	combined.add_station(&"desk_unit_1", &"startup_f0_front")
	combined.sync_workstations({
		&"desk_unit_0": &"startup_f0_front",
		&"desk_unit_1": &"startup_f0_front",
	})
	var cands: Array[Dictionary] = combined.get_candidates()
	var paid_stressed: StringName = combined.hire(cands[0]["id"])
	var unpaid_calm: StringName = combined.hire(cands[1]["id"])
	_check(combined.assign_workstation(paid_stressed, &"desk_unit_0"), "setup: stressed emp seated")
	_check(combined.assign_workstation(unpaid_calm, &"desk_unit_1"), "setup: unpaid emp seated")
	_check(combined.deposit_pay(paid_stressed, int(_employee(combined, paid_stressed)["salary"]) * 3),
		"setup: stressed emp pay box funded")
	combined.advance_day(2)
	var comb_save: Dictionary = combined.to_save()
	comb_save["employees"][paid_stressed]["vitals"]["bars"][&"stress"] = 1.0
	_check(combined.from_save(comb_save), "setup: paid employee set to stress 100")
	_resigned.clear()
	combined.advance_day(3)
	_check(_resigned.size() == 2 and _resigned.has(unpaid_calm) and _resigned.has(paid_stressed),
		"overdue pay-box resignation and stress resignation both occur on day 3, got %s" % [_resigned])
	_check(combined.get_last_resignation(unpaid_calm).get("reason") == CompanyState.RESIGN_REASON_UNPAID,
		"pay-box resignation records reason 'unpaid'")
	_check(combined.get_last_resignation(paid_stressed).get("reason") == CompanyState.RESIGN_REASON_STRESS,
		"stress resignation records reason 'stress'")


func _test_fire_frees_station_and_stops_salary() -> void:
	var company: CompanyState = _staffed_company()
	var before: int = _economy.get_balance()
	_check(company.fire(&"employee_1"), "the employee is fired")
	_check(not company.fire(&"employee_1"), "firing twice is rejected")
	_check(_station(company, &"desk_1")["free"], "the station is free again")
	company.advance_day(2)
	_check(_economy.get_balance() == before, "a fired employee costs no salary")


func _test_assignment_needs_an_active_project() -> void:
	var company: CompanyState = _staffed_company()
	_contracts.add_offer({
		"id": PROJECT, "client_id": &"client_a", "work_required": 10.0,
		"agreed_price": 2400, "deadline_days": 6,
	})
	_check(not company.assign(&"employee_1", PROJECT), "an offer cannot be assigned")
	_check(not company.assign(&"employee_1", &"missing"), "an unknown project cannot be assigned")
	_check(not company.assign(&"employee_9", &""), "an unknown employee is rejected")
	_contracts.accept(PROJECT, 1)
	_check(company.assign(&"employee_1", PROJECT), "an active project is assigned")
	_check(_employee(company)["project_id"] == PROJECT, "the team view shows the project")
	_check(company.assign(&"employee_1", &""), "the employee can leave the project")


func _test_legacy_admin_roles_migrate() -> void:
	var company: CompanyState = _new_company(100000, &"enterprise")
	company.add_station(&"desk_1", OFFICE)
	company.add_station(&"desk_2", OFFICE)
	var coordination_candidate: StringName = &""
	var acquisition_candidate: StringName = &""
	for candidate: Dictionary in company.get_candidates():
		if String(candidate["id"]).contains("coordinador_reuniones"):
			coordination_candidate = candidate["id"]
		elif String(candidate["id"]).contains("experto_parecer_productivo"):
			acquisition_candidate = candidate["id"]
	var coordination: StringName = company.hire(coordination_candidate)
	var acquisition: StringName = company.hire(acquisition_candidate)
	var saved: Dictionary = company.to_save()
	var coordination_record: Dictionary = saved["employees"][coordination]
	coordination_record["role"] = &"coordination"
	coordination_record.erase("admin_duty")
	var acquisition_record: Dictionary = saved["employees"][acquisition]
	acquisition_record["role"] = &"acquisition"
	acquisition_record.erase("admin_duty")
	_check(company.from_save(saved), "pre-administrative employee roles load")
	_check(_employee(company, coordination)["role"] == CompanyState.ROLE_ADMINISTRATIVE,
		"legacy coordination migrates to administrative")
	_check(_employee(company, coordination)["admin_duty"] == &"crews", "legacy coordination retains crews duty")
	_check(_employee(company, acquisition)["role"] == CompanyState.ROLE_ADMINISTRATIVE,
		"legacy acquisition migrates to administrative")
	_check(_employee(company, acquisition)["admin_duty"] == &"", "legacy acquisition retains acquisition profile")
	_check(company.assign_admin_duty(acquisition, &"crews"), "administrative duty can change explicitly")
	_check(not company.assign_admin_duty(&"missing", &"crews"), "unknown employee cannot receive a duty")
	_check(not company.assign_admin_duty(acquisition, &"acquisition"), "unsupported duty is rejected")


## #112: with the Startup bought, a placed and tooled station takes a hire who
## finishes a project during the workday without any player input.
func _test_startup_employee_completes_a_project_alone() -> void:
	_economy = EconomyStateScript.new(5000 + 80)
	_progression = ProgressionScript.new(_economy)
	_contracts = ContractsStateScript.new()
	var company: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_distracted = false
	_check(_progression.try_promote(&"startup", 1), "the Startup door is bought")
	company.add_station(&"desk_1", OFFICE)
	_check(company.change_tool(&"desk_1", 1), "the station gets level I")
	_check(_economy.get_balance() == 0, "the purchases leave no reserve")
	var employee: StringName = company.hire(company.get_candidates()[0]["id"])
	_check(company.assign(employee, _active_project(30.0)), "the hire takes the project")
	company.set_player_room(HOME)

	_hours(company, range(9, 24))
	_check(_contracts.get_status(PROJECT) == ContractsState.STATUS_READY, "the project is ready without the player")
	_check(_contracts.get_work_done(PROJECT) == 30.0, "the project holds exactly its work")


func _test_hypothetical_project_eta_in_days() -> void:
	var company: CompanyState = _staffed_company(1)
	company.set_player_room(HALL)
	var emp: Dictionary = _employee(company, &"employee_1")
	var departure: int = int(emp["departure_minute"])
	var shift_hours: float = float(departure - CompanyState.WORK_START_MINUTE) / 60.0
	var proj_small: StringName = &"project_small"
	var proj_large: StringName = &"project_large"
	_contracts.add_offer({"id": proj_small, "client_id": &"client_a", "work_required": 24.0, "agreed_price": 1200, "deadline_days": 5})
	_contracts.accept(proj_small, 1)
	_contracts.add_offer({"id": proj_large, "client_id": &"client_b", "work_required": 60.0, "agreed_price": 3000, "deadline_days": 6})
	_contracts.accept(proj_large, 1)

	# Unassigned developer still gets a positive hypothetical ETA for any active project.
	_check(is_equal_approx(company.estimate_project_hours(&"employee_1", proj_small), 6.0),
		"unassigned developer gets hypothetical hours for proj_small (got %.2f)" % company.estimate_project_hours(&"employee_1", proj_small))
	_check(is_equal_approx(company.estimate_project_hours(&"employee_1", proj_large), 15.0),
		"unassigned developer gets hypothetical hours for proj_large (got %.2f)" % company.estimate_project_hours(&"employee_1", proj_large))
	_check(company.estimate_project_days(&"employee_1", proj_small) == 1 and company.format_project_eta(&"employee_1", proj_small) == "1 día",
		"6h project at start of shift formats as '1 día' (got '%s')" % company.format_project_eta(&"employee_1", proj_small))
	_check(company.estimate_project_days(&"employee_1", proj_large) == 2 and company.format_project_eta(&"employee_1", proj_large) == "2 días",
		"15h project across %.1fh shifts formats as '2 días' (got '%s')" % [shift_hours, company.format_project_eta(&"employee_1", proj_large)])

	# Assigned to proj_small, estimating proj_large still works.
	company.assign(&"employee_1", proj_small)
	_check(is_equal_approx(company.estimate_project_hours(&"employee_1", proj_large), 15.0),
		"assigned developer still gets hypothetical hours for another project")
	_check(company.format_project_eta(&"employee_1", proj_large) == "2 días",
		"assigned developer gets workday ETA for another project")

	# Shift boundary: 1 hour left today -> 6h project spills into tomorrow (2 días).
	company.assign(&"employee_1", &"")
	company.advance_work_to(float(departure - 60))
	_check(company.estimate_project_days(&"employee_1", proj_small) == 2 and company.format_project_eta(&"employee_1", proj_small) == "2 días",
		"6h project with 1h left in today's shift crosses shift boundary to '2 días' (got '%s')" % company.format_project_eta(&"employee_1", proj_small))

	# Without a paid tool on the station, ETA stays undefined.
	var no_tool: CompanyState = _new_company(100000)
	no_tool.add_station(&"desk_1", OFFICE)
	var dev: StringName = no_tool.hire(no_tool.get_candidates()[0]["id"], &"desk_1")
	_contracts.add_offer({"id": proj_small, "client_id": &"client_a", "work_required": 24.0, "agreed_price": 1200, "deadline_days": 5})
	_contracts.accept(proj_small, 1)
	_check(no_tool.estimate_project_days(dev, proj_small) == -1 and no_tool.format_project_eta(dev, proj_small) == "ETA sin definir",
		"developer without paid tool gets 'ETA sin definir'")


func _test_unique_hire_labels_and_v1_snapshot_restore() -> void:
	var source: CompanyState = _staffed_company(1)
	var base_save: Dictionary = source.to_save()
	var emp_template: Dictionary = base_save["employees"][&"employee_1"].duplicate(true)
	emp_template["name"] = "Junior entusiasta"
	emp_template.erase("archetype_id")
	emp_template.erase("project_hours")
	var emp_two: Dictionary = emp_template.duplicate(true)
	emp_two["station"] = &"desk_2"
	var v1_snapshot: Dictionary = {
		"day": 2,
		"stations": {
			&"desk_1": {"room": OFFICE, "tier": 1, "renewal_day": 6, "player": false},
			&"desk_2": {"room": OFFICE, "tier": 1, "renewal_day": 6, "player": false},
			&"desk_3": {"room": OFFICE, "tier": 1, "renewal_day": 6, "player": false},
		},
		"employees": {
			&"employee_1": emp_template,
			&"employee_2": emp_two,
		},
		"hired_today": [],
		"next_employee": 3,
		"tool_purchases": 0,
		"negative_days": 0,
	}
	var restored: CompanyState = _new_company(100000, &"startup")
	_check(restored.from_save(v1_snapshot), "v1.0.0 company snapshot with duplicate archetype names loads unchanged")
	var team: Array[Dictionary] = restored.get_employees()
	_check(team.size() == 2, "restored v1.0.0 snapshot has two employees")
	_check(team[0]["display_name"] != team[1]["display_name"],
		"duplicate v1.0.0 hires receive distinct display labels ('%s' vs '%s')" % [team[0]["display_name"], team[1]["display_name"]])
	_check(team[0]["display_name"] == "Junior entusiasta" and team[1]["display_name"] == "Junior entusiasta 2",
		"duplicate v1.0.0 hires derive the Name-N labels of new hires ('%s', '%s')" % [team[0]["display_name"], team[1]["display_name"]])
	_check(restored.get_employee_label(&"employee_1") == "Junior entusiasta" and restored.get_employee_label(&"employee_2") == "Junior entusiasta 2",
		"get_employee_label matches derived unique labels")
	var resaved: Dictionary = restored.to_save()
	_check(not resaved["employees"][&"employee_1"].has("label") and not resaved["employees"][&"employee_1"].has("unique_label"),
		"unique labels add no new save field to employee records")
	# Hiring a 3rd Junior entusiasta after v1.0.0 restore never collides with the other two.
	var junior_cand: StringName = &""
	for c: Dictionary in restored.get_candidates():
		if c["display_name"] == "Junior entusiasta":
			junior_cand = c["id"]
			break
	if junior_cand != &"":
		var third: StringName = restored.hire(junior_cand, &"desk_3")
		_check(third != &"" and restored.get_employee_label(third) == "Junior entusiasta 3",
			"third duplicate hire after v1.0.0 restore receives '3' (got '%s')" % restored.get_employee_label(third))


func _test_eta_skips_employees_who_cannot_work() -> void:
	var company: CompanyState = _new_company(100000)
	company.use_physical_offices()
	company.add_station(&"desk_unit_0", &"startup_f0_front")
	company.sync_workstations({&"desk_unit_0": &"startup_f0_front"})
	var emp: StringName = company.hire(_candidate(company, &"junior"))
	_check(company.assign_workstation(emp, &"desk_unit_0"), "setup: junior seated")
	_check(company.change_tool(&"desk_unit_0", 1), "setup: tool tier I bought")
	var project: StringName = _active_project()
	_check(company.estimate_project_hours(emp, project) == -1.0 and company.format_project_eta(emp, project) == "ETA sin definir",
		"an unpaid employee produces nothing, so it has no ETA (got '%s')" % company.format_project_eta(emp, project))
	_check(company.deposit_pay(emp, int(_employee(company, emp)["salary"])), "setup: pay box funded")
	_check(company.estimate_project_hours(emp, project) > 0.0,
		"once paid the same employee gets a real ETA (got %.2f)" % company.estimate_project_hours(emp, project))


func _test_done_project_eta_says_listo() -> void:
	var company: CompanyState = _staffed_company(1)
	var project: StringName = _active_project(10.0)
	_check(company.format_project_eta(&"employee_1", project) != "Listo", "setup: a project with work left is not done")
	_contracts.add_work(project, 10.0)
	_check(company.estimate_project_days(&"employee_1", project) == 0, "a project with no work left needs 0 days")
	_check(company.format_project_eta(&"employee_1", project) == "Listo",
		"a project with no work left reads 'Listo', never '0 días' (got '%s')" % company.format_project_eta(&"employee_1", project))


## Legacy v1.0.0 saves can hold the same name twice, even next to a stored "Name 2".
func _test_legacy_duplicate_labels_never_collide() -> void:
	var source: CompanyState = _staffed_company(1)
	var template: Dictionary = source.to_save()["employees"][&"employee_1"].duplicate(true)
	template.erase("archetype_id")
	template.erase("project_hours")
	var employees: Dictionary = {}
	var stations: Dictionary = {}
	var names: Array[String] = ["Ana", "Ana", "Ana 2"]
	for index in names.size():
		var record: Dictionary = template.duplicate(true)
		record["name"] = names[index]
		record["station"] = StringName("desk_%d" % (index + 1))
		employees[StringName("employee_%d" % (index + 1))] = record
		stations[record["station"]] = {"room": OFFICE, "tier": 1, "renewal_day": 6, "player": false}
	var restored: CompanyState = _new_company(100000, &"startup")
	_check(restored.from_save({"day": 2, "stations": stations, "employees": employees, "hired_today": [], "next_employee": 4,
		"tool_purchases": 0, "negative_days": 0}), "setup: legacy snapshot with Ana, Ana, Ana 2 loads")
	var labels: Array[String] = []
	for entry: Dictionary in restored.get_employees():
		labels.append(entry["display_name"])
	_check(labels == ["Ana", "Ana 3", "Ana 2"], "only the duplicate gets a suffix and it skips a stored 'Ana 2' (got %s)" % [labels])
	_check(not restored.to_save()["employees"][&"employee_2"].has("label"), "the label is never saved")


func _test_save_round_trip() -> void:
	var company: CompanyState = _staffed_company(2)
	company.add_player_station(&"laptop", HOME)
	company.assign(&"employee_1", _active_project())
	company.advance_day(2)
	var saved: Dictionary = company.to_save()
	var restored: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	var emitted: Array[int] = [0]
	restored.team_changed.connect(func() -> void: emitted[0] += 1)

	_check(restored.from_save(_round_trip(saved)), "the binary round trip loads")
	_check(restored.to_save() == saved, "the restored state saves the same")
	_check(emitted[0] == 0, "a restore emits nothing")
	_check(restored.get_employees() == company.get_employees(), "the team view reads the same")
	var direct: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(direct.from_save(saved), "the save loads without encoding")
	saved["stations"][&"desk_1"]["tier"] = 4
	_check(direct.get_tool_tier(&"desk_1") == 2, "a restore copies the save in")
	_check(company.get_tool_tier(&"desk_1") == 2, "to_save copies the live state out")
	_check(restored.from_save(CompanyStateScript.new(_economy, _progression, _contracts).to_save()),
		"the state of a new game is a valid save")


func _test_save_rejects_invalid_data() -> void:
	var company: CompanyState = _staffed_company()
	var baseline: Dictionary = company.to_save()
	var station: Dictionary = {"room": OFFICE, "tier": 1, "renewal_day": 6, "player": false}
	var player_station: Dictionary = {"room": HOME, "tier": 1, "renewal_day": 6, "player": true}
	var employee: Dictionary = baseline["employees"][&"employee_1"].duplicate()
	var invalid: Array[Dictionary] = [
		{},
		_save_with({"day": 0}),
		_save_with({"stations": {&"d": {"room": OFFICE, "tier": 5, "renewal_day": 6, "player": false}}}),
		_save_with({"stations": {"d": station}}),
		_save_with({"stations": {&"d": {"room": &"", "tier": 1, "renewal_day": 6, "player": false}}}),
		_save_with({"stations": {&"d": station}, "employees": {&"e": employee}}),
		_save_with({"stations": {&"desk_1": player_station}, "employees": {&"e": employee}}),
		_save_with({"stations": {&"desk_1": station}, "employees": {&"e": employee, &"f": employee}}),
		_save_with({"hired_today": ["text"]}),
	]
	for data in invalid:
		_check(not company.from_save(data), "rejects %s" % [data])
	_check(company.to_save() == baseline, "rejected saves leave the state untouched")


func _save_with(overrides: Dictionary) -> Dictionary:
	var data: Dictionary = {
		"day": 1, "stations": {}, "employees": {}, "hired_today": [],
		"next_employee": 1, "tool_purchases": 0, "negative_days": 0,
	}
	data.merge(overrides, true)
	return data


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  failed: %s" % message)
