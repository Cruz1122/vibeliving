extends SceneTree
## Headless unit test for employee bars, experience and daily quality (#166).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/company/tests/test_employee_state.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")
const EmployeeVitalsConfigScript: GDScript = preload("res://game/gameplay/company/employee_vitals_config.gd")

const OFFICE: StringName = &"startup_office"
const HALL: StringName = &"startup_hall"
const PROJECT: StringName = &"project_landing"
const SECOND_PROJECT: StringName = &"project_second"
const BAR_IDS: Array[StringName] = [&"dopamine", &"sleep", &"stress", &"rumination"]

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1
const EPSILON: float = 0.0001

var _failures: int = 0
var _economy: EconomyState = null
var _progression: CompanyProgression = null
var _contracts: ContractsState = null
var _distracted: bool = false


func _initialize() -> void:
	_test_each_employee_has_independent_bars()
	_test_working_hour_rates_and_experience()
	_test_late_project_adds_stress()
	_test_startle_adds_stress()
	_test_unpaid_day_and_night_stress()
	_test_rumination_full_boosts_one_hour()
	_test_rumination_buff_lasts_sixty_minutes_from_the_fill()
	_test_rumination_buff_loads_from_int_and_float_records()
	_test_mostly_distracted_day_lowers_quality()
	_test_calm_senior_day_raises_quality()
	_test_reassigned_day_settles_quality_per_project()
	_test_unassigned_day_still_settles_quality()
	_test_late_project_hour_adds_work_but_no_quality()
	_test_room_entry_keeps_the_distraction_until_the_startle()
	_test_bars_and_experience_survive_a_save()
	_test_legacy_employee_record_loads()
	_test_project_hours_survive_a_save_and_default_for_v1_0()

	if _failures == 0:
		print("PASS test_employee_state")
	else:
		printerr("FAIL test_employee_state: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_company(
	balance: int,
	stage: StringName = &"startup",
	config: EmployeeVitalsConfig = null,
	distracted: bool = false,
) -> CompanyState:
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
	_distracted = distracted
	return CompanyStateScript.new(_economy, _progression, _contracts, _roll, config)


func _roll(_chance: float) -> bool:
	return _distracted


func _active_project(work: float = 10000.0, deadline_days: int = 30) -> StringName:
	_contracts.add_offer({
		"id": PROJECT, "client_id": &"client_a", "work_required": work,
		"agreed_price": 2400, "deadline_days": deadline_days,
	})
	_contracts.accept(PROJECT, 1)
	return PROJECT


## A company with one tooled staff station and one junior on it.
func _staffed_company(
	balance: int = 100000,
	stage: StringName = &"startup",
	config: EmployeeVitalsConfig = null,
	distracted: bool = false,
) -> CompanyState:
	var company: CompanyState = _new_company(balance, stage, config, distracted)
	company.add_station(&"desk_1", OFFICE)
	company.change_tool(&"desk_1", 1)
	var candidate: StringName = _candidate(company, &"junior")
	if candidate == &"":
		candidate = company.get_candidates()[0]["id"]
	_check(company.hire(candidate) == &"employee_1", "setup: one employee is hired")
	return company


func _candidate(company: CompanyState, level: StringName) -> StringName:
	for candidate in company.get_candidates():
		if candidate["level"] == level:
			return candidate["id"]
	return &""


func _hours(company: CompanyState, hours: Array) -> void:
	for hour in hours:
		company.advance_hour(hour)


func _test_each_employee_has_independent_bars() -> void:
	var company: CompanyState = _new_company(100000)
	company.add_station(&"desk_1", OFFICE)
	company.add_station(&"desk_2", OFFICE)
	company.change_tool(&"desk_1", 1)
	company.change_tool(&"desk_2", 1)
	var first: StringName = company.get_candidates()[0]["id"]
	var second: StringName = company.get_candidates()[1]["id"]
	_check(company.hire(first) == &"employee_1", "the first hire is seated")
	_check(company.hire(second) == &"employee_2", "the second hire is seated")

	var first_bars: Dictionary[StringName, float] = company.get_employee_bars(&"employee_1")
	var second_bars: Dictionary[StringName, float] = company.get_employee_bars(&"employee_2")
	_check(first_bars.size() == BAR_IDS.size(), "an employee exposes four bars")
	for bar_id in BAR_IDS:
		_check(first_bars.has(bar_id), "the employee exposes '%s'" % bar_id)
	_check(is_equal_approx(first_bars[&"dopamine"], 0.50), "a hire starts with dopamine 50")
	_check(is_equal_approx(first_bars[&"stress"], 0.20), "a hire starts with stress 20")
	_check(first_bars == second_bars, "two hires start with the same bars")

	_check(company.assign(&"employee_1", _active_project()), "the first employee takes a project")
	company.set_player_room(OFFICE)
	company.advance_hour(10)
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.21),
		"only the working employee gains stress")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_2", &"stress"), 0.20),
		"the idle employee keeps its own stress")


func _test_working_hour_rates_and_experience() -> void:
	var company: CompanyState = _staffed_company()
	company.assign(&"employee_1", _active_project())
	company.set_player_room(OFFICE)
	company.advance_hour(10)

	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"dopamine"), 0.46),
		"working lowers dopamine by 4 points")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"sleep"), 0.04),
		"the workday raises sleep by 4 points")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.21),
		"working raises stress by 1 point")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"rumination"), 0.05),
		"working raises rumination by 5 points")
	_check(is_equal_approx(company.get_employee_experience(&"employee_1"), 1.0),
		"one worked hour gives one experience point")

	company.assign(&"employee_1", &"")
	company.advance_hour(11)
	_check(is_equal_approx(company.get_employee_experience(&"employee_1"), 1.0),
		"an idle employee gains no experience (EMP-011)")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.21),
		"an idle employee does not tick the working rates")


func _test_late_project_adds_stress() -> void:
	var company: CompanyState = _staffed_company()
	company.assign(&"employee_1", _active_project(1000.0, 1))
	_check(_contracts.advance_day(3) == 1, "the project flips to late")
	company.set_player_room(OFFICE)
	company.advance_hour(10)

	_check(_contracts.get_status(PROJECT) == ContractsState.STATUS_LATE, "the project stays late")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.23),
		"a late project raises stress by 3 points instead of 1")
	# X-D2: a late project stays workable for staff, so it can still be delivered.
	_check(_contracts.get_work_done(PROJECT) > 0.0, "a late contract still receives work")


func _test_startle_adds_stress() -> void:
	var company: CompanyState = _staffed_company(100000, &"startup", null, true)
	company.assign(&"employee_1", _active_project())
	company.set_player_room(HALL)
	company.advance_hour(10)
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.18),
		"a distracted hour lowers stress by 2 points")
	_check(_employee_status(company) == CompanyState.STATUS_DISTRACTED, "the employee is distracted")

	company.set_player_room(OFFICE)
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.18),
		"entering the room alone does not startle")
	_check(company.startle_employee(&"employee_1"), "walking up startles the employee")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.21),
		"the startle adds 3 stress points")
	_check(_employee_status(company) == CompanyState.STATUS_WORKING, "the startle returns the employee to work")


func _test_unpaid_day_and_night_stress() -> void:
	var paid: CompanyState = _staffed_company()
	paid.advance_day(2)
	_check(is_equal_approx(paid.get_employee_bar_value(&"employee_1", &"stress"), 0.0),
		"a paid night lowers stress by 20 points")
	_check(is_equal_approx(paid.get_employee_bar_value(&"employee_1", &"sleep"), 0.0),
		"the night resets sleep")

	var unpaid: CompanyState = _staffed_company()
	_economy.charge_obligation(_economy.get_balance() + 1, &"test_debt")
	unpaid.advance_day(2)
	_check(_economy.get_balance() < 0, "the day ends with a negative balance")
	_check(is_equal_approx(unpaid.get_employee_bar_value(&"employee_1", &"stress"), 0.15),
		"an unpaid day adds 15 and the night removes 20 stress points")


func _test_rumination_full_boosts_one_hour() -> void:
	var config: EmployeeVitalsConfig = EmployeeVitalsConfigScript.new()
	config.rumination_per_hour_working = 0.6
	var company: CompanyState = _staffed_company(100000, &"startup", config)
	company.assign(&"employee_1", _active_project())
	company.set_player_room(OFFICE)

	# Shipped employee_vitals_config.tres: +25% cap at 40 h (+0.625%/h).
	# h10 (0 h exp): 4.4; h11 (1 h): +4.4275 = 8.8275;
	# h12 (2 h, x1.5 buff): +6.6825 = 15.51; h13 (3 h): +4.4825 = 19.9925.
	company.advance_hour(10)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 4.4), "the first hour is normal (4.4)")
	company.advance_hour(11)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 8.8275), "the bar fills without a boost yet (8.8275)")
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"rumination"), 1.0),
		"the rumination bar is full")
	company.advance_hour(12)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 15.51),
		"the next hour works at x1.5 (15.51)")
	company.advance_hour(13)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT), 19.9925),
		"the boost lasts one game hour (19.9925)")


## A06-028: the buff is 60 game minutes from the moment the bar fills, whatever the step
## size and wherever the shift clock sits inside the hour.
func _test_rumination_buff_lasts_sixty_minutes_from_the_fill() -> void:
	var config: EmployeeVitalsConfig = EmployeeVitalsConfigScript.new()
	config.rumination_per_hour_working = 0.6
	var minute: float = 1.0 / 60.0
	for shift_start: float in [0.0, 0.5]:
		var employee: EmployeeState = EmployeeState.new(config)
		employee.shift_hours = shift_start
		employee.set_bar_value(&"rumination", 0.995)
		employee.finish_work_hour(config, false, false, minute, false)
		var label: String = "shift at %s h" % shift_start
		_check(employee.rumination_buff_hours > 0.99, "%s: the fill schedules a full hour, got %s" % [label, employee.rumination_buff_hours])
		for step: int in range(60):
			_check(is_equal_approx(employee.get_productivity_multiplier(config), 1.5),
				"%s: minute %d of the buff still works at x1.5" % [label, step + 1])
			employee.finish_work_hour(config, false, false, minute, false)
		_check(is_zero_approx(employee.rumination_buff_hours), "%s: the buff is spent after 60 minutes" % label)
		_check(is_zero_approx(employee.get_bar_value(&"rumination")), "%s: the bar empties when the buff ends" % label)
		_check(is_equal_approx(employee.get_productivity_multiplier(config), 1.0), "%s: minute 61 is back to x1.0" % label)


## A v1.0.0 save stores the buff as an integer number of hours; 1.1 stores float hours.
func _test_rumination_buff_loads_from_int_and_float_records() -> void:
	var employee: EmployeeState = EmployeeState.new()
	var record: Dictionary = employee.to_save()
	_check(typeof(record["rumination_buff_hours"]) == TYPE_FLOAT, "the buff is saved as float hours")
	record["rumination_buff_hours"] = 1
	var restored: EmployeeState = EmployeeState.new()
	_check(restored.from_save(record), "a v1.0.0 record with an integer buff loads")
	_check(is_equal_approx(restored.rumination_buff_hours, 1.0), "the integer buff loads as that many hours")
	record["rumination_buff_hours"] = 0.25
	_check(restored.from_save(record), "a float buff loads")
	_check(is_equal_approx(restored.rumination_buff_hours, 0.25), "the float buff keeps its fraction")
	record["rumination_buff_hours"] = -1
	_check(not restored.from_save(record), "a negative buff is rejected")
	record["rumination_buff_hours"] = "1"
	_check(not restored.from_save(record), "a non-numeric buff is rejected")


func _test_mostly_distracted_day_lowers_quality() -> void:
	var company: CompanyState = _staffed_company(100000, &"startup", null, true)
	company.assign(&"employee_1", _active_project())
	company.set_player_room(HALL)
	var starting_quality: float = _contracts.get_quality(PROJECT)
	_hours(company, range(10, 19))
	_check(_employee_status(company) == CompanyState.STATUS_DISTRACTED, "the whole day is distracted")
	company.advance_hour(19)
	company.advance_day(2)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), starting_quality - 2.0),
		"a mostly distracted day lowers project quality by 2")


func _test_calm_senior_day_raises_quality() -> void:
	var company: CompanyState = _new_company(100000, &"enterprise")
	company.advance_day(2)
	company.add_station(&"desk_1", OFFICE)
	company.change_tool(&"desk_1", 1)
	var senior: StringName = _candidate(company, &"senior")
	_check(senior != &"", "Enterprise offers a senior developer")
	_check(company.hire(senior) == &"employee_1", "the senior is hired")
	company.assign(&"employee_1", _active_project())
	company.set_player_room(OFFICE)
	# Quality starts at 100 and clamps there (OQ-52 amended in 1.1), so lower it
	# first to leave room for the +1 the calm senior adds at day close.
	_check(_contracts.apply_quality_delta(PROJECT, -5.0), "setup: project quality lowered below 100")
	var starting_quality: float = _contracts.get_quality(PROJECT)
	_hours(company, range(10, 19))
	company.advance_day(3)
	_check(is_equal_approx(company.get_employee_bar_value(&"employee_1", &"stress"), 0.09),
		"the senior ends the day below the stress threshold")
	_check(is_equal_approx(_contracts.get_quality(PROJECT), starting_quality + 1.0),
		"a calm senior raises project quality by 1")


func _second_project() -> StringName:
	_contracts.add_offer({
		"id": SECOND_PROJECT, "client_id": &"client_a", "work_required": 10000.0,
		"agreed_price": 2400, "deadline_days": 30,
	})
	_contracts.accept(SECOND_PROJECT, 1)
	return SECOND_PROJECT


## A distracted employee that worked [param first_hours] on PROJECT, was moved to
## the second project and worked [param second_hours] there. Day not closed yet.
func _split_shift_company(first_hours: int, second_hours: int) -> CompanyState:
	var company: CompanyState = _staffed_company(100000, &"startup", null, true)
	company.assign(&"employee_1", _active_project())
	_second_project()
	company.set_player_room(HALL)
	var hour: int = 10
	for _step in first_hours:
		company.advance_hour(hour)
		hour += 1
	company.assign(&"employee_1", SECOND_PROJECT)
	for _step in second_hours:
		company.advance_hour(hour)
		hour += 1
	return company


func _test_reassigned_day_settles_quality_per_project() -> void:
	var company: CompanyState = _split_shift_company(4, 0)
	var first_quality: float = _contracts.get_quality(PROJECT)
	var second_quality: float = _contracts.get_quality(SECOND_PROJECT)
	company.advance_day(2)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), first_quality - 2.0),
		"the project worked on takes the poor-day effect after a reassignment")
	_check(is_equal_approx(_contracts.get_quality(SECOND_PROJECT), second_quality),
		"a project with no hours worked is untouched")

	var split: CompanyState = _split_shift_company(3, 1)
	first_quality = _contracts.get_quality(PROJECT)
	second_quality = _contracts.get_quality(SECOND_PROJECT)
	split.advance_day(2)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), first_quality - 1.5),
		"three of four hours on the first project take three quarters of the effect")
	_check(is_equal_approx(_contracts.get_quality(SECOND_PROJECT), second_quality - 0.5),
		"one of four hours on the second project takes a quarter of the effect")

	split.assign(&"employee_1", PROJECT)
	first_quality = _contracts.get_quality(PROJECT)
	split.advance_day(3)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), first_quality),
		"the next day starts with no hours carried over")


func _test_unassigned_day_still_settles_quality() -> void:
	var company: CompanyState = _split_shift_company(4, 0)
	company.assign(&"employee_1", &"")
	var starting_quality: float = _contracts.get_quality(PROJECT)
	company.advance_day(2)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), starting_quality - 2.0),
		"removing the assignment does not erase the effect of the work already done")


func _test_late_project_hour_adds_work_but_no_quality() -> void:
	var company: CompanyState = _staffed_company(100000, &"startup", null, true)
	company.assign(&"employee_1", _active_project(1000.0, 1))
	_contracts.advance_day(3)
	company.set_player_room(HALL)
	var starting_quality: float = _contracts.get_quality(PROJECT)
	_hours(company, [10, 11, 12])
	_check(_contracts.get_work_done(PROJECT) > 0.0, "a late project keeps receiving work")
	company.advance_day(2)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), starting_quality),
		"a late project takes no daily quality delta")


func _test_room_entry_keeps_the_distraction_until_the_startle() -> void:
	var company: CompanyState = _staffed_company(100000, &"startup", null, true)
	company.assign(&"employee_1", _active_project())
	company.set_player_room(HALL)
	company.advance_hour(10)
	_check(_employee_status(company) == CompanyState.STATUS_DISTRACTED, "the employee is distracted")
	var work_before: float = _contracts.get_work_done(PROJECT)

	company.set_player_room(OFFICE)
	company.advance_hour(11)
	_check(_employee_status(company) == CompanyState.STATUS_DISTRACTED,
		"entering the room keeps the distraction")
	_check(is_equal_approx(_contracts.get_work_done(PROJECT) - work_before, 0.4),
		"the room-entry hour still works at the distracted factor")

	_check(company.startle_employee(&"employee_1"), "the proximity startle clears the distraction")
	company.advance_hour(12)
	_check(is_equal_approx(_contracts.get_work_done(PROJECT) - work_before, 0.4 + 4.4),
		"after the startle the employee works as observed")


func _test_project_hours_survive_a_save_and_default_for_v1_0() -> void:
	var company: CompanyState = _split_shift_company(3, 1)
	var saved: Dictionary = bytes_to_var(var_to_bytes(company.to_save()))
	var first_quality: float = _contracts.get_quality(PROJECT)
	var second_quality: float = _contracts.get_quality(SECOND_PROJECT)
	var restored: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(restored.from_save(saved), "a save with project hours loads")
	restored.advance_day(2)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), first_quality - 1.5)
		and is_equal_approx(_contracts.get_quality(SECOND_PROJECT), second_quality - 0.5),
		"the saved hours per project settle after a load")

	var v1: CompanyState = _staffed_company(100000, &"startup", null, true)
	v1.assign(&"employee_1", _active_project())
	v1.set_player_room(HALL)
	_hours(v1, [10, 11, 12])
	var legacy: Dictionary = bytes_to_var(var_to_bytes(v1.to_save()))
	legacy["employees"][&"employee_1"].erase("project_hours")
	var starting_quality: float = _contracts.get_quality(PROJECT)
	var loaded: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(loaded.from_save(legacy), "a v1.0.0 employee record without project hours loads")
	loaded.advance_day(2)
	_check(is_equal_approx(_contracts.get_quality(PROJECT), starting_quality - 2.0),
		"a v1.0.0 shift is attributed to the assigned project")
	var invalid: Dictionary = bytes_to_var(var_to_bytes(v1.to_save()))
	invalid["employees"][&"employee_1"]["project_hours"] = {PROJECT: -1.0}
	_check(not CompanyStateScript.new(_economy, _progression, _contracts, _roll).from_save(invalid),
		"negative project hours are rejected")


func _test_bars_and_experience_survive_a_save() -> void:
	var company: CompanyState = _staffed_company()
	company.assign(&"employee_1", _active_project())
	company.set_player_room(OFFICE)
	company.advance_hour(10)
	var saved: Dictionary = bytes_to_var(var_to_bytes(company.to_save()))
	var restored: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(restored.from_save(saved), "the employee save loads")
	_check(is_equal_approx(restored.get_employee_experience(&"employee_1"), 1.0),
		"the save keeps the experience")
	_check(restored.get_employee_bars(&"employee_1") == company.get_employee_bars(&"employee_1"),
		"the save keeps every bar")


func _test_legacy_employee_record_loads() -> void:
	var company: CompanyState = _staffed_company()
	var saved: Dictionary = company.to_save()
	var current: Dictionary = saved["employees"][&"employee_1"]
	saved["employees"][&"employee_1"] = {
		"name": current["name"],
		"level": current["level"],
		"salary": current["salary"],
		"rate": current["rate"],
		"productivity": current["productivity"],
		"discipline": current["discipline"],
		"scrolltok": current["scrolltok"],
		"station": current["station"],
		"project": current["project"],
		"distracted": current["distracted"],
	}
	var restored: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll)
	_check(restored.from_save(saved), "a pre-role employee record loads")
	var employee: Dictionary = {}
	for entry in restored.get_employees():
		if entry["id"] == &"employee_1":
			employee = entry
	_check(employee.get("role") == &"development", "a legacy employee is a developer")
	_check(is_equal_approx(float(employee["attributes"]["social"]), 50.0), "a legacy employee keeps the default social")
	_check(is_equal_approx(restored.get_employee_experience(&"employee_1"), 0.0), "a legacy employee starts with no experience")


func _employee_status(company: CompanyState) -> StringName:
	for employee in company.get_employees():
		if employee["id"] == &"employee_1":
			return employee["status"]
	return &""


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  failed: %s" % message)
