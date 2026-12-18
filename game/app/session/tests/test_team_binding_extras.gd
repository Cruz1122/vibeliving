extends SceneTree
## The Crews team card gets experience hours and a per-project ETA from the company (T-316).
##
## - A developer's card shows worked hours and an ETA for every assignable project.
## - An unpaid developer (physical offices, pay box empty) has no ETA ("ETA sin definir").
## - A project with no work left reads "Listo".
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_team_binding_extras.gd

const PHONE: PackedScene = preload("res://game/presentation/phone/phone.tscn")
const TeamBinding = preload("res://game/app/session/team_binding.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")

var _failures := 0


class AudioStub:
	extends Node

	func set_working_employees(_count: int) -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fees: int = CompanyProgression.STAGE_FEES[&"startup"]
	var economy: EconomyState = EconomyStateScript.new(100000 + fees)
	var progression: CompanyProgression = ProgressionScript.new(economy)
	progression.try_promote(&"startup", 1)
	var contracts: ContractsState = ContractsStateScript.new()
	var company: CompanyState = CompanyStateScript.new(economy, progression, contracts, func(_chance: float) -> bool: return false)
	company.use_physical_offices()
	company.add_station(&"desk_unit_0", &"startup_f0_front")
	company.sync_workstations({&"desk_unit_0": &"startup_f0_front"})
	var candidates: Array[Dictionary] = company.get_candidates()
	var employee: StringName = company.hire(candidates[0]["id"])
	_check(company.assign_workstation(employee, &"desk_unit_0"), "setup: the developer is seated")
	_check(company.change_tool(&"desk_unit_0", 1), "setup: tool tier I bought")
	contracts.add_offer({"id": &"p_open", "client_id": &"client_a", "work_required": 24.0, "agreed_price": 1200, "deadline_days": 5})
	contracts.accept(&"p_open", 1)
	contracts.add_offer({"id": &"p_done", "client_id": &"client_b", "work_required": 6.0, "agreed_price": 300, "deadline_days": 5})
	contracts.accept(&"p_done", 1)
	contracts.add_work(&"p_done", 6.0)

	var phone: Control = PHONE.instantiate()
	root.add_child(phone)
	await process_frame
	phone.set_company_stage(&"startup")
	phone.show_contract(&"p_open", "Camila", "Tablero", 200, "Día 4", 20, 5, 70, 1, &"active")
	phone.show_contract(&"p_done", "Gladys", "Landing", 200, "Día 4", 20, 20, 70, 1, &"active")
	var binding: RefCounted = TeamBinding.new(company, phone, AudioStub.new())
	binding.refresh()

	var card: Dictionary = phone.get_team()["employees"][0]
	_check(card["project_etas"][&"p_open"] == "ETA sin definir", "an unpaid developer has no ETA (got '%s')" % card["project_etas"][&"p_open"])
	_check(card["project_etas"][&"p_done"] == "Listo", "a project with no work left reads Listo (got '%s')" % card["project_etas"][&"p_done"])
	_check(card["experience_hours"] == 0.0, "experience is sent as worked hours (got %s)" % card["experience_hours"])

	_check(company.deposit_pay(employee, int(company.get_employees()[0]["salary"])), "setup: pay box funded")
	card = phone.get_team()["employees"][0]
	var eta: String = card["project_etas"][&"p_open"]
	_check(eta.ends_with("día") or eta.ends_with("días"), "a paid developer gets an ETA in days on an unassigned project (got '%s')" % eta)

	if _failures == 0:
		print("PASS test_team_binding_extras")
	else:
		printerr("FAIL test_team_binding_extras: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
