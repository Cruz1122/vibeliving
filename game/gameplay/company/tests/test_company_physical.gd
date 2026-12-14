extends SceneTree
## Headless unit test for the physical-office rules of CompanyState: tool
## eligibility, pay boxes, unseating and capacity.
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/company/tests/test_company_physical.gd

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")

const PROJECT: StringName = &"physical_project"

var _failures := 0
var _economy: EconomyState
var _contracts: ContractsState
var _resigned: Array[StringName] = []


func _initialize() -> void:
	_test_unsubscribed_station_does_not_produce()
	_test_eligible_developers_need_a_paid_tool_and_a_shift()
	_test_acknowledged_missed_pay_still_counts()
	_test_unready_desk_unseats_and_stops_paying()
	_test_hiring_capacity_counts_pending_hires()
	_test_invalid_pay_box_is_rejected()
	_test_v1_0_pay_box_defaults_and_save_round_trip()
	if _failures == 0:
		print("PASS test_company_physical")
	else:
		printerr("FAIL test_company_physical: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


## A physical Startup company with [param desks] ready desks (`desk_unit_N`).
func _company(desks: int, balance: int = 100000) -> CompanyState:
	var fee: int = CompanyProgression.STAGE_FEES[&"startup"]
	_economy = EconomyStateScript.new(balance + fee)
	var progression: CompanyProgression = ProgressionScript.new(_economy)
	progression.try_promote(&"startup", 1)
	_contracts = ContractsStateScript.new()
	_resigned.clear()
	var company: CompanyState = CompanyStateScript.new(_economy, progression, _contracts, func(_chance: float) -> bool: return false)
	company.employee_resigned.connect(func(id: StringName) -> void: _resigned.append(id))
	company.use_physical_offices()
	for index in desks:
		company.add_station(_desk(index), &"startup_f0_front")
	company.sync_workstations(_ready(desks))
	return company


func _desk(index: int) -> StringName:
	return StringName("desk_unit_%d" % index)


func _ready(desks: int) -> Dictionary:
	var ready := {}
	for index in desks:
		ready[_desk(index)] = &"startup_f0_front"
	return ready


## Hires the next developer candidate and seats it at [param desk].
func _seat_developer(company: CompanyState, desk: StringName) -> StringName:
	for candidate: Dictionary in company.get_candidates():
		if candidate["role"] != CompanyState.ROLE_DEVELOPMENT:
			continue
		var id: StringName = company.hire(candidate["id"])
		if id != &"" and company.assign_workstation(id, desk):
			return id
	return &""


func _project() -> void:
	_contracts.add_offer({"id": PROJECT, "client_id": &"client_a", "work_required": 1000.0,
		"agreed_price": 2400, "deadline_days": 6})
	_contracts.accept(PROJECT, 1)


func _employee(company: CompanyState, id: StringName) -> Dictionary:
	for employee: Dictionary in company.get_employees():
		if employee["id"] == id:
			return employee
	return {}


func _test_unsubscribed_station_does_not_produce() -> void:
	var company := _company(1)
	_project()
	var id := _seat_developer(company, _desk(0))
	_check(id != &"", "a developer is seated")
	_check(company.deposit_pay(id, int(_employee(company, id)["salary"])), "the pay box is funded")
	_check(company.assign(id, PROJECT), "the project is assigned")
	_check(company.get_tool_tier(_desk(0)) == CompanyState.CONTINGENCY_TIER, "the new desk has no subscription")
	company.advance_hour(10)
	_check(_employee(company, id)["status"] == CompanyState.STATUS_IDLE, "no subscription: idle")
	_check(_contracts.get_work_done(PROJECT) == 0.0, "no subscription: no work")
	_check(company.change_tool(_desk(0), 1), "level I is bought")
	company.advance_hour(12)
	_check(_employee(company, id)["status"] == CompanyState.STATUS_WORKING, "level I: working")
	_check(_contracts.get_work_done(PROJECT) > 0.0, "level I: the project progresses")


func _test_eligible_developers_need_a_paid_tool_and_a_shift() -> void:
	var company := _company(3)
	var licensed := _seat_developer(company, _desk(0))
	var unlicensed := _seat_developer(company, _desk(1))
	for id: StringName in [licensed, unlicensed]:
		company.deposit_pay(id, int(_employee(company, id)["salary"]))
	company.change_tool(_desk(0), 1)
	company.advance_hour(9)
	var ids: Array[StringName] = []
	for employee: Dictionary in company.get_eligible_developers():
		ids.append(employee["id"])
	_check(ids == [licensed], "only the licensed developer is eligible, got %s" % [ids])
	_check(company.get_free_developers().size() == 2, "both developers are still free")
	company.advance_hour(20)
	_check(company.get_eligible_developers().is_empty(), "off-shift staff is not eligible")


func _test_acknowledged_missed_pay_still_counts() -> void:
	var company := _company(1)
	var id := _seat_developer(company, _desk(0))
	company.deposit_pay(id, 1)
	var before: int = _economy.get_balance()
	company.advance_day(2)
	_check(company.get_pay_box(id)["missed"] == 2, "the first unpaid day is recorded")
	_check(company.acknowledge_pay(id), "the notice is acknowledged")
	_check(company.get_pay_box(id)["missed"] == -2, "the notice reads as acknowledged")
	_check(not company.acknowledge_pay(id), "an acknowledged notice cannot be acknowledged again")
	company.advance_day(3)
	_check(_resigned == [id], "the next unpaid day resigns the employee")
	_check(_employee(company, id).is_empty(), "the resigned employee is gone")
	_check(_economy.get_balance() == before + 1, "the pay box balance is refunded")


func _test_unready_desk_unseats_and_stops_paying() -> void:
	var company := _company(2)
	var id := _seat_developer(company, _desk(0))
	var salary: int = int(_employee(company, id)["salary"])
	company.deposit_pay(id, salary * 3)
	company.sync_workstations(_ready(2))
	_check(_employee(company, id)["station_id"] == _desk(0), "a ready desk keeps its employee")
	company.sync_workstations({_desk(1): &"startup_f0_front"})
	_check(_employee(company, id)["station_id"] == &"", "a desk that is not ready unseats its employee")
	var box_before := company.get_pay_box(id)
	company.advance_day(2)
	_check(company.get_pay_box(id)["balance"] == box_before["balance"], "an unseated employee is not paid from the box")
	_check(_resigned.is_empty(), "an unseated employee does not resign for unpaid days")
	_check(company.assign_workstation(id, _desk(1)), "the employee can take another desk")


func _test_hiring_capacity_counts_pending_hires() -> void:
	var company := _company(12)
	_check(company.get_hiring_capacity() == 10, "Startup capacity is 10 with 12 ready desks")
	var hired := 0
	for candidate: Dictionary in company.get_candidates():
		if company.hire(candidate["id"]) != &"":
			hired += 1
	_check(company.get_hiring_capacity() == 10 - hired, "pending hires use capacity before they are seated")
	var none := _company(0)
	_check(none.get_hiring_capacity() == 0, "no ready desk, no capacity")


func _test_invalid_pay_box_is_rejected() -> void:
	var company := _company(1)
	var id := _seat_developer(company, _desk(0))
	company.deposit_pay(id, 100)
	var saved: Dictionary = company.to_save()
	var bad_balance: Dictionary = saved.duplicate(true)
	bad_balance["pay_boxes"][id]["balance"] = -1
	var bad_type: Dictionary = saved.duplicate(true)
	bad_type["pay_boxes"][id]["missed"] = "x"
	var orphan: Dictionary = saved.duplicate(true)
	orphan["pay_boxes"][&"employee_99"] = {"balance": 0, "paid": 0, "missed": 0}
	var bad_ack: Dictionary = saved.duplicate(true)
	bad_ack["pay_boxes"][id]["acknowledged"] = 1
	for bad: Dictionary in [bad_balance, bad_type, orphan, bad_ack]:
		var fresh := _company(1)
		_check(not fresh.from_save(bad), "an invalid pay box rejects the whole section")
	_check(_company(1).from_save(saved), "the valid section loads")


func _test_v1_0_pay_box_defaults_and_save_round_trip() -> void:
	var company := _company(1)
	var id := _seat_developer(company, _desk(0))
	company.deposit_pay(id, 1)
	company.advance_day(2)
	var saved: Dictionary = company.to_save()
	# v1.0.0 wrote the acknowledgment as a negative missed day and had no flag.
	var legacy: Dictionary = saved.duplicate(true)
	legacy["pay_boxes"][id] = {"balance": 1, "paid": 0, "missed": -2}
	var restored := _company(1)
	_check(restored.from_save(legacy), "a v1.0.0 pay box loads")
	_check(restored.get_pay_box(id)["missed"] == -2, "the v1.0.0 acknowledgment is kept")
	restored.advance_day(3)
	_check(_resigned == [id], "a v1.0.0 acknowledged notice no longer shields the next unpaid day")
	var unacknowledged: Dictionary = saved.duplicate(true)
	unacknowledged["pay_boxes"][id] = {"balance": 1, "paid": 0, "missed": 2}
	var open := _company(1)
	_check(open.from_save(unacknowledged), "a v1.0.0 box without the flag loads")
	_check(open.get_pay_box(id)["missed"] == 2, "a missing flag means not acknowledged")
	var again := _company(1)
	_check(again.from_save(bytes_to_var(var_to_bytes(restored.to_save()))), "the new save loads")


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	printerr("  failed: %s" % message)
