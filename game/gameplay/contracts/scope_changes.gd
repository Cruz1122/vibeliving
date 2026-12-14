class_name ScopeChanges
extends RefCounted
## Client scope change requests for one save game (#163, CON-015, OQ-12).
##
## Each day change rolls a 25 % chance for every active project between 30 % and
## 80 % of progress, once El Aserrador is unlocked. A project receives at most
## one request and the introduction contract never receives one.
##
## The request is published through [signal scope_change_requested] and can be
## read with [method get_pending_requests], so composition can hand it to Crews.
## This module draws nothing.
##
## Answers:
## - Accept: +20 % work required on that project.
## - Negotiate: the app runs a normal meeting and reports its result with
##   [method resolve_negotiation]. A win adds +25 % price; a loss lowers the
##   client's esteem by 1 (BAL-D8).
## - Reject: the conditions stay as they are and the client loses 3 esteem.
##
## Every answer is applied once and only to its project.

## Emitted when a request is generated, with the terms Crews displays.
signal scope_change_requested(
	request_id: StringName,
	contract_id: StringName,
	work_percent: int,
	price_percent: int,
	esteem_cost: int,
)

## Emitted when the player starts the negotiation meeting of a request.
signal negotiation_requested(request_id: StringName, contract_id: StringName)

## Emitted after a request reaches a final state.
signal request_answered(request_id: StringName, state: StringName)

const STATE_PENDING: StringName = &"pending"
const STATE_NEGOTIATING: StringName = &"negotiating"
const STATE_ACCEPTED: StringName = &"accepted"
const STATE_REJECTED: StringName = &"rejected"
const FINAL_STATES: Array[StringName] = [STATE_ACCEPTED, STATE_REJECTED]

## OQ-12 terms.
const WORK_PERCENT: int = 20
const PRICE_PERCENT: int = 25
const ESTEEM_COST: int = 3
## Esteem a lost negotiation costs (BAL-D8): small, so negotiating is not free
## but still cheaper than a plain reject.
const LOSS_ESTEEM_COST: float = 1.0

## Contract data marks exactly one introduction contract. R1 may override this
## list with the catalog's id when it assembles the module.
const DEFAULT_INTRO_CONTRACT_IDS: Array[StringName] = [&"intro_dashboard_chispazo"]
const DEFAULT_CONFIG: Dictionary = {
	"chance": 0.25,
	"min_progress": 0.30,
	"max_progress": 0.80,
	"intro_contract_ids": DEFAULT_INTRO_CONTRACT_IDS,
	"loss_esteem_cost": LOSS_ESTEEM_COST,
}
const WARNING_PREFIX: String = "ScopeChanges"
const EMPTY_ID: StringName = &""
const FIRST_DAY: int = 1
const WORK_CONDITION: StringName = &"work_units"
const PRICE_CONDITION: StringName = &"price"

const SAVE_KEY_REQUESTS: String = "requests"
const SAVE_REQUEST_FIELDS: Dictionary[String, int] = {
	"id": TYPE_STRING_NAME,
	"contract_id": TYPE_STRING_NAME,
	"client_id": TYPE_STRING_NAME,
	"day": TYPE_INT,
	"state": TYPE_STRING_NAME,
}
const SAVE_STATES: Array[StringName] = [STATE_PENDING, STATE_NEGOTIATING, STATE_ACCEPTED, STATE_REJECTED]

var _contracts: ContractsState = null
var _config: Dictionary = {}
var _is_configured: bool = false
## `func(chance: float) -> bool`. Tests inject it; the game rolls `_rng`.
var _roll: Callable = Callable()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _intro_ids: Dictionary[StringName, bool] = {}
var _requests: Dictionary[StringName, ScopeChangeRequest] = {}
var _order: Array[StringName] = []
## Projects that already received their one request.
var _claimed: Dictionary[StringName, bool] = {}
var _request_count: int = 0


## [param config] accepts `chance`, `min_progress`, `max_progress` and
## `intro_contract_ids`. [param roll] is an optional deterministic chance
## function for tests; the game uses a seeded RNG.
func _init(contracts: ContractsState, config: Dictionary = {}, roll: Callable = Callable()) -> void:
	_contracts = contracts
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)
	if roll.is_valid():
		_roll = roll
	else:
		_roll = _roll_with_rng
	_is_configured = _parse_intro_ids() and _validate_config()
	_contracts.contract_status_changed.connect(_on_contract_status_changed)


## True when the injected config passed validation.
func is_configured() -> bool:
	return _is_configured


## Rolls one day change. Returns the requests created now, in contract id order.
##
## [param aserrador_unlocked] comes from [AserradorRules] through the app; no
## request exists before the unlock. [param seed] makes an RNG roll reproducible.
func roll_day(day: int, aserrador_unlocked: bool, seed: int = 0) -> Array[ScopeChangeRequest]:
	var created: Array[ScopeChangeRequest] = []
	if not _is_configured or day < FIRST_DAY or not aserrador_unlocked:
		return created
	_rng.seed = int(seed) * 1000003 + day
	var chance: float = float(_config["chance"])
	for contract_id: StringName in _contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE):
		if _intro_ids.has(contract_id) or _claimed.has(contract_id):
			continue
		if not _is_in_progress_range(contract_id):
			continue
		if not bool(_roll.call(chance)):
			continue
		_claimed[contract_id] = true
		_request_count += 1
		var request: ScopeChangeRequest = ScopeChangeRequest.new(
			StringName("scope_%d_%d" % [day, _request_count]),
			contract_id,
			_contracts.get_client_id(contract_id),
			day,
		)
		_requests[request.get_id()] = request
		_order.append(request.get_id())
		created.append(request)
		scope_change_requested.emit(
			request.get_id(), contract_id, WORK_PERCENT, PRICE_PERCENT, ESTEEM_COST
		)
	return created


## Every request generated so far, in arrival order.
func get_requests() -> Array[ScopeChangeRequest]:
	var result: Array[ScopeChangeRequest] = []
	for request_id: StringName in _order:
		result.append(_requests[request_id])
	return result


## Requests still waiting for an answer.
func get_pending_requests() -> Array[ScopeChangeRequest]:
	var result: Array[ScopeChangeRequest] = []
	for request_id: StringName in _order:
		var request: ScopeChangeRequest = _requests[request_id]
		if request.get_state() == STATE_PENDING:
			result.append(request)
	return result


func get_request(request_id: StringName) -> ScopeChangeRequest:
	return _requests.get(request_id)


## True when [param contract_id] already used its one request.
func has_request_for(contract_id: StringName) -> bool:
	return _claimed.has(contract_id)


## Accepts a pending request: +20 % work required on its project and nothing on
## any other. Returns false for an unknown or already answered request, or for a
## project that can no longer change conditions.
func accept(request_id: StringName) -> bool:
	var request: ScopeChangeRequest = _require_pending(request_id)
	if request == null:
		return false
	var required: float = _contracts.get_work_required(request.get_contract_id())
	if not _contracts.apply_negotiated_change(
		request.get_contract_id(), WORK_CONDITION, required * float(WORK_PERCENT) / 100.0
	):
		return false
	_answer(request, STATE_ACCEPTED)
	return true


## Starts the negotiation of a pending request. The app opens a normal meeting;
## [method resolve_negotiation] receives its outcome.
func begin_negotiation(request_id: StringName) -> bool:
	var request: ScopeChangeRequest = _require_pending(request_id)
	if request == null:
		return false
	request._set_state(STATE_NEGOTIATING)
	negotiation_requested.emit(request_id, request.get_contract_id())
	return true


## Resolves a negotiating request. A won meeting applies the scope change
## (+20 % work) and adds +25 % price (OQ-12); a lost meeting changes no
## condition, rejects it and lowers the client's esteem by the configured loss
## cost (BAL-D8), smaller than a plain reject.
func resolve_negotiation(request_id: StringName, won: bool) -> bool:
	var request: ScopeChangeRequest = _requests.get(request_id)
	if request == null or request.get_state() != STATE_NEGOTIATING:
		return false
	if won:
		var contract_id: StringName = request.get_contract_id()
		var required: float = _contracts.get_work_required(contract_id)
		var work_delta: float = required * float(WORK_PERCENT) / 100.0
		if not _contracts.apply_negotiated_change(contract_id, WORK_CONDITION, work_delta):
			return false
		var price: int = _contracts.get_agreed_price(contract_id)
		if not _contracts.apply_negotiated_change(
			contract_id, PRICE_CONDITION, float(price) * float(PRICE_PERCENT) / 100.0
		):
			_contracts.apply_negotiated_change(contract_id, WORK_CONDITION, -work_delta)
			return false
		_answer(request, STATE_ACCEPTED)
	else:
		var client_id: StringName = request.get_client_id()
		if client_id != EMPTY_ID:
			_contracts.get_clients().adjust_esteem(client_id, -float(_config["loss_esteem_cost"]))
		_answer(request, STATE_REJECTED)
	return true


## Returns a negotiating request to pending. The visitor left without a meeting,
## so the player can accept, negotiate or reject it again. Returns false for an
## unknown request or one that is not negotiating.
func cancel_negotiation(request_id: StringName) -> bool:
	var request: ScopeChangeRequest = _requests.get(request_id)
	if request == null or request.get_state() != STATE_NEGOTIATING:
		return false
	request._set_state(STATE_PENDING)
	return true


## Rejects a pending request: the conditions stay unchanged and the client loses
## 3 esteem, once. Returns false for an unknown or already answered request.
func reject(request_id: StringName) -> bool:
	var request: ScopeChangeRequest = _require_pending(request_id)
	if request == null:
		return false
	var client_id: StringName = _contracts.get_client_id(request.get_contract_id())
	if client_id != EMPTY_ID:
		_contracts.get_clients().adjust_esteem(client_id, -float(ESTEEM_COST))
	_answer(request, STATE_REJECTED)
	return true


# --- Save (core_save.md) ---


## Save provider: every request in arrival order. The projects that used their
## one request and the id counter are rebuilt from this list.
func to_save() -> Dictionary:
	var requests: Array[Dictionary] = []
	for request_id: StringName in _order:
		var request: ScopeChangeRequest = _requests[request_id]
		requests.append({
			"id": request.get_id(),
			"contract_id": request.get_contract_id(),
			"client_id": request.get_client_id(),
			"day": request.get_day(),
			"state": request.get_state(),
		})
	return {SAVE_KEY_REQUESTS: requests}


## Replaces every request with [param data] from `to_save()`. Applies no answer
## and emits nothing. A request saved during its negotiation comes back pending,
## because the meeting that would resolve it is not part of the save. Returns
## false and changes nothing for a malformed request, a repeated id or a second
## request for the same project.
func from_save(data: Dictionary) -> bool:
	var saved: Variant = data.get(SAVE_KEY_REQUESTS)
	if data.size() != 1 or not (saved is Array):
		return _reject_save("expected only the array '%s'" % SAVE_KEY_REQUESTS)
	var requests: Dictionary[StringName, ScopeChangeRequest] = {}
	var order: Array[StringName] = []
	var claimed: Dictionary[StringName, bool] = {}
	for record: Variant in saved:
		if not _is_valid_request_record(record):
			return _reject_save("invalid request %s" % [record])
		var request_id: StringName = record["id"]
		var contract_id: StringName = record["contract_id"]
		if requests.has(request_id) or claimed.has(contract_id):
			return _reject_save("request '%s' repeats an id or a project" % request_id)
		var request: ScopeChangeRequest = ScopeChangeRequest.new(
			request_id, contract_id, record["client_id"], record["day"]
		)
		var state: StringName = record["state"]
		request._set_state(STATE_PENDING if state == STATE_NEGOTIATING else state)
		requests[request_id] = request
		order.append(request_id)
		claimed[contract_id] = true
	_requests = requests
	_order = order
	_claimed = claimed
	_request_count = order.size()
	return true


static func _is_valid_request_record(record: Variant) -> bool:
	if not (record is Dictionary) or record.size() != SAVE_REQUEST_FIELDS.size():
		return false
	for key: String in SAVE_REQUEST_FIELDS:
		if not record.has(key) or typeof(record[key]) != SAVE_REQUEST_FIELDS[key]:
			return false
	return (
		record["id"] != EMPTY_ID
		and record["contract_id"] != EMPTY_ID
		and record["day"] >= FIRST_DAY
		and SAVE_STATES.has(record["state"])
	)


func _reject_save(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false


## True when [param contract_id] is inside the configured progress window.
func _is_in_progress_range(contract_id: StringName) -> bool:
	var required: float = _contracts.get_work_required(contract_id)
	if required <= 0.0:
		return false
	var progress: float = _contracts.get_work_done(contract_id) / required
	return progress >= float(_config["min_progress"]) and progress <= float(_config["max_progress"])


func _require_pending(request_id: StringName) -> ScopeChangeRequest:
	var request: ScopeChangeRequest = _requests.get(request_id)
	if request == null or request.get_state() != STATE_PENDING:
		return null
	return request


func _answer(request: ScopeChangeRequest, state: StringName) -> void:
	request._set_state(state)
	request_answered.emit(request.get_id(), state)


## A project that ended (delivered, lost or cancelled) withdraws its still-open
## requests: the client no longer wants a change on a finished project. Closing
## costs no esteem, unlike an explicit reject.
func _on_contract_status_changed(contract_id: StringName, status: StringName) -> void:
	if status != ContractsState.STATUS_DELIVERED \
			and status != ContractsState.STATUS_LOST \
			and status != ContractsState.STATUS_CANCELLED:
		return
	for request_id: StringName in _order:
		var request: ScopeChangeRequest = _requests[request_id]
		if request.get_contract_id() != contract_id:
			continue
		if request.get_state() == STATE_PENDING or request.get_state() == STATE_NEGOTIATING:
			_answer(request, STATE_REJECTED)


func _roll_with_rng(chance: float) -> bool:
	return _rng.randf() < chance


func _parse_intro_ids() -> bool:
	var ids: Variant = _config["intro_contract_ids"]
	if not (ids is Array):
		push_warning("%s: intro_contract_ids must be an array" % WARNING_PREFIX)
		return false
	var parsed: Dictionary[StringName, bool] = {}
	for id: Variant in ids:
		if typeof(id) != TYPE_STRING_NAME and typeof(id) != TYPE_STRING:
			push_warning("%s: every intro contract id must be a StringName or String" % WARNING_PREFIX)
			return false
		var contract_id: StringName = StringName(id)
		if contract_id == EMPTY_ID:
			push_warning("%s: intro contract ids cannot be empty" % WARNING_PREFIX)
			return false
		parsed[contract_id] = true
	_intro_ids = parsed
	return true


func _validate_config() -> bool:
	if _contracts == null:
		push_warning("%s: the module needs the contracts state" % WARNING_PREFIX)
		return false
	var chance: float = float(_config["chance"])
	if chance < 0.0 or chance > 1.0:
		push_warning("%s: chance must be within [0, 1]" % WARNING_PREFIX)
		return false
	var minimum: float = float(_config["min_progress"])
	var maximum: float = float(_config["max_progress"])
	if minimum < 0.0 or maximum > 1.0 or minimum >= maximum:
		push_warning("%s: the progress window must be within [0, 1]" % WARNING_PREFIX)
		return false
	return true


## One scope change request of one project.
class ScopeChangeRequest extends RefCounted:
	var _id: StringName
	var _contract_id: StringName
	var _client_id: StringName
	var _day: int
	var _state: StringName

	func _init(
		request_id: StringName,
		contract_id: StringName,
		client_id: StringName,
		day: int,
	) -> void:
		_id = request_id
		_contract_id = contract_id
		_client_id = client_id
		_day = day
		_state = STATE_PENDING

	func get_id() -> StringName:
		return _id

	func get_contract_id() -> StringName:
		return _contract_id

	func get_client_id() -> StringName:
		return _client_id

	func get_day() -> int:
		return _day

	func get_state() -> StringName:
		return _state

	func is_pending() -> bool:
		return _state == STATE_PENDING

	func _set_state(state: StringName) -> void:
		_state = state
