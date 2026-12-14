extends SceneTree
## Headless unit test for scope change requests (#163, CON-015, OQ-12).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/contracts/tests/test_scope_changes.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const ScopeChangesScript: GDScript = preload("res://game/gameplay/contracts/scope_changes.gd")
const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")

const INTRO: StringName = &"intro_dashboard_chispazo"
const PROJECT_A: StringName = &"project_a"
const PROJECT_B: StringName = &"project_b"
const CLIENT_A: StringName = &"client_a"
const CLIENT_B: StringName = &"client_b"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _requested_events: Array = []
var _answered_events: Array = []
var _negotiation_events: Array = []
var _last_chance: float = -1.0


func _initialize() -> void:
	_test_locked_until_aserrador_unlocks()
	_test_eligible_projects_and_published_terms()
	_test_at_most_one_request_per_project()
	_test_accept_adds_twenty_percent_work()
	_test_winning_negotiation_adds_twenty_five_percent_price()
	_test_reject_keeps_conditions_and_costs_esteem()
	_test_lost_negotiation_costs_one_esteem()
	_test_chance_and_progress_window()
	_test_unknown_requests_are_rejected()
	_test_delivery_closes_requests_without_penalty()
	_test_accept_on_ready_reopens_the_project()
	_test_cancel_negotiation_returns_to_pending()

	if _failures == 0:
		print("PASS test_scope_changes")
	else:
		printerr("FAIL test_scope_changes: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _new_contracts() -> ContractsState:
	return ContractsStateScript.new({
		"sawing_unlock_day": 3,
		"starting_quality": 80.0,
	})


func _add_active(
	contracts: ContractsState,
	contract_id: StringName,
	client_id: StringName,
	required: float = 100.0,
	done: float = 0.0,
	price: int = 1000,
	deadline_days: int = 3,
) -> void:
	contracts.add_offer({
		"id": contract_id,
		"client_id": client_id,
		"work_required": required,
		"agreed_price": price,
		"deadline_days": deadline_days,
		"quality_expected": 80.0,
	})
	contracts.accept(contract_id, 1)
	if done > 0.0:
		contracts.add_work(contract_id, done)


func _always_roll(chance: float) -> bool:
	_last_chance = chance
	return true


func _never_roll(chance: float) -> bool:
	_last_chance = chance
	return false


func _new_scope(contracts: ContractsState, roll: Callable = Callable()) -> ScopeChanges:
	_requested_events.clear()
	_answered_events.clear()
	_negotiation_events.clear()
	_last_chance = -1.0
	var scope: ScopeChanges = ScopeChangesScript.new(contracts, {}, roll)
	scope.scope_change_requested.connect(func(
		request_id: StringName, contract_id: StringName, work_percent: int, price_percent: int, esteem_cost: int
	) -> void:
		_requested_events.append([request_id, contract_id, work_percent, price_percent, esteem_cost])
	)
	scope.request_answered.connect(func(request_id: StringName, state: StringName) -> void:
		_answered_events.append([request_id, state])
	)
	scope.negotiation_requested.connect(func(request_id: StringName, contract_id: StringName) -> void:
		_negotiation_events.append([request_id, contract_id])
	)
	return scope


func _request_for(scope: ScopeChanges, contract_id: StringName) -> ScopeChanges.ScopeChangeRequest:
	for request: ScopeChanges.ScopeChangeRequest in scope.get_requests():
		if request.get_contract_id() == contract_id:
			return request
	return null


func _test_locked_until_aserrador_unlocks() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)

	_check(scope.is_configured(), "the scope changes module is configured")
	_check(scope.roll_day(4, false, 0).is_empty(), "before the unlock no scope change is rolled")
	_check(scope.get_requests().is_empty(), "before the unlock no request exists")
	_check(scope.roll_day(4, true, 0).size() == 1, "after the unlock the eligible project rolls")
	_check(scope.get_requests().size() == 1, "the unlocked roll publishes one request")


func _test_eligible_projects_and_published_terms() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, INTRO, CLIENT_A, 100.0, 50.0)
	_add_active(contracts, &"project_30", CLIENT_A, 100.0, 30.0)
	_add_active(contracts, &"project_80", CLIENT_B, 100.0, 80.0)
	_add_active(contracts, &"project_29", CLIENT_A, 100.0, 29.0)
	_add_active(contracts, &"project_81", CLIENT_B, 100.0, 81.0)
	_add_active(contracts, &"project_zero", CLIENT_A, 100.0, 0.0)
	_add_active(contracts, &"project_ready", CLIENT_B, 100.0, 100.0)
	_add_active(contracts, &"project_late", CLIENT_A, 100.0, 50.0, 1000, 1)
	contracts.advance_day(4)
	_check(contracts.get_status(&"project_ready") == ContractsState.STATUS_READY, "the 100 % project is ready")
	_check(contracts.get_status(&"project_late") == ContractsState.STATUS_LATE, "the short-deadline project is late")

	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	var created: Array[ScopeChanges.ScopeChangeRequest] = scope.roll_day(4, true, 0)

	_check(created.size() == 2, "only the projects between 30 % and 80 % receive a request")
	_check(_request_for(scope, &"project_30") != null, "30 % is inside the window")
	_check(_request_for(scope, &"project_80") != null, "80 % is inside the window")
	_check(_request_for(scope, &"project_29") == null, "29 % is outside the window")
	_check(_request_for(scope, &"project_81") == null, "81 % is outside the window")
	_check(_request_for(scope, &"project_zero") == null, "0 % is outside the window")
	_check(_request_for(scope, &"project_ready") == null, "a ready project receives no request")
	_check(_request_for(scope, &"project_late") == null, "a late project receives no request")
	_check(_request_for(scope, INTRO) == null, "the introduction contract never receives a request")
	_check(scope.get_pending_requests().size() == 2, "the new requests are pending")
	_check(_last_chance == 0.25, "the published chance is 25 %")
	_check(_requested_events.size() == 2, "each generated request is published")
	_check(
		_requested_events[0][2] == 20 and _requested_events[0][3] == 25 and _requested_events[0][4] == 3,
		"the published terms are +20 % work, +25 % price and -3 esteem"
	)
	_check(scope.get_pending_requests()[0].get_client_id() != &"", "the request carries its client")


func _test_at_most_one_request_per_project() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)

	_check(scope.roll_day(4, true, 0).size() == 1, "the first day publishes the request")
	_check(scope.has_request_for(PROJECT_A), "the project is marked as already served")
	_check(scope.roll_day(5, true, 0).is_empty(), "a later day gives the project no second request")
	_check(scope.get_requests().size() == 1, "the project keeps exactly one request")


func _test_accept_adds_twenty_percent_work() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	_add_active(contracts, PROJECT_B, CLIENT_B, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	scope.roll_day(4, true, 0)
	var request: ScopeChanges.ScopeChangeRequest = _request_for(scope, PROJECT_A)
	_check(request != null, "project A has a request")

	_check(scope.accept(request.get_id()), "the pending request can be accepted")
	_check(request.get_state() == ScopeChanges.STATE_ACCEPTED, "accepting changes the request state")
	_check(contracts.get_work_required(PROJECT_A) == 120.0, "accepting adds 20 % work to the project")
	_check(contracts.get_work_done(PROJECT_A) == 50.0, "accepting keeps the work done")
	_check(contracts.get_work_required(PROJECT_B) == 100.0, "accepting leaves the other project untouched")
	_check(contracts.get_agreed_price(PROJECT_A) == 1000, "accepting changes no price")
	_check(contracts.get_deadline_day(PROJECT_A) == 4, "accepting changes no deadline")
	_check(not scope.accept(request.get_id()), "an accepted request cannot be accepted twice")
	_check(contracts.get_work_required(PROJECT_A) == 120.0, "a second accept adds no work")
	_check(_answered_events == [[request.get_id(), ScopeChanges.STATE_ACCEPTED]], "accepting answers once")


func _test_winning_negotiation_adds_twenty_five_percent_price() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	scope.roll_day(4, true, 0)
	var request: ScopeChanges.ScopeChangeRequest = _request_for(scope, PROJECT_A)

	_check(scope.begin_negotiation(request.get_id()), "a pending request can start a negotiation")
	_check(request.get_state() == ScopeChanges.STATE_NEGOTIATING, "the request waits in negotiation")
	_check(_negotiation_events == [[request.get_id(), PROJECT_A]], "starting the negotiation is published")
	_check(not scope.accept(request.get_id()), "a negotiating request cannot be accepted directly")
	_check(scope.resolve_negotiation(request.get_id(), true), "the won negotiation resolves")
	_check(contracts.get_agreed_price(PROJECT_A) == 1250, "winning adds 25 % price to the project")
	_check(contracts.get_work_required(PROJECT_A) == 120.0, "winning adds 20 % work to the project")
	_check(request.get_state() == ScopeChanges.STATE_ACCEPTED, "a won negotiation accepts the request")
	_check(not scope.resolve_negotiation(request.get_id(), true), "the negotiation resolves only once")
	_check(contracts.get_agreed_price(PROJECT_A) == 1250, "a second resolution adds no price")
	_check(contracts.get_work_required(PROJECT_A) == 120.0, "a second resolution adds no work")


func _test_reject_keeps_conditions_and_costs_esteem() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	scope.roll_day(4, true, 0)
	var request: ScopeChanges.ScopeChangeRequest = _request_for(scope, PROJECT_A)
	var esteem: float = contracts.get_client_esteem(PROJECT_A)

	_check(scope.reject(request.get_id()), "a pending request can be rejected")
	_check(request.get_state() == ScopeChanges.STATE_REJECTED, "rejecting changes the request state")
	_check(contracts.get_work_required(PROJECT_A) == 100.0, "rejecting keeps the required work")
	_check(contracts.get_agreed_price(PROJECT_A) == 1000, "rejecting keeps the price")
	_check(contracts.get_deadline_day(PROJECT_A) == 4, "rejecting keeps the deadline")
	_check(contracts.get_quality(PROJECT_A) == 80.0, "rejecting keeps the quality")
	_check(contracts.get_client_esteem(PROJECT_A) == esteem - 3.0, "rejecting costs 3 esteem")
	_check(not scope.reject(request.get_id()), "a rejected request cannot be rejected twice")
	_check(contracts.get_client_esteem(PROJECT_A) == esteem - 3.0, "a second reject costs no esteem")


func _test_lost_negotiation_costs_one_esteem() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	scope.roll_day(4, true, 0)
	var request: ScopeChanges.ScopeChangeRequest = _request_for(scope, PROJECT_A)
	var esteem: float = contracts.get_client_esteem(PROJECT_A)

	_check(scope.begin_negotiation(request.get_id()), "the negotiation starts")
	_check(scope.resolve_negotiation(request.get_id(), false), "the lost negotiation resolves")
	_check(request.get_state() == ScopeChanges.STATE_REJECTED, "a lost negotiation rejects the request")
	_check(contracts.get_agreed_price(PROJECT_A) == 1000, "a lost negotiation adds no price")
	_check(contracts.get_work_required(PROJECT_A) == 100.0, "a lost negotiation adds no work")
	_check(contracts.get_client_esteem(PROJECT_A) == esteem - 1.0, "a lost negotiation costs 1 esteem")


func _test_chance_and_progress_window() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var never: ScopeChanges = _new_scope(contracts, _never_roll)
	_check(never.roll_day(4, true, 0).is_empty(), "a failed 25 % roll publishes nothing")
	_check(_last_chance == 0.25, "the roll receives the 25 % chance")
	_check(never.get_requests().is_empty(), "a failed roll leaves no request")

	var invalid: ScopeChanges = ScopeChangesScript.new(contracts, {"chance": 1.5}, _always_roll)
	_check(not invalid.is_configured(), "a chance above 1 is rejected")

	var bad_window: ScopeChanges = ScopeChangesScript.new(
		contracts, {"min_progress": 0.8, "max_progress": 0.3}, _always_roll
	)
	_check(not bad_window.is_configured(), "an inverted progress window is rejected")


func _test_unknown_requests_are_rejected() -> void:
	var contracts: ContractsState = _new_contracts()
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)

	_check(not scope.accept(&"missing"), "an unknown request cannot be accepted")
	_check(not scope.reject(&"missing"), "an unknown request cannot be rejected")
	_check(not scope.begin_negotiation(&"missing"), "an unknown request cannot negotiate")
	_check(not scope.resolve_negotiation(&"missing", true), "an unknown request cannot resolve")
	_check(scope.get_request(&"missing") == null, "an unknown request is not stored")


func _test_delivery_closes_requests_without_penalty() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	scope.roll_day(4, true, 0)
	var request: ScopeChanges.ScopeChangeRequest = _request_for(scope, PROJECT_A)

	contracts.add_work(PROJECT_A, 50.0)
	_check(contracts.deliver(PROJECT_A, EconomyStateScript.new()), "the project delivers")
	_check(request.get_state() == ScopeChanges.STATE_REJECTED, "delivering closes the pending request")
	_check(not scope.reject(request.get_id()), "a closed request cannot be rejected")
	_check(contracts.get_client_esteem(PROJECT_A) == 58.0, "closing on delivery charges no reject penalty")


func _test_accept_on_ready_reopens_the_project() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	scope.roll_day(4, true, 0)
	var request: ScopeChanges.ScopeChangeRequest = _request_for(scope, PROJECT_A)
	contracts.add_work(PROJECT_A, 50.0)

	_check(contracts.get_status(PROJECT_A) == ContractsState.STATUS_READY, "the project is ready")
	_check(scope.accept(request.get_id()), "a ready project still accepts the change")
	_check(contracts.get_status(PROJECT_A) == ContractsState.STATUS_ACTIVE, "accepting on ready reopens it to active")
	_check(contracts.get_work_required(PROJECT_A) == 120.0, "the added scope stays")


func _test_cancel_negotiation_returns_to_pending() -> void:
	var contracts: ContractsState = _new_contracts()
	_add_active(contracts, PROJECT_A, CLIENT_A, 100.0, 50.0)
	var scope: ScopeChanges = _new_scope(contracts, _always_roll)
	scope.roll_day(4, true, 0)
	var request: ScopeChanges.ScopeChangeRequest = _request_for(scope, PROJECT_A)

	_check(scope.begin_negotiation(request.get_id()), "the negotiation starts")
	_check(request.get_state() == ScopeChanges.STATE_NEGOTIATING, "the request waits in negotiation")
	_check(scope.cancel_negotiation(request.get_id()), "a negotiating request can be cancelled")
	_check(request.get_state() == ScopeChanges.STATE_PENDING, "cancelling returns the request to pending")
	_check(scope.get_pending_requests().has(request), "the request is pending again")
	_check(not scope.cancel_negotiation(request.get_id()), "a pending request cannot be cancelled")
	_check(not scope.cancel_negotiation(&"missing"), "an unknown request cannot be cancelled")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
