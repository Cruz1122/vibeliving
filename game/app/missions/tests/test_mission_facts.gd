extends SceneTree
## Mission facts that let objectives state progress, cost and sections (T-302).
## Real gameplay objects drive a bound MissionManager; the phone and the session
## are small fakes that expose only what the manager reads.
##
## Run with:
##   godot --headless --path . -s res://game/app/missions/tests/test_mission_facts.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")
const VIEW_WORLD := 2
const VIEW_PHONE := 3
const DESK := &"desk_unit_0"
const ROOM := &"startup_f0_front"


class FakePhone:
	extends Control
	var team_app: StringName = &"crews"
	var current_app: StringName = &""
	var team_open := false

	func get_current_app() -> StringName:
		return current_app

	func is_team_open() -> bool:
		return current_app == team_app and team_open


class FakeSession:
	extends Node
	signal view_changed(view: int)


var _failures := 0


func _initialize() -> void:
	_test_balance_and_milestones()
	_test_team_view_open()
	_test_seated_employees_and_pay_box()
	_test_unknown_fact_warns_once()
	_test_stage_funds()
	_test_development_projects()
	_test_non_latching_task_follows_the_live_value()
	_test_non_latching_task_is_not_captured_ahead()
	if _failures == 0:
		print("PASS test_mission_facts")
	else:
		printerr("FAIL test_mission_facts: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_balance_and_milestones() -> void:
	var fee: int = CompanyProgression.STAGE_FEES[&"startup"]
	var economy: EconomyState = EconomyStateScript.new(fee + 1234)
	var progression: CompanyProgression = ProgressionScript.new(economy)
	var company: CompanyState = CompanyStateScript.new(economy, progression, ContractsStateScript.new())
	var manager := _manager({"economy": economy, "progression": progression, "company": company})
	_check(_fact(manager, &"state:balance") == float(fee + 1234), "state:balance reads the live balance in lucas")
	_check(_fact(manager, &"state:stage_at_least:freelancer") == 1.0, "Freelancer reaches stage_at_least:freelancer")
	_check(_fact(manager, &"state:stage_at_least:startup") == 0.0, "Freelancer is not yet stage_at_least:startup")
	progression.try_promote(&"startup", 1)
	_check(_fact(manager, &"state:stage_at_least:startup") == 1.0, "buying Startup sets stage_at_least:startup to 1, not a stage index")
	_check(_fact(manager, &"state:stage_at_least:enterprise") == 0.0, "Startup is not yet Enterprise")
	_check(_fact(manager, &"state:balance") == 1234.0, "the balance follows the purchase")
	_check(_fact(manager, &"state:tool_tier_at_least:1") == 0.0, "no station means no tool tier")
	company.add_player_station(DESK, ROOM)
	_check(_fact(manager, &"state:tool_tier_at_least:1") == 1.0, "a level I station meets tool_tier_at_least:1")
	_check(_fact(manager, &"state:tool_tier_at_least:2") == 0.0, "a level I station misses tool_tier_at_least:2")
	_check(_fact(manager, &"state:tool_tier_at_least:3") == 0.0, "the tier fact is a 0/1 milestone")
	manager.free()


func _test_team_view_open() -> void:
	var phone := FakePhone.new()
	var session := FakeSession.new()
	var manager := _manager({"phone": phone, "session_flow": session})
	_check(_fact(manager, &"state:team_view_open") == 0.0, "the team view starts closed")
	session.view_changed.emit(VIEW_PHONE)
	phone.current_app = &"crews"
	_check(_fact(manager, &"state:team_view_open") == 0.0, "opening Crews alone does not open the team view")
	phone.team_open = true
	_check(_fact(manager, &"state:team_view_open") == 1.0, "the Equipo section of Crews sets the fact")
	session.view_changed.emit(VIEW_WORLD)
	_check(_fact(manager, &"state:team_view_open") == 0.0, "closing the phone closes the team view")
	manager.free()
	phone.free()
	session.free()


func _test_seated_employees_and_pay_box() -> void:
	var fee: int = CompanyProgression.STAGE_FEES[&"startup"]
	var economy: EconomyState = EconomyStateScript.new(fee + 100000)
	var progression: CompanyProgression = ProgressionScript.new(economy)
	progression.try_promote(&"startup", 1)
	var company: CompanyState = CompanyStateScript.new(economy, progression, ContractsStateScript.new(),
		func(_chance: float) -> bool: return false)
	company.use_physical_offices()
	company.add_station(DESK, ROOM)
	company.sync_workstations({DESK: ROOM})
	var manager := _manager({"economy": economy, "progression": progression, "company": company})
	var employee := &""
	for candidate: Dictionary in company.get_candidates():
		if candidate["role"] == CompanyState.ROLE_DEVELOPMENT:
			employee = company.hire(candidate["id"])
			break
	_check(employee != &"", "a developer is hired")
	_check(_fact(manager, &"state:seated_employees") == 0.0, "a hire without a desk is not seated")
	_check(_fact(manager, &"state:pay_box_funded") == 0.0, "no pay box is funded yet")
	_check(company.assign_workstation(employee, DESK), "the hire is seated at the ready desk")
	_check(_fact(manager, &"state:seated_employees") == 1.0, "a seated employee is counted")
	_check(_fact(manager, &"state:pay_box_funded") == 0.0, "an empty box is not funded")
	_check(company.deposit_pay(employee, 50000), "the box receives a deposit")
	_check(_fact(manager, &"state:pay_box_funded") == 1.0, "a box that covers today's salary is funded")
	manager.free()


## Savings toward a building read the live balance until it is bought, then the
## full fee: buying it early never strands the savings task.
func _test_stage_funds() -> void:
	var fee: int = CompanyProgression.STAGE_FEES[&"startup"]
	var economy: EconomyState = EconomyStateScript.new(1200)
	var progression: CompanyProgression = ProgressionScript.new(economy)
	var manager := _manager({"economy": economy, "progression": progression})
	_check(_fact(manager, &"state:stage_funds:startup") == 1200.0, "stage_funds reads the balance before buying")
	economy.credit(fee, &"test_income")
	progression.try_promote(&"startup", 1)
	_check(progression.has_reached(&"startup") and _fact(manager, &"state:stage_funds:startup") == float(fee),
		"after buying Startup its savings read the full fee, whatever is left")
	_check(_fact(manager, &"state:stage_funds:enterprise") == float(economy.get_balance()),
		"Enterprise savings follow the balance until it is bought")
	var debt := _manager({"economy": EconomyStateScript.new(-80), "progression": ProgressionScript.new(economy)})
	_check(_fact(debt, &"state:stage_funds:enterprise") == 0.0, "a debt counts as no savings")
	debt.free()
	_check(_fact(manager, &"state:stage_funds:nowhere") == 0.0, "an unknown stage reads 0")
	manager.free()


func _test_development_projects() -> void:
	var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 99})
	var manager := _manager({"contracts": contracts})
	_check(_fact(manager, &"state:development_projects") == 0.0, "no contract means no project")
	contracts.add_offer({"id": &"p1", "client_id": &"c1", "work_required": 1.0, "agreed_price": 300,
		"deadline_days": 3, "quality_expected": 70.0})
	_check(_fact(manager, &"state:development_projects") == 0.0, "an offer is not a project yet")
	contracts.accept(&"p1", 1)
	_check(_fact(manager, &"state:development_projects") == 1.0, "an accepted contract with work left is a project")
	contracts.add_work(&"p1", 1.0)
	_check(_fact(manager, &"state:development_projects") == 0.0, "a finished project needs no developer")
	manager.free()


func _test_unknown_fact_warns_once() -> void:
	var manager := _manager({})
	_check(_fact(manager, &"state:no_such_fact") == 0.0, "an unknown fact reads 0")
	_fact(manager, &"state:no_such_fact")
	var warned: Variant = manager.get("_warned_facts")
	_check(warned is Dictionary and (warned as Dictionary).size() == 1
		and (warned as Dictionary).has(&"state:no_such_fact"), "an unknown fact is warned once per name")
	_fact(manager, &"event:walk_m")
	_check(warned is Dictionary and (warned as Dictionary).size() == 1, "event counters are never warned as unknown")
	manager.free()


func _test_non_latching_task_follows_the_live_value() -> void:
	var task := _task(&"save_up", &"state:balance", 5000.0)
	task.set("latch", false)
	var state := MissionState.new()
	state.configure(_chain([_mission(&"m_test", [task])]))
	state.start_new(0.0)
	var facts := {&"state:balance": 3000.0}
	var reader := func(fact: StringName) -> float: return float(facts.get(fact, 0.0))
	state.evaluate(reader, 0.1)
	_check(state.get_task_current(&"save_up") == 3000.0, "the balance task shows 3000/5000")
	facts[&"state:balance"] = 1200.0
	state.evaluate(reader, 0.2)
	_check(state.get_task_current(&"save_up") == 1200.0, "spending lowers a non-latching task before it completes")
	facts[&"state:balance"] = -80.0
	state.evaluate(reader, 0.3)
	_check(state.get_task_current(&"save_up") == 0.0, "a debt shows 0, never a negative value")
	var saved := state.to_save()
	var reloaded := MissionState.new()
	reloaded.configure(_chain([_mission(&"m_test", [task, _task(&"other", &"event:never", 1.0)])]))
	_check(reloaded.restore(saved, 0.4), "a non-latching value after a debt still saves and restores")
	facts[&"state:balance"] = 6000.0
	state.evaluate(reader, 0.5)
	_check(state.get_task_current(&"save_up") == 5000.0, "reaching the amount completes the task")
	facts[&"state:balance"] = 10.0
	state.evaluate(reader, 0.6)
	_check(state.get_task_current(&"save_up") == 5000.0 or state.is_chain_finished(),
		"a completed non-latching task stays complete")
	var latched := _task(&"latched", &"state:balance", 5000.0)
	var plain := MissionState.new()
	plain.configure(_chain([_mission(&"m_plain", [latched, _task(&"wait", &"event:never", 1.0)])]))
	plain.start_new(0.0)
	facts[&"state:balance"] = 3000.0
	plain.evaluate(reader, 0.1)
	facts[&"state:balance"] = 1000.0
	plain.evaluate(reader, 0.2)
	_check(plain.get_task_current(&"latched") == 3000.0, "a latching task (the default) keeps its best value")


func _test_non_latching_task_is_not_captured_ahead() -> void:
	var first := _task(&"wait", &"event:go", 1.0)
	var later := _task(&"team", &"state:team_view_open", 1.0)
	later.set("latch", false)
	var state := MissionState.new()
	state.configure(_chain([_mission(&"m_a", [first]), _mission(&"m_b", [later])]))
	state.start_new(0.0)
	var facts := {&"state:team_view_open": 1.0}
	var reader := func(fact: StringName) -> float: return float(facts.get(fact, 0.0))
	state.evaluate(reader, 0.1, true)
	_check(state.get_task_progress(&"m_b", &"team") == 0.0, "a non-latching task of a later mission is not captured ahead")
	facts[&"state:team_view_open"] = 0.0
	state.report(&"event:go")
	state.evaluate(reader, 2.0, true)
	_check(state.get_active_mission_id() == &"m_b" and state.get_task_current(&"team") == 0.0,
		"the later mission opens with the team task still to do")


func _manager(context: Dictionary) -> MissionManager:
	var manager := MissionManager.new()
	manager.bind(context)
	manager.set_process(false)
	return manager


func _fact(manager: MissionManager, fact: StringName) -> float:
	if not manager.has_method(&"get_fact"):
		return -1.0
	return float(manager.call(&"get_fact", fact))


func _task(id: StringName, fact: StringName, target: float) -> MissionTaskData:
	var task := MissionTaskData.new()
	task.id = id
	task.text = String(id)
	task.fact = fact
	task.target = target
	return task


func _mission(id: StringName, tasks: Array) -> MissionData:
	var mission := MissionData.new()
	mission.id = id
	mission.title = String(id)
	mission.tasks.assign(tasks)
	return mission


func _chain(missions: Array) -> MissionChainData:
	var chain := MissionChainData.new()
	chain.missions.assign(missions)
	return chain


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_facts: %s" % message)
