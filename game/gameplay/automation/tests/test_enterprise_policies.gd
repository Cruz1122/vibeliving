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


func _add_offer(
	contract_id: StringName,
	price: int = 1000,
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
	_check(_add_offer(GOOD, 1000), "the profitable offer is registered")
	_check(_add_offer(BAD, 100), "the unprofitable offer is registered")

	var decisions: Array[Dictionary] = policies.run_day(1)
	_check(decisions.size() == 2, "both offers are evaluated")
	_check(decisions_seen.size() == 2, "every decision emits its signal")
	_check(_contracts.get_status(GOOD) == ContractsState.STATUS_ACTIVE, "the valid offer is accepted")
	_check(_contracts.get_status(BAD) == ContractsState.STATUS_OFFER, "the invalid offer stays open")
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
	_check(policies.matches_policies(unknown), "unknown difficulty passes the difficulty policy")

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
	var decisions: Array[Dictionary] = policies.run_operations(1)
	_check(decisions.size() == 1 and decisions[0]["accepted"], "operations accepts without crew admin or policies")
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
	var decisions: Array[Dictionary] = policies.run_operations(12)
	_check(decisions.size() == 1 and decisions[0]["accepted"], "operations accepts on day 12")


func _test_missing_role_does_not_run() -> void:
	var company: CompanyState = _company_at(&"enterprise")
	var coordination: StringName = _hire_admin_profile(company, &"crews")
	var developer: StringName = _hire_role(company, CompanyState.ROLE_DEVELOPMENT, &"junior")
	company.change_tool(_employee(company, developer)["station_id"], 1)
	company.advance_hour(9)
	var policies: EnterprisePolicies = EnterprisePoliciesScript.new(company, _contracts, _never_error)
	_check(policies.set_policy(EnterprisePolicies.POLICY_MIN_PROFIT, 500, true), "min profit is enabled")
	_check(_add_offer(GOOD, 1000), "the offer is registered")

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
		_check(_add_offer(offer_id, 1000), "offer %d is registered" % index)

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

	_check(_add_offer(GOOD, 1000), "the offer is registered")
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
