extends SceneTree
## Integration test: the unexpected events change staff work and project quality
## as the HUD announces (#164, CON-026, A08-006, A08-007, A08-008).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_event_effects.gd
##
## The real events, company, contracts and clock are composed through
## `EventEffects`, the same wiring the session uses. Each event is forced with
## `trigger_event()`, so no random roll is involved.

const CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")
const EventsScript: GDScript = preload("res://game/gameplay/events/unexpected_events.gd")
const EventEffectsScript: GDScript = preload("res://game/gameplay/events/event_effects.gd")

const OFFICE: StringName = &"startup_office"
const DESK: StringName = &"desk_1"
const PROJECT: StringName = &"project_landing"
const TOP_TIER: int = 4

var _failures: int = 0
var _clocks: Array[GameClock] = []


func _initialize() -> void:
	_test_absent_employee_adds_no_work()
	_test_requirements_change_moves_quality_and_restores_it()
	_test_requirements_change_survives_a_load()
	_test_requirements_revert_reaches_a_late_contract()
	_test_a_clamped_change_restores_only_what_it_took_after_a_load()
	_test_absent_employee_is_not_eligible_and_cannot_be_assigned()
	_test_ai_outage_drops_staff_work_to_the_contingency_factor()

	for clock in _clocks:
		clock.free()
	if _failures == 0:
		print("PASS test_event_effects")
	else:
		printerr("FAIL test_event_effects: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


## An Enterprise world (every tool level is available) with one developer on a
## level-[param tier] station working on [constant PROJECT]. Returns the
## collaborators and the event effects.
func _world(tier: int = 1) -> Dictionary:
	var economy: EconomyState = EconomyStateScript.new(
		300000 + CompanyProgression.STAGE_FEES[&"startup"] + CompanyProgression.STAGE_FEES[&"enterprise"])
	var progression: CompanyProgression = ProgressionScript.new(economy)
	progression.try_promote(&"startup", 1)
	progression.try_promote(&"enterprise", 1)
	var contracts: ContractsState = ContractsStateScript.new()
	var company: CompanyState = CompanyStateScript.new(economy, progression, contracts, func(_c: float) -> bool: return false)
	var clock := GameClock.new()
	clock.from_save({"day": 1, "elapsed": 0.0})
	_clocks.append(clock)
	company.add_station(DESK, OFFICE)
	company.change_tool(DESK, tier)
	var employee: StringName = &""
	for candidate: Dictionary in company.get_candidates():
		if candidate["role"] == CompanyState.ROLE_DEVELOPMENT:
			employee = company.hire(candidate["id"])
			break
	contracts.add_offer({"id": PROJECT, "client_id": &"client_a", "work_required": 5000.0,
		"agreed_price": 2400, "deadline_days": 6})
	contracts.accept(PROJECT, 1)
	company.assign(employee, PROJECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var events: UnexpectedEvents = EventsScript.new(CONFIG, clock, progression, company, contracts, rng)
	var effects: EventEffects = EventEffectsScript.new(events, company, contracts)
	company.set_player_room(&"elsewhere")
	return {"company": company, "contracts": contracts, "events": events, "effects": effects, "employee": employee}


## Two worked hours, 09:00 to 11:00, and the work they add to [constant PROJECT].
func _two_hours(world: Dictionary) -> float:
	var company: CompanyState = world["company"]
	var contracts: ContractsState = world["contracts"]
	var before: float = contracts.get_work_done(PROJECT)
	company.advance_hour(10)
	company.advance_hour(11)
	return contracts.get_work_done(PROJECT) - before


func _test_absent_employee_adds_no_work() -> void:
	var control: Dictionary = _world()
	_check(_two_hours(control) > 0.0, "setup: a present employee works")

	var world: Dictionary = _world()
	var events: UnexpectedEvents = world["events"]
	_check(events.trigger_event(UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE), "the absence starts")
	_check(events.is_employee_absent(world["employee"]), "the only employee is absent")
	_check(is_zero_approx(_two_hours(world)), "the absent employee adds 0 work over two hours")
	var company: CompanyState = world["company"]
	_check(company.get_employees()[0]["status"] == CompanyState.STATUS_IDLE, "the team view shows the absent employee idle")
	events.advance_day(2)
	company.advance_day(2)
	_check(_two_hours(world) > 0.0, "the employee is back and works the next day")


func _test_requirements_change_moves_quality_and_restores_it() -> void:
	var world: Dictionary = _world()
	var events: UnexpectedEvents = world["events"]
	var contracts: ContractsState = world["contracts"]
	var before: float = contracts.get_quality(PROJECT)
	_check(events.trigger_event(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE), "the requirements change starts")
	_check(is_equal_approx(contracts.get_quality(PROJECT), before + events.get_project_quality_delta(PROJECT)),
		"the project quality moves by the event's delta")
	events.advance_day(2)
	_check(is_equal_approx(contracts.get_quality(PROJECT), before), "the quality is restored when the event ends")

	var low: Dictionary = _world()
	var low_contracts: ContractsState = low["contracts"]
	low_contracts.apply_quality_delta(PROJECT, -low_contracts.get_quality(PROJECT) + 4.0)
	var low_events: UnexpectedEvents = low["events"]
	low_events.trigger_event(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE)
	_check(is_zero_approx(low_contracts.get_quality(PROJECT)), "the quality clamps at zero")
	low_events.advance_day(2)
	_check(is_equal_approx(low_contracts.get_quality(PROJECT), 4.0), "a clamped change restores only what it took")


func _test_requirements_change_survives_a_load() -> void:
	var world: Dictionary = _world()
	var events: UnexpectedEvents = world["events"]
	var contracts: ContractsState = world["contracts"]
	var before: float = contracts.get_quality(PROJECT)
	events.trigger_event(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE)
	var saved_events: Dictionary = bytes_to_var(var_to_bytes(events.to_save()))
	var saved_contracts: Dictionary = bytes_to_var(var_to_bytes(contracts.to_save()))

	var reloaded: Dictionary = _world()
	var reloaded_events: UnexpectedEvents = reloaded["events"]
	var reloaded_contracts: ContractsState = reloaded["contracts"]
	_check(reloaded_contracts.from_save(saved_contracts), "the contracts load")
	_check(reloaded_events.from_save(saved_events), "the events load")
	var effects: EventEffects = reloaded["effects"]
	effects.adopt_active_events()
	reloaded_events.advance_day(2)
	_check(is_equal_approx(reloaded_contracts.get_quality(PROJECT), before), "an event loaded mid-way still restores the quality")


func _test_requirements_revert_reaches_a_late_contract() -> void:
	var world: Dictionary = _world()
	var events: UnexpectedEvents = world["events"]
	var contracts: ContractsState = world["contracts"]
	var before: float = contracts.get_quality(PROJECT)
	events.trigger_event(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE)
	# The session runs contracts.advance_day before events.advance_day.
	_check(contracts.advance_day(8) == 1, "setup: the project turns late on the day change")
	_check(contracts.get_status(PROJECT) == ContractsState.STATUS_LATE, "setup: the contract is late")
	events.advance_day(2)
	_check(is_equal_approx(contracts.get_quality(PROJECT), before), "a late contract still gets its quality back")


func _test_a_clamped_change_restores_only_what_it_took_after_a_load() -> void:
	var world: Dictionary = _world()
	var events: UnexpectedEvents = world["events"]
	var contracts: ContractsState = world["contracts"]
	var effects: EventEffects = world["effects"]
	contracts.apply_quality_delta(PROJECT, -contracts.get_quality(PROJECT) + 4.0)
	events.trigger_event(UnexpectedEvents.EVENT_REQUIREMENTS_CHANGE)
	_check(is_zero_approx(contracts.get_quality(PROJECT)), "setup: the change clamped at zero (it took 4 of 10)")
	var saved_events: Dictionary = bytes_to_var(var_to_bytes(events.to_save()))
	var saved_contracts: Dictionary = bytes_to_var(var_to_bytes(contracts.to_save()))
	var saved_effects: Dictionary = bytes_to_var(var_to_bytes(effects.to_save()))

	var reloaded: Dictionary = _world()
	reloaded["contracts"].from_save(saved_contracts)
	reloaded["events"].from_save(saved_events)
	_check(reloaded["effects"].from_save(saved_effects), "the effects section loads")
	reloaded["effects"].adopt_active_events()
	reloaded["events"].advance_day(2)
	_check(is_equal_approx(reloaded["contracts"].get_quality(PROJECT), 4.0),
		"after a load the revert gives back the 4 points it took, not the configured 10")

	var legacy: Dictionary = _world()
	legacy["contracts"].from_save(saved_contracts)
	legacy["events"].from_save(saved_events)
	legacy["effects"].adopt_active_events()
	legacy["events"].advance_day(2)
	_check(is_equal_approx(legacy["contracts"].get_quality(PROJECT), 10.0),
		"a save without the effects section falls back to the configured delta")
	var bad: Dictionary = {"applied": {PROJECT: "x"}}
	_check(not legacy["effects"].from_save(bad), "a malformed effects section is rejected")


func _test_absent_employee_is_not_eligible_and_cannot_be_assigned() -> void:
	var world: Dictionary = _world()
	var company: CompanyState = world["company"]
	var events: UnexpectedEvents = world["events"]
	var employee: StringName = world["employee"]
	company.assign(employee, &"")
	company.advance_hour(10)
	_check(company.get_eligible_developers().size() == 1, "setup: the free developer is eligible")
	events.trigger_event(UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE)
	_check(company.get_eligible_developers().is_empty(), "an absent developer is not eligible")
	_check(company.get_free_developers().is_empty(), "nor free")
	_check(not company.assign(employee, PROJECT), "an absent developer is refused a project")
	_check(company.assign(employee, &""), "taking the assignment away still works")
	events.advance_day(2)
	company.advance_day(2)
	company.advance_hour(10)
	_check(company.assign(employee, PROJECT), "the developer takes a project again once back")


func _test_ai_outage_drops_staff_work_to_the_contingency_factor() -> void:
	var normal: Dictionary = _world(TOP_TIER)
	var normal_work: float = _two_hours(normal)
	_check(normal_work > 0.0, "setup: the level IV station produces without an event")
	var world: Dictionary = _world(TOP_TIER)
	var events: UnexpectedEvents = world["events"]
	_check(events.trigger_event(UnexpectedEvents.EVENT_AI_OUTAGE), "the outage starts")
	var contingency: float = CompanyState.TOOL_TIERS[CompanyState.CONTINGENCY_TIER].work_factor
	var top: float = CompanyState.TOOL_TIERS[TOP_TIER].work_factor
	_check(is_equal_approx(_two_hours(world), normal_work * contingency / top),
		"staff work during the outage equals the contingency factor")
	_check(is_equal_approx(world["contracts"].get_quality(PROJECT), normal["contracts"].get_quality(PROJECT)),
		"the outage hours earn no tool quality bonus")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  failed: %s" % message)
