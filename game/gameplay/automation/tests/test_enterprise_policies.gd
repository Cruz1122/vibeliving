extends SceneTree
## Headless unit test for Enterprise policies and roles (#124).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/automation/tests/test_enterprise_policies.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")
const EmployeeVitalsConfigScript: GDScript = preload("res://game/gameplay/company/employee_vitals_config.gd")
const EnterprisePoliciesScript: GDScript = preload("res://game/gameplay/automation/enterprise_policies.gd")

const OFFICE: StringName = &"startup_office"
const HALL: StringName = &"startup_hall"
const GOOD: StringName = &"offer_good"
const BAD: StringName = &"offer_bad"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1
const EPSILON: float = 0.0001

var _failures: int = 0
var _economy: EconomyState = null
var _progression: CompanyProgression = null
var _contracts: ContractsState = null
var _distracted: bool = false


func _initialize() -> void:
	_test_enterprise_candidates_include_policy_roles()
	_test_policies_take_and_assign_offers()
	_test_operations_runs_without_crews_admin()
	_test_operations_runs_on_day_twelve()
	_test_operations_accepts_nothing_when_every_policy_is_disabled()
	_test_operations_defers_stored_offers_above_the_difficulty_limit()
	_test_operations_records_the_reserve_before_it_is_consumed()
	_test_policy_rejected_offers_leave_the_board()
	_test_decision_log_is_bounded()
	_test_min_profit_subtracts_the_estimated_staff_cost()
	_test_viable_deadline_needs_the_estimate_to_fit()
	_test_estimate_uses_literal_nominal_numbers()
	_test_capacity_rejection_keeps_the_offer_open()
	_test_offer_without_staff_on_shift_survives_until_staff_can_take_it()
	_test_operations_without_policies_explains_itself_once_a_day()
	_test_policy_filters()
	_test_reserve_and_assignment_share_one_eligible_list()
	_test_missing_role_does_not_run()
	_test_stressed_employee_makes_wrong_decisions()
	_test_error_chance_formula()
	_test_manual_intervention()
	_test_policy_validation()

	if _failures == 0:
		print("PASS test_enterprise_policies")
	else:
		printerr("FAIL test_enterprise_policies: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _company_at(
	stage: StringName,
	balance: int = 100000,
	initial_stress: float = 0.20,
	distracted: bool = false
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
	var config: EmployeeVitalsConfig = EmployeeVitalsConfigScript.new()
	config.initial_stress = initial_stress
	var company: CompanyState = CompanyStateScript.new(_economy, _progression, _contracts, _roll, config)
	for index in 4:
		company.add_station(StringName("desk_%d" % index), OFFICE)
	return company


func _roll(_chance: float) -> bool:
	return _distracted


func _never_error(_chance: float) -> bool:
	return false


func _always_error(_chance: float) -> bool:
	return true


func _hire_role(company: CompanyState, role: StringName, level: StringName = &"") -> StringName:
	for candidate in company.get_candidates():
		if candidate["role"] != role:
			continue
		if level != &"" and candidate["level"] != level:
			continue
		return company.hire(candidate["id"])
	return &""


func _hire_admin_profile(company: CompanyState, duty: StringName) -> StringName:
	var archetype: String = "coordinador_reuniones" if duty == &"crews" else "experto_parecer_productivo"
	for candidate in company.get_candidates():
		if String(candidate["id"]).contains(archetype):
			return company.hire(candidate["id"])
	return &""


## Enterprise company with one coordination employee, one acquisition employee
## and one junior developer.
func _policy_company(
	initial_stress: float = 0.20,
	distracted: bool = false,
	error_roll: Callable = Callable()
) -> Dictionary:
	var company: CompanyState = _company_at(&"enterprise", 100000, initial_stress, distracted)
	var coordination: StringName = _hire_admin_profile(company, &"crews")
	var acquisition: StringName = _hire_admin_profile(company, &"")
	var developer: StringName = _hire_role(company, CompanyState.ROLE_DEVELOPMENT, &"junior")
	# Only a developer at a station with level I, on shift, takes projects (EMP-009).
	company.change_tool(_employee(company, developer)["station_id"], 1)
	company.advance_hour(9)
	var policies: EnterprisePolicies = EnterprisePoliciesScript.new(
		company, _contracts, error_roll if error_roll.is_valid() else _never_error
	)
	return {
		"company": company,
		"contracts": _contracts,
		"policies": policies,
		"coordination": coordination,
		"acquisition": acquisition,
		"developer": developer,
	}


## The default price leaves a profit above 500 after the staff cost of 100 work
## units (4 workdays of a 150-lucas junior), so a min-profit policy of 500 takes it.
func _add_offer(
	contract_id: StringName,
	price: int = 2000,
	deadline_days: int = 5,
	work: float = 100.0
) -> bool:
	return _contracts.add_offer({
		"id": contract_id, "client_id": &"client_a", "work_required": work,
		"agreed_price": price, "deadline_days": deadline_days,
	})


func _employee(company: CompanyState, employee_id: StringName) -> Dictionary:
	for employee in company.get_employees():
		if employee["id"] == employee_id:
			return employee
	return {}


func _test_enterprise_candidates_include_policy_roles() -> void:
	var startup: CompanyState = _company_at(&"startup")
	for candidate in startup.get_candidates():
		_check(candidate["role"] == CompanyState.ROLE_DEVELOPMENT, "Startup only offers developers")

	var company: CompanyState = _company_at(&"enterprise")
	var roles: Array[StringName] = []
	for candidate in company.get_candidates():
		roles.append(candidate["role"])
	_check(roles.count(CompanyState.ROLE_ADMINISTRATIVE) == 2, "Enterprise offers two administrative profiles")
	_check(roles.has(CompanyState.ROLE_DEVELOPMENT), "Enterprise still offers a developer")

	var coordination: StringName = _hire_admin_profile(company, &"crews")
	var acquisition: StringName = _hire_admin_profile(company, &"")
	_check(coordination != &"", "the coordination employee is hireable")
	_check(acquisition != &"", "the acquisition employee is hireable")
	_check(company.get_employee_role(coordination) == CompanyState.ROLE_ADMINISTRATIVE, "the coordinator has the administrative role")
	_check(company.get_employee_role(acquisition) == CompanyState.ROLE_ADMINISTRATIVE, "the acquisition profile has the administrative role")
	_check(_employee(company, coordination)["admin_duty"] == &"crews", "coordination responsibility remains distinct")
	_check(_employee(company, acquisition)["admin_duty"] == &"", "acquisition responsibility remains distinct")
	var attributes: Dictionary = _employee(company, coordination)["attributes"]
	_check(attributes.has("social"), "the team view receives the social attribute")
	_check(company.get_employee_social_skill(coordination) > 0.5, "the coordinator has a high social skill")

	_check(_add_offer(GOOD), "the project offer is registered")
	_check(_contracts.accept(GOOD, 1), "the project is active")
	_check(not company.assign(coordination, GOOD), "a non-development employee cannot take a project")
	company.set_player_room(HALL)
	company.advance_hour(10)
	_check(_employee(company, coordination)["status"] == CompanyState.STATUS_WORKING,
		"a coordination employee works without a tool")
	_check(_contracts.get_work_done(GOOD) == 0.0, "a coordination employee produces no work units")


func _test_policies_take_and_assign_offers() -> void:
	var setup: Dictionary = _policy_company()
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	var developer: StringName = setup["developer"]
	var decisions_seen: Array[Dictionary] = []
	policies.decision_made.connect(func(decision: Dictionary) -> void: decisions_seen.append(decision))
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true), "min profit is enabled")
	_check(_add_offer(GOOD, 2000), "the profitable offer is registered")
	_check(_add_offer(BAD, 100), "the unprofitable offer is registered")

	var decisions: Array[Dictionary] = policies.run_day(1)
	_check(decisions.size() == 2, "both offers are evaluated")
	_check(decisions_seen.size() == 2, "every decision emits its signal")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_ACTIVE, "the valid offer is accepted")
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_CANCELLED,
		"the invalid offer is declined and leaves the board (BUG-D3)")
	_check(_employee(company, developer)["project_id"] == GOOD, "the project goes to the free developer")
	_check(not decisions[0].get("wrong", true), "the normal decisions are right")
	_check(policies.matches_policies(_contracts.get_contract(GOOD)), "the accepted contract matches")
	_check(not policies.matches_policies(_contracts.get_contract(BAD)), "the rejected contract does not match")


func _test_policy_filters() -> void:
	var setup: Dictionary = _policy_company()
	var policies: EnterprisePolicies = setup["policies"]
	_check(policies.set_policy(EnterprisePolicies.POLICY_VIABLE_DEADLINE, 3, true), "deadline policy is enabled")
	_check(policies.set_policy(EnterprisePolicies.POLICY_MAX_DIFFICULTY, 3, true), "difficulty policy is enabled")

	var short: Dictionary = {"id": &"s", "agreed_price": 1000, "deadline_days": 2, "difficulty": 1}
	var hard: Dictionary = {"id": &"h", "agreed_price": 1000, "deadline_days": 4, "difficulty": 4}
	var valid: Dictionary = {"id": &"v", "agreed_price": 1000, "deadline_days": 4, "difficulty": 3}
	var unknown: Dictionary = {"id": &"u", "agreed_price": 1000, "deadline_days": 4}
	_check(not policies.matches_policies(short), "a deadline below the policy is rejected")
	_check(not policies.matches_policies(hard), "a difficulty above the policy is rejected")
	_check(policies.matches_policies(valid), "an offer inside both policies matches")
	_check(not policies.matches_policies(unknown), "unknown difficulty is deferred by the difficulty policy")
	policies.set_difficulty_source(func(id: StringName) -> int: return 2 if id == &"u" else -1)
	_check(policies.matches_policies(unknown), "a catalog difficulty within the limit matches")
	_check(not policies.matches_policies({"id": &"w", "agreed_price": 1000, "deadline_days": 4}),
		"an offer unknown to the catalog is still deferred")

	_check(policies.set_policy(EnterprisePolicies.POLICY_VIABLE_DEADLINE, 1, false), "deadline policy is disabled")
	_check(policies.set_policy(EnterprisePolicies.POLICY_MAX_DIFFICULTY, 1, false), "difficulty policy is disabled")
	_check(policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 1, true), "reserve policy is enabled")
	_check(not policies.matches_policies(valid), "the reserve keeps the last free developer")
	_check(policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 0, true), "the reserve is lowered")
	_check(policies.matches_policies(valid), "with no reserve the free developer is usable")


func _test_reserve_and_assignment_share_one_eligible_list() -> void:
	var setup: Dictionary = _policy_company()
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	var licensed: StringName = setup["developer"]
	company.advance_day(2)
	company.advance_hour(9)
	var unlicensed: StringName = _hire_role(company, CompanyState.ROLE_DEVELOPMENT, &"")
	_check(unlicensed != &"", "a second developer is hired at a station without a tool")
	_check(company.get_free_developers().size() == 2, "both developers are free")
	var eligible: Array[Dictionary] = company.get_eligible_developers()
	_check(eligible.size() == 1 and eligible[0]["id"] == licensed, "only the licensed developer is eligible")
	_check(policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 1, true), "reserve 1 is enabled")
	_check(_add_offer(GOOD), "the offer is registered")
	_check(not policies.matches_policies(_contracts.get_contract(GOOD)),
		"a contingency developer does not count as the reserve")
	_check(policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 1, false), "reserve is disabled")
	_check(company.change_tool(_employee(company, unlicensed)["station_id"], 1), "the second station is subscribed")
	_check(_employee(company, unlicensed)["status"] != CompanyState.STATUS_OFF_SHIFT, "the second developer is on shift")
	_check(company.get_eligible_developers().size() == 2, "both developers are eligible once licensed")
	company.advance_hour(20)
	_check(company.get_eligible_developers().is_empty(), "off-shift developers are not eligible")
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true), "min profit is enabled")
	var decision: Dictionary = policies.evaluate_offer(_contracts.get_contract(GOOD), 1)
	_check(decision.get("reason") == &"no_free_developer" and not decision.get("accepted", false),
		"no eligible developer: the offer stays open")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_OFFER, "the offer is not accepted without a developer")
	_check(policies.accept_manually(GOOD, 1) and policies.assign_manually(GOOD, unlicensed),
		"the manual path still assigns any developer")


func _test_operations_runs_without_crews_admin() -> void:
	var company: CompanyState = _company_at(&"enterprise")
	var developer: StringName = _hire_role(company, CompanyState.ROLE_DEVELOPMENT, &"junior")
	var operations: StringName = _hire_admin_profile(company, &"")
	_check(company.assign_admin_duty(operations, CompanyState.DUTY_OPERATIONS), "admin receives operations duty")
	company.use_physical_offices()
	var ready: Dictionary = {}
	for employee: Dictionary in company.get_employees():
		ready[employee["station_id"]] = "enterprise_office"
		company.change_tool(employee["station_id"], 1)
	company.sync_workstations(ready, true)
	for employee: Dictionary in company.get_employees():
		_check(company.deposit_pay(employee["id"], int(employee["salary"])), "employee payroll is funded")
	company.advance_hour(9)
	var policies: EnterprisePolicies = EnterprisePoliciesScript.new(company, _contracts, _never_error)
	_check(_add_offer(GOOD), "operations offer is registered")
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 0, true), "operations is delegated explicitly")
	var decisions: Array[Dictionary] = policies.run_operations(1)
	_check(decisions.size() == 1 and decisions[0]["accepted"], "operations accepts without a crew admin")
	_check(_employee(company, developer)["project_id"] == GOOD, "operations assigns available developer")
	_check(policies.run_operations(1).is_empty(), "re-entry does not repeat accepted offers")


func _test_operations_runs_on_day_twelve() -> void:
	var company: CompanyState = _company_at(&"enterprise")
	_hire_role(company, CompanyState.ROLE_DEVELOPMENT, &"junior")
	var operations: StringName = _hire_admin_profile(company, &"")
	company.assign_admin_duty(operations, CompanyState.DUTY_OPERATIONS)
	company.use_physical_offices()
	var ready: Dictionary = {}
	for employee: Dictionary in company.get_employees():
		ready[employee["station_id"]] = "enterprise_office"
		company.change_tool(employee["station_id"], 1)
	company.sync_workstations(ready, true)
	for employee: Dictionary in company.get_employees():
		company.deposit_pay(employee["id"], int(employee["salary"]))
	company.advance_hour(9)
	var policies: EnterprisePolicies = EnterprisePoliciesScript.new(company, _contracts, _never_error)
	_check(_add_offer(GOOD), "day 12 offer is registered")
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 0, true)
	var decisions: Array[Dictionary] = policies.run_operations(12)
	_check(decisions.size() == 1 and decisions[0]["accepted"], "operations accepts on day 12")


## Enterprise company with an operations admin and [param developers] licensed,
## paid developers in physical offices. Returns {company, policies}.
func _operations_setup(developers: int = 1) -> Dictionary:
	var company: CompanyState = _company_at(&"enterprise")
	for index in developers:
		# Enterprise offers one developer candidate per day.
		if index > 0:
			company.advance_day(index + 1)
		_hire_role(company, CompanyState.ROLE_DEVELOPMENT)
	var operations: StringName = _hire_admin_profile(company, &"")
	company.assign_admin_duty(operations, CompanyState.DUTY_OPERATIONS)
	company.use_physical_offices()
	var ready: Dictionary = {}
	for employee: Dictionary in company.get_employees():
		ready[employee["station_id"]] = "enterprise_office"
		company.change_tool(employee["station_id"], 1)
	company.sync_workstations(ready, true)
	for employee: Dictionary in company.get_employees():
		company.deposit_pay(employee["id"], int(employee["salary"]))
	company.advance_hour(9)
	return {"company": company,
		"policies": EnterprisePoliciesScript.new(company, _contracts, _never_error)}


func _test_operations_accepts_nothing_when_every_policy_is_disabled() -> void:
	var setup: Dictionary = _operations_setup()
	var policies: EnterprisePolicies = setup["policies"]
	_add_offer(GOOD)
	_check(policies.run_operations(1).is_empty(), "no policy enabled: operations accepts nothing")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_OFFER, "the offer stays on the board")
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 5000, true)
	policies.run_operations(1)
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 5000, false)
	_add_offer(BAD)
	_check(policies.run_operations(1).is_empty(), "switching the last policy off does not widen acceptance")
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_OFFER, "the later offer is not taken")


func _test_operations_defers_stored_offers_above_the_difficulty_limit() -> void:
	var setup: Dictionary = _operations_setup()
	var policies: EnterprisePolicies = setup["policies"]
	policies.set_difficulty_source(func(id: StringName) -> int: return 5 if id == BAD else 1)
	policies.set_policy(EnterprisePolicies.POLICY_MAX_DIFFICULTY, 2, true)
	_add_offer(BAD)
	_add_offer(GOOD)
	var decisions: Array[Dictionary] = policies.run_operations(1)
	_check(decisions.size() == 1 and decisions[0]["offer_id"] == GOOD, "only the easy stored offer is taken")
	_check(_contracts.get_status(BAD) != ContractsState.STATUS_ACTIVE, "the difficulty 5 stored offer is not accepted")

	var unknown_setup: Dictionary = _operations_setup()
	var unknown_policies: EnterprisePolicies = unknown_setup["policies"]
	unknown_policies.set_policy(EnterprisePolicies.POLICY_MAX_DIFFICULTY, 5, true)
	_add_offer(GOOD)
	_check(unknown_policies.run_operations(1).is_empty(), "an unknown difficulty is deferred while the filter is on")


func _test_operations_records_the_reserve_before_it_is_consumed() -> void:
	var setup: Dictionary = _operations_setup(2)
	var policies: EnterprisePolicies = setup["policies"]
	policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 1, true)
	_add_offer(GOOD)
	var decisions: Array[Dictionary] = policies.run_operations(1)
	_check(decisions.size() == 1 and decisions[0]["accepted"], "reserve + 1 free developers: the offer is taken")
	_check(decisions[0]["matches_policies"], "the decision keeps the result of the check before the assignment")
	_check(policies.get_last_decisions()[0]["matches_policies"], "the logged decision agrees")


func _test_policy_rejected_offers_leave_the_board() -> void:
	var setup: Dictionary = _policy_company()
	var policies: EnterprisePolicies = setup["policies"]
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true)
	_add_offer(BAD, 100)
	var esteem_before: float = _contracts.get_contract(BAD)["client_esteem"]
	var decisions: Array[Dictionary] = policies.run_day(1)
	_check(decisions.size() == 1 and decisions[0]["reason"] == &"policy_rejected", "the offer is rejected by policy")
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_CANCELLED, "the rejected offer is declined")
	_check(_contracts.get_ids_with_status(ContractsState.STATUS_OFFER).is_empty(), "the board is free for new offers")
	_check(is_equal_approx(float(_contracts.get_contract(BAD)["client_esteem"]), esteem_before),
		"a declined offer costs no esteem")

	var ops: Dictionary = _operations_setup()
	var ops_policies: EnterprisePolicies = ops["policies"]
	ops_policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 5000, true)
	_add_offer(BAD, 100)
	ops_policies.run_operations(1)
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_CANCELLED, "operations declines a policy-rejected offer")

	var busy: Dictionary = _policy_company()
	var busy_policies: EnterprisePolicies = busy["policies"]
	busy_policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true)
	busy["company"].fire(busy["developer"])
	_add_offer(GOOD, 2000)
	busy_policies.run_day(1)
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_OFFER, "a capacity rejection leaves the offer open")


func _test_min_profit_subtracts_the_estimated_staff_cost() -> void:
	var setup: Dictionary = _policy_company()
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	var salary: int = int(_employee(company, setup["developer"])["salary"])
	var hours: float = company.estimate_offer_hours(setup["developer"], 1000.0)
	_check(hours > 0.0, "setup: the free developer can estimate a project")
	var days: int = ceili(hours / EnterprisePolicies.STAFF_DAY_HOURS)
	var cost: int = days * salary
	_check(cost > 0, "setup: the staff cost of the project is positive")
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true)
	var margin_ok: Dictionary = {"id": &"m1", "agreed_price": cost + 500, "deadline_days": 30, "work_required": 1000.0}
	var margin_low: Dictionary = {"id": &"m2", "agreed_price": cost + 499, "deadline_days": 30, "work_required": 1000.0}
	_check(policies.matches_policies(margin_ok), "price minus staff cost at the threshold matches")
	_check(not policies.matches_policies(margin_low), "a high price with a low margin is rejected")
	var cheap_work: Dictionary = {"id": &"m3", "agreed_price": cost + 499, "deadline_days": 30, "work_required": 10.0}
	_check(policies.matches_policies(cheap_work), "the same price on a small project leaves the margin")


func _test_viable_deadline_needs_the_estimate_to_fit() -> void:
	var setup: Dictionary = _policy_company()
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	var hours: float = company.estimate_offer_hours(setup["developer"], 5000.0)
	var days: int = ceili(hours / EnterprisePolicies.STAFF_DAY_HOURS)
	_check(days >= 3, "setup: the large project needs several workdays")
	policies.set_policy(EnterprisePolicies.POLICY_VIABLE_DEADLINE, 1, true)
	var tight: Dictionary = {"id": &"d1", "agreed_price": 90000, "deadline_days": days - 1, "work_required": 5000.0}
	var fits: Dictionary = {"id": &"d2", "agreed_price": 100, "deadline_days": days, "work_required": 5000.0}
	_check(not policies.matches_policies(tight), "a high-price offer that cannot be finished in time is rejected")
	_check(policies.matches_policies(fits), "an offer whose estimate fits the deadline matches")
	policies.set_policy(EnterprisePolicies.POLICY_VIABLE_DEADLINE, 5, true)
	_check(not policies.matches_policies({"id": &"d3", "agreed_price": 100, "deadline_days": 4, "work_required": 10.0}),
		"the value is still the shortest deadline in days")

	var none: Dictionary = _policy_company()
	none["company"].fire(none["developer"])
	none["policies"].set_policy(EnterprisePolicies.POLICY_VIABLE_DEADLINE, 1, true)
	_check(none["policies"].matches_policies(tight),
		"without a free developer there is no estimate, so capacity decides, not the policy")


## Literal numbers, not the implementation's formula: a junior at a level I desk
## does 4 work units an hour, so 100 units take 25 h, which is 4 salary days of
## 150 lucas (600), and 5000 units take 1250 h, which is 157 days.
func _test_estimate_uses_literal_nominal_numbers() -> void:
	var setup: Dictionary = _policy_company()
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	var developer: StringName = setup["developer"]
	_check(is_equal_approx(company.estimate_offer_hours(developer, 100.0), 25.0), "100 units take 25 hours")
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true)
	_check(not policies.matches_policies({"id": &"l1", "agreed_price": 1099, "deadline_days": 30, "work_required": 100.0}),
		"1099 lucas leave 499 after 600 of salary: rejected")
	_check(policies.matches_policies({"id": &"l2", "agreed_price": 1100, "deadline_days": 30, "work_required": 100.0}),
		"1100 lucas leave exactly 500: accepted")
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, false)
	policies.set_policy(EnterprisePolicies.POLICY_VIABLE_DEADLINE, 1, true)
	_check(not policies.matches_policies({"id": &"l3", "agreed_price": 9000, "deadline_days": 3, "work_required": 100.0}),
		"4 workdays do not fit a 3-day deadline")
	_check(policies.matches_policies({"id": &"l4", "agreed_price": 100, "deadline_days": 4, "work_required": 100.0}),
		"4 workdays fit a 4-day deadline")

	# A distracted developer works at a tenth of the speed, but the policy keeps
	# judging the offer by the nominal rate.
	var busy: Dictionary = _policy_company(0.20, true)
	var busy_company: CompanyState = busy["company"]
	_add_offer(GOOD)
	busy["policies"].accept_manually(GOOD, 1)
	busy["policies"].assign_manually(GOOD, busy["developer"])
	busy_company.set_player_room(HALL)
	busy_company.advance_hour(10)
	_check(busy_company.is_employee_distracted(busy["developer"]), "setup: the developer is distracted")
	_check(is_equal_approx(busy_company.estimate_offer_hours(busy["developer"], 100.0), 25.0),
		"distraction does not change the nominal estimate")
	_check(busy_company.estimate_project_hours(busy["developer"], GOOD) > 100.0,
		"while the assigned-project ETA does follow the distraction")


func _test_capacity_rejection_keeps_the_offer_open() -> void:
	# station_reserve is a capacity rule: it defers the offer, it does not discard it.
	var ops: Dictionary = _operations_setup()
	var ops_policies: EnterprisePolicies = ops["policies"]
	ops_policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 1, true)
	_add_offer(GOOD)
	_check(ops_policies.run_operations(1).is_empty(), "the reserve keeps the last developer free")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_OFFER, "operations leaves the offer open under the reserve")

	var day: Dictionary = _policy_company()
	var day_policies: EnterprisePolicies = day["policies"]
	day_policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 1, true)
	_add_offer(GOOD)
	var decisions: Array[Dictionary] = day_policies.run_day(1)
	_check(decisions.size() == 1 and not decisions[0]["accepted"], "run_day does not take it either")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_OFFER, "run_day leaves the offer open under the reserve")

	var mixed: Dictionary = _operations_setup()
	var mixed_policies: EnterprisePolicies = mixed["policies"]
	mixed_policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 1, true)
	mixed_policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 5000, true)
	_add_offer(BAD, 100)
	mixed_policies.run_operations(1)
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_CANCELLED, "a content rejection still declines under a reserve")


func _test_offer_without_staff_on_shift_survives_until_staff_can_take_it() -> void:
	var setup: Dictionary = _operations_setup()
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	policies.set_policy(EnterprisePolicies.POLICY_STATION_RESERVE, 0, true)
	company.advance_hour(20)
	_check(company.get_eligible_developers().is_empty(), "setup: nobody is on shift")
	_add_offer(GOOD)
	_check(policies.run_operations(1).is_empty(), "nobody on shift: nothing is accepted")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_OFFER, "the offer waits for staff instead of being declined")
	company.advance_day(2)
	company.advance_hour(9)
	_check(company.get_eligible_developers().size() == 1, "setup: staff is on shift the next morning")
	var decisions: Array[Dictionary] = policies.run_operations(2)
	_check(decisions.size() == 1 and decisions[0]["accepted"], "operations takes the waiting offer once staff can")


func _test_operations_without_policies_explains_itself_once_a_day() -> void:
	var setup: Dictionary = _operations_setup()
	var policies: EnterprisePolicies = setup["policies"]
	_check(policies.take_operations_idle_notice(1), "operations with every policy off explains why it takes nothing")
	_check(not policies.take_operations_idle_notice(1), "the notice shows once a day")
	_check(policies.take_operations_idle_notice(2), "and again the next day")
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 0, true)
	_check(not policies.take_operations_idle_notice(3), "no notice once a policy is enabled")
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 0, false)

	var without_admin: Dictionary = _policy_company()
	_check(not without_admin["policies"].take_operations_idle_notice(1), "no notice without an operations admin")


func _test_decision_log_is_bounded() -> void:
	var setup: Dictionary = _policy_company()
	var policies: EnterprisePolicies = setup["policies"]
	policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 5000, true)
	for index in 60:
		policies.evaluate_offer({"id": StringName("bulk_%d" % index), "client_id": &"client_a",
			"work_required": 100.0, "agreed_price": 100, "deadline_days": 5}, 1)
	var log: Array[Dictionary] = policies.get_last_decisions()
	_check(log.size() == EnterprisePolicies.MAX_DECISIONS, "60 decisions keep %d" % EnterprisePolicies.MAX_DECISIONS)
	_check(log.back()["offer_id"] == &"bulk_59", "the newest decision is kept")
	_check(log[0]["offer_id"] == &"bulk_10", "the oldest decisions are dropped")


func _test_missing_role_does_not_run() -> void:
	var company: CompanyState = _company_at(&"enterprise")
	var coordination: StringName = _hire_admin_profile(company, &"crews")
	var developer: StringName = _hire_role(company, CompanyState.ROLE_DEVELOPMENT, &"junior")
	company.change_tool(_employee(company, developer)["station_id"], 1)
	company.advance_hour(9)
	var policies: EnterprisePolicies = EnterprisePoliciesScript.new(company, _contracts, _never_error)
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true), "min profit is enabled")
	_check(_add_offer(GOOD, 2000), "the offer is registered")

	_check(policies.run_day(1).is_empty(), "without acquisition the policy does not run")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_OFFER, "the offer stays open")

	company.advance_day(2)
	var acquisition: StringName = _hire_admin_profile(company, &"")
	_check(acquisition != &"", "the acquisition employee arrives on day 2")
	company.advance_hour(9)
	_check(not policies.run_day(2).is_empty(), "with both roles the policy runs")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_ACTIVE, "the offer is accepted")
	_check(_employee(company, developer)["project_id"] == GOOD, "the offer is assigned")

	_check(company.fire(coordination), "the coordination employee leaves")
	_check(_add_offer(BAD, 1500), "a second offer is registered")
	_check(policies.run_day(3).is_empty(), "without coordination the policy does not run")
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_OFFER, "the second offer stays open")


func _test_stressed_employee_makes_wrong_decisions() -> void:
	var setup: Dictionary = _policy_company(1.0, true, _always_error)
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	var acquisition: StringName = setup["acquisition"]
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true), "min profit is enabled")
	var offer_ids: Array[StringName] = []
	for index in 5:
		var offer_id: StringName = StringName("stressed_%d" % index)
		offer_ids.append(offer_id)
		_check(_add_offer(offer_id, 2000), "offer %d is registered" % index)

	company.set_player_room(HALL)
	company.advance_hour(10)
	_check(company.is_employee_distracted(acquisition), "the acquisition employee is distracted")
	_check(is_equal_approx(policies.get_error_chance(acquisition), 0.342),
		"98 stress and distraction give the 34.2 % chance")

	var decisions: Array[Dictionary] = policies.run_day(1)
	_check(decisions.size() == offer_ids.size(), "every offer gets a decision")
	var wrong: int = 0
	for decision: Dictionary in decisions:
		if decision["wrong"]:
			wrong += 1
	_check(wrong >= 1, "the stressed employee makes at least one wrong decision")
	for offer_id in offer_ids:
		_check(_contracts.get_status(offer_id) == ContractsState.STATUS_OFFER,
			"the wrong decisions discard valid offers")


func _test_error_chance_formula() -> void:
	var setup: Dictionary = _policy_company()
	var policies: EnterprisePolicies = setup["policies"]
	var acquisition: StringName = setup["acquisition"]
	_check(is_equal_approx(policies.get_error_chance(acquisition), 0.05),
		"20 stress gives the base 5 % chance")
	_check(is_equal_approx(policies.get_error_chance(&""), 0.05),
		"an unknown employee falls back to the base chance")


func _test_manual_intervention() -> void:
	var setup: Dictionary = _policy_company()
	var company: CompanyState = setup["company"]
	var policies: EnterprisePolicies = setup["policies"]
	var developer: StringName = setup["developer"]
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true), "min profit is enabled")

	_check(_add_offer(GOOD, 2000), "the offer is registered")
	_check(policies.cancel_manually(GOOD), "the player rejects the offer manually")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_CANCELLED, "the offer is cancelled")
	_check(policies.run_day(1).is_empty(), "the policy cannot take a cancelled offer")

	_check(_add_offer(BAD, 1000), "a second offer is registered")
	_check(policies.accept_manually(BAD, 1), "the player accepts the offer manually")
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_ACTIVE, "the offer is active")
	_check(policies.assign_manually(BAD, developer), "the player assigns the project manually")
	_check(_employee(company, developer)["project_id"] == BAD, "the manual assignment is applied")


func _test_policy_validation() -> void:
	var setup: Dictionary = _policy_company()
	var policies: EnterprisePolicies = setup["policies"]
	_check(policies.get_policies().size() == 4, "there are four policies")
	for policy: Dictionary in policies.get_policies():
		_check(not policy["enabled"], "policies start disabled")
	_check(not policies.has_active_policies(), "no active policy by default")
	_check(not policies.set_policy(&"unknown", 1, true), "an unknown policy is rejected")
	_check(not policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, -1, true), "a value below the range is rejected")
	_check(not policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 20001, true), "a value above the range is rejected")
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true), "a valid policy is accepted")
	var policy: Dictionary = policies.get_policy(EnterprisePolicies.POLICY_MIN_PROFIT)
	_check(policy["value"] == 500 and policy["enabled"], "the policy reads back its value")
	_check(policies.has_active_policies(), "the policy is active")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("  failed: %s" % message)
