extends SceneTree
## Headless test for the four unexpected events (#164, CON-026, OQ-13).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/events/tests/test_events.gd
##
## Every event is forced from this scene through `trigger_event()`, so the test
## never waits for a random roll. The roll itself is checked with a seeded RNG
## and a real GameClock. No network is used.

const CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")
const EventsScript: GDScript = preload("res://game/gameplay/events/unexpected_events.gd")

const FREELANCER: StringName = &"freelancer"
const STARTUP: StringName = &"startup"
const ENTERPRISE: StringName = &"enterprise"
const DESK: StringName = &"desk"
const OFFICE: StringName = &"office"
const PROJECT: StringName = &"project_landing"
const OTHER_PROJECT: StringName = &"project_other"

## Seeds with the first `randf()` below 0.15 and inside [0.15, 0.20), found with
## a probe against Godot's PCG. They keep the roll tests deterministic.
const ROLL_SEED: int = 13
const BOUNDARY_SEED: int = 27

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _started: Array[StringName] = []
var _ended: Array[StringName] = []
var _clocks: Array[GameClock] = []


func _initialize() -> void:
	_test_config_has_the_four_events_and_no_power_cut()
	_test_no_roll_before_day_four()
	_test_roll_once_on_day_four()
	_test_stage_changes_the_chance()
	_test_ai_outage_uses_the_contingency_factor_for_two_hours()
	_test_hour_events_end_at_the_day_change()
	_test_the_roll_follows_the_run_seed_and_day()
	_test_absence_keeps_the_salary_and_ends_next_day()
	_test_requirements_change_temporarily_modifies_a_project()
	_test_connectivity_blocks_crews_and_scrolltok_for_one_hour()
	_test_events_without_a_target_do_not_start()
	_test_invalid_config_is_rejected()
	_test_event_start_stress_comes_from_data()

	_free_clocks()
	if _failures == 0:
		print("PASS test_events")
	else:
		printerr("FAIL test_events: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


# --- Tests ---


func _test_config_has_the_four_events_and_no_power_cut() -> void:
	_reset_signals()
	_check(CONFIG.events.size() == 4, "the config holds four events")
	var ids: Array[StringName] = []
	for data: UnexpectedEventData in CONFIG.events:
		ids.append(data.id)
	for event_id: StringName in UnexpectedEvents.EVENT_IDS:
		_check(ids.has(event_id), "the config has the event '%s'" % event_id)
	_check(CONFIG.first_day == 4, "rolls start on day 4")
	_check(is_equal_approx(CONFIG.freelancer_chance, 0.15), "Freelancer chance is 15 %")
	_check(is_equal_approx(CONFIG.later_chance, 0.20), "Startup chance is 20 %")
	_check(not UnexpectedEvents.EVENT_IDS.has(&"power_cut"), "there is no power-cut event")

	var world: Dictionary = _new_world(FREELANCER, 1000)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	_check(events.is_configured(), "the default config is valid")
	_check(not events.trigger_event(&"power_cut"), "a power cut cannot start")
	_check(_started.is_empty(), "the rejected power cut emits nothing")
	_check(events.get_first_day() == 4, "the first day is read from data")


func _test_no_roll_before_day_four() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(FREELANCER, 1000)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	events.advance_day(2)
	events.advance_day(3)
	_check(_started.is_empty(), "days 2 and 3 never roll")
	events.advance_day(4)
	_check(_started.size() == 1, "day 4 rolls with the seeded RNG")
	_check(UnexpectedEvents.EVENT_IDS.has(_started[0]), "the rolled id is a canonical event")
	events.advance_day(4)
	_check(_started.size() == 1, "a replayed day never rolls twice")


func _test_roll_once_on_day_four() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(FREELANCER, 1000)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	_check(is_equal_approx(events.get_daily_chance(), 0.15), "Freelancer rolls at 15 %")
	events.advance_day(4)
	_check(_started.size() == 1, "one event starts on day 4")
	_check(events.get_active_events().size() == 1, "only one event is active")
	_check(events.get_active_events()[0] == _started[0], "the active id is the announced one")


func _test_stage_changes_the_chance() -> void:
	# The same RNG value is inside [0.15, 0.20): Freelancer misses, Startup hits.
	_reset_signals()
	var freelancer_world: Dictionary = _new_world(FREELANCER, 1000)
	var freelancer_events: UnexpectedEvents = _new_events(freelancer_world, BOUNDARY_SEED)
	_check(is_equal_approx(freelancer_events.get_daily_chance(), 0.15), "Freelancer chance is 15 %")
	freelancer_events.advance_day(4)
	_check(_started.is_empty(), "a 15 % roll misses a value of the 15-20 % band")

	var startup_world: Dictionary = _new_world(STARTUP, 1000)
	var startup_events: UnexpectedEvents = _new_events(startup_world, BOUNDARY_SEED)
	_check(is_equal_approx(startup_events.get_daily_chance(), 0.20), "Startup chance is 20 %")
	startup_events.advance_day(4)
	_check(_started.size() == 1, "the same value starts an event at 20 %")


func _test_ai_outage_uses_the_contingency_factor_for_two_hours() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(ENTERPRISE, 220000)
	var station: StringName = _add_tooled_station(world, 4)
	var employee_id: StringName = _hire(world, false)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	var normal_factor: float = events.get_station_work_factor(station)
	_check(is_equal_approx(normal_factor, 5.0), "the tier IV station works at 5.0")
	_check(events.can_employee_work(employee_id), "the employee can work outside an outage")

	_check(events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "the AI outage starts")
	_check(_started.size() == 1 and _started[0] == UnexpectedEvents.EVENT_AI_OUTAGE, "the start is announced")
	_check(events.is_ai_outage_active(), "the outage is active")
	_check(is_equal_approx(events.get_station_work_factor(station), 0.5), "stations fall to contingency 0.5")
	_check(not events.can_employee_work(employee_id), "employees idle during the outage")
	_check(events.get_remaining_hours(UnexpectedEvents.EVENT_AI_OUTAGE) == 2, "the outage lasts two hours")

	events.advance_hour(9)
	_check(events.is_ai_outage_active(), "one hour is not enough")
	_check(events.get_remaining_hours(UnexpectedEvents.EVENT_AI_OUTAGE) == 1, "one hour is left")
	_check(_ended.is_empty(), "nothing ended after one hour")
	events.advance_hour(10)
	_check(not events.is_ai_outage_active(), "the outage ends after two hours")
	_check(_ended.size() == 1 and _ended[0] == UnexpectedEvents.EVENT_AI_OUTAGE, "the end is announced")
	_check(is_equal_approx(events.get_station_work_factor(station), normal_factor), "the station recovers its factor")
	_check(events.can_employee_work(employee_id), "the employee works again")


func _test_hour_events_end_at_the_day_change() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(ENTERPRISE, 220000)
	var station: StringName = _add_tooled_station(world, 4)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	_check(events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "the outage starts at 22:00")
	events.advance_hour(23)
	_check(events.get_remaining_hours(UnexpectedEvents.EVENT_AI_OUTAGE) == 1, "one outage hour is left at bedtime")
	_check(events.trigger_event(UnexpectedEvents.EVENT_CONNECTIVITY), "a connectivity event starts too")
	_ended.clear()
	events.advance_day(2)
	_check(not events.is_ai_outage_active(), "the outage does not survive the night")
	_check(events.is_service_available(UnexpectedEvents.SERVICE_CREWS), "Crews is available the next morning")
	_check(is_equal_approx(events.get_station_work_factor(station), 5.0), "the station recovers its factor")
	_check(_ended.count(UnexpectedEvents.EVENT_AI_OUTAGE) == 1, "the outage end is announced once")
	_check(_ended.count(UnexpectedEvents.EVENT_CONNECTIVITY) == 1, "the connectivity end is announced once")
	events.advance_day(2)
	_check(_ended.size() == 2, "a replayed day ends nothing twice")


func _test_the_roll_follows_the_run_seed_and_day() -> void:
	var first: Array[StringName] = _events_after_day_four(7, 111)
	var second: Array[StringName] = _events_after_day_four(7, 222)
	_check(first == second, "the same run seed and day give the same event whatever the RNG state was")
	var outcomes: Dictionary = {}
	for run_seed in range(1, 40):
		outcomes[str(_events_after_day_four(run_seed, 1))] = true
	_check(outcomes.size() > 1, "the run seed changes the draw")


## Starts a fresh Startup world whose injected RNG sits at [param rng_state],
## then changes to day 4 under [param run_seed]. Returns the events that started.
func _events_after_day_four(run_seed: int, rng_state: int) -> Array[StringName]:
	_reset_signals()
	var world: Dictionary = _new_world(STARTUP, 1000)
	var events: UnexpectedEvents = _new_events(world, rng_state)
	var started: Array[StringName] = []
	for day in range(2, 5):
		_started.clear()
		events.advance_day(day, run_seed)
		started.append_array(_started)
		for id in events.get_active_events():
			started.append(StringName("active_%s" % id))
		events.advance_hour(9)
		events.advance_hour(10)
	return started


func _test_absence_keeps_the_salary_and_ends_next_day() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(STARTUP, 100000)
	var employee_id: StringName = _hire(world)
	var employee: Dictionary = _employee(world, employee_id)
	var salary: int = int(employee["salary"])
	var economy: EconomyState = world["economy"]
	var company: CompanyState = world["company"]
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)

	_check(events.trigger_event(UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE), "the absence starts")
	_check(_started.size() == 1 and _started[0] == UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE, "the start is announced")
	_check(events.is_employee_absent(employee_id), "one employee is absent")
	_check(events.get_absent_employee_id() == employee_id, "the absent employee is exposed")
	_check(not events.can_employee_work(employee_id), "the absent employee cannot work")
	_check(events.get_event_detail(UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE) == employee["display_name"], "the detail names the employee")
	_check(events.get_remaining_days(UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE) == 1, "the absence lasts the day")

	var balance_before: int = economy.get_balance()
	company.advance_day(2)
	_check(economy.get_balance() == balance_before - salary, "the absent employee is still paid")
	events.advance_day(2)
	_check(_ended.size() == 1 and _ended[0] == UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE, "the end is announced on the next day")
	_check(not events.is_employee_absent(employee_id), "the employee is back")
	_check(events.can_employee_work(employee_id), "the employee can work again")


func _test_requirements_change_temporarily_modifies_a_project() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(STARTUP, 100000)
	_add_active_project(world, PROJECT)
	_add_active_project(world, OTHER_PROJECT)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)

	_check(events.trigger_event(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE), "the requirements change starts")
	_check(_started.size() == 1 and _started[0] == UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE, "the start is announced")
	var project_id: StringName = events.get_requirements_project_id()
	_check(project_id == PROJECT or project_id == OTHER_PROJECT, "an active project is affected")
	_check(events.has_extra_requirement(project_id), "the project carries the extra requirement")
	_check(is_equal_approx(events.get_project_quality_delta(project_id), -10.0), "the quality modifier comes from data")
	var untouched: StringName = OTHER_PROJECT if project_id == PROJECT else PROJECT
	_check(is_zero_approx(events.get_project_quality_delta(untouched)), "the other project is untouched")
	_check(events.get_remaining_days(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE) == 1, "the requirement lasts the day")

	events.advance_day(2)
	_check(_ended.size() == 1 and _ended[0] == UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE, "the end is announced")
	_check(not events.has_extra_requirement(project_id), "the modifier is temporary")
	_check(is_zero_approx(events.get_project_quality_delta(project_id)), "the quality modifier is gone")


func _test_connectivity_blocks_crews_and_scrolltok_for_one_hour() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(FREELANCER, 1000)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	_check(events.is_service_available(UnexpectedEvents.SERVICE_CREWS), "Crews works before the event")
	_check(events.is_service_available(UnexpectedEvents.SERVICE_SCROLLTOK), "ScrollTok works before the event")

	_check(events.trigger_event(UnexpectedEvents.EVENT_CONNECTIVITY), "the connectivity event starts")
	_check(_started.size() == 1 and _started[0] == UnexpectedEvents.EVENT_CONNECTIVITY, "the start is announced")
	_check(not events.is_service_available(UnexpectedEvents.SERVICE_CREWS), "Crews is unavailable")
	_check(not events.is_service_available(UnexpectedEvents.SERVICE_SCROLLTOK), "ScrollTok is unavailable")
	_check(events.is_service_available(&"linkedout"), "other services keep working")
	_check(events.get_blocked_services().size() == 2, "the blocked services come from data")
	_check(events.get_remaining_hours(UnexpectedEvents.EVENT_CONNECTIVITY) == 1, "the event lasts one hour")

	events.advance_hour(9)
	_check(_ended.size() == 1 and _ended[0] == UnexpectedEvents.EVENT_CONNECTIVITY, "the end is announced after one hour")
	_check(events.is_service_available(UnexpectedEvents.SERVICE_CREWS), "Crews answers again")
	_check(events.is_service_available(UnexpectedEvents.SERVICE_SCROLLTOK), "ScrollTok answers again")


func _test_events_without_a_target_do_not_start() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(STARTUP, 100000)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	_check(not events.trigger_event(UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE), "no employee, no absence")
	_check(not events.trigger_event(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE), "no active project, no requirement")
	_check(_started.is_empty(), "rejected starts emit nothing")
	_check(events.get_active_events().is_empty(), "rejected starts leave no state")


func _test_invalid_config_is_rejected() -> void:
	_reset_signals()
	var world: Dictionary = _new_world(STARTUP, 100000)
	var broken := EventsConfigData.new()
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED, broken)
	_check(not events.is_configured(), "an empty config is invalid")
	events.advance_day(4)
	_check(_started.is_empty(), "an invalid config never rolls")
	_check(not events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "an invalid config never starts an event")


func _test_event_start_stress_comes_from_data() -> void:
	_reset_signals()
	var expected: Dictionary[StringName, float] = {
		UnexpectedEvents.EVENT_AI_OUTAGE: 0.05,
		UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE: 0.05,
		UnexpectedEvents.EVENT_CONNECTIVITY: 0.03,
		UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE: 0.0,
	}
	for data: UnexpectedEventData in CONFIG.events:
		_check(
			is_equal_approx(data.start_stress_delta / 100.0, expected[data.id]),
			"the config gives '%s' its start stress" % data.id
		)

	var world: Dictionary = _new_world(FREELANCER, 1000)
	var events: UnexpectedEvents = _new_events(world, ROLL_SEED)
	_check(is_zero_approx(events.get_start_stress(UnexpectedEvents.EVENT_AI_OUTAGE)), "an inactive event adds no stress")
	_check(events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "the AI outage starts")
	_check(is_equal_approx(events.get_start_stress(UnexpectedEvents.EVENT_AI_OUTAGE), 0.05), "the AI outage start adds 5 stress")
	_check(events.trigger_event(UnexpectedEvents.EVENT_CONNECTIVITY), "the connectivity event starts")
	_check(is_equal_approx(events.get_start_stress(UnexpectedEvents.EVENT_CONNECTIVITY), 0.03), "the connectivity start adds 3 stress")

	_check(is_equal_approx(CONFIG.crews_banner_stress_delta, 10.0), "a Crews banner adds 10 stress")
	_check(is_equal_approx(CONFIG.deadline_warning_stress_delta, 20.0), "a deadline warning adds 20 stress")
	_check(is_equal_approx(CONFIG.meeting_perfect_dopamine_delta, 5.0), "a perfect meeting adds 5 dopamine")
	_check(is_equal_approx(CONFIG.meeting_failed_stress_delta, 5.0), "a failed meeting adds 5 stress")


# --- Fixtures ---


func _new_world(stage: StringName, balance: int) -> Dictionary:
	var economy: EconomyState = EconomyStateScript.new(balance + _stage_fees(stage))
	var progression: CompanyProgression = ProgressionScript.new(economy)
	for next: StringName in [STARTUP, ENTERPRISE]:
		if CompanyProgression.STAGES.find(next) <= CompanyProgression.STAGES.find(stage):
			progression.try_promote(next, 1)
	var contracts: ContractsState = ContractsStateScript.new()
	var company: CompanyState = CompanyStateScript.new(economy, progression, contracts)
	var clock := GameClock.new()
	clock.from_save({"day": 1, "elapsed": 0.0})
	_clocks.append(clock)
	return {
		"economy": economy, "progression": progression, "contracts": contracts,
		"company": company, "clock": clock,
	}


func _new_events(world: Dictionary, seed_value: int, config: EventsConfigData = CONFIG) -> UnexpectedEvents:
	var clock: GameClock = world["clock"]
	var progression: CompanyProgression = world["progression"]
	var company: CompanyState = world["company"]
	var contracts: ContractsState = world["contracts"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var events: UnexpectedEvents = EventsScript.new(config, clock, progression, company, contracts, rng)
	events.event_started.connect(_on_event_started)
	events.event_ended.connect(_on_event_ended)
	return events


func _stage_fees(stage: StringName) -> int:
	var fees: int = 0
	for paid: StringName in [STARTUP, ENTERPRISE]:
		if CompanyProgression.STAGES.find(paid) <= CompanyProgression.STAGES.find(stage):
			fees += CompanyProgression.STAGE_FEES[paid]
	return fees


func _add_tooled_station(world: Dictionary, tier: int) -> StringName:
	var company: CompanyState = world["company"]
	_check(company.add_station(DESK, OFFICE), "setup: the staff station is placed")
	_check(company.change_tool(DESK, tier), "setup: the station buys tier %d" % tier)
	return DESK


func _hire(world: Dictionary, place_station: bool = true) -> StringName:
	var company: CompanyState = world["company"]
	if place_station:
		_check(company.add_station(DESK, OFFICE), "setup: the staff station is placed")
	var candidates: Array[Dictionary] = company.get_candidates()
	_check(not candidates.is_empty(), "setup: a candidate exists")
	if candidates.is_empty():
		return &""
	var candidate_id: StringName = candidates[0]["id"]
	var employee_id: StringName = company.hire(candidate_id)
	_check(employee_id != &"", "setup: the candidate is hired")
	return employee_id


func _employee(world: Dictionary, employee_id: StringName) -> Dictionary:
	var company: CompanyState = world["company"]
	for employee: Dictionary in company.get_employees():
		if employee["id"] == employee_id:
			return employee
	_check(false, "setup: the employee exists")
	return {}


func _add_active_project(world: Dictionary, project_id: StringName) -> void:
	var contracts: ContractsState = world["contracts"]
	_check(contracts.add_offer({
		"id": project_id, "client_id": &"client_a", "work_required": 1000.0,
		"agreed_price": 2400, "deadline_days": 6,
	}), "setup: the offer '%s' exists" % project_id)
	_check(contracts.accept(project_id, 1), "setup: the project '%s' is active" % project_id)


func _reset_signals() -> void:
	_started.clear()
	_ended.clear()


func _on_event_started(event_id: StringName) -> void:
	_started.append(event_id)


func _on_event_ended(event_id: StringName) -> void:
	_ended.append(event_id)


func _free_clocks() -> void:
	for clock: GameClock in _clocks:
		clock.free()
	_clocks.clear()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  failed: %s" % message)
