class_name ContractsState
extends RefCounted
## Contract lifecycle for one save game (#116).
##
## A contract moves through offer, active, ready, late, delivered, cancelled and
## lost. The module owns the contract records, the work arithmetic and the money
## hand-off: delivery asks the injected [code]EconomyState[/code] to credit the
## agreed price with a deterministic movement id, so a replayed delivery can never
## pay twice.
##
## It does not read input, draw the contract view, own the clock or the client
## catalog. The current day arrives as a parameter, and client data is injected
## per contract. Every provisional number (starting quality, the day El Aserrador
## unlocks, the default client esteem) comes from the injected config.

## Emitted after any accepted status change. Rejected calls never emit.
signal contract_status_changed(contract_id: StringName, status: StringName)

## Emitted after work is actually applied to an active contract.
signal work_added(contract_id: StringName, applied: float, remaining: float)

## Emitted after an accepted quality change.
signal quality_changed(contract_id: StringName, quality: float)

## Emitted after a negotiated price, deadline or work-required change.
signal conditions_changed(contract_id: StringName)

## Emitted by [method accept] from the sawing unlock day on. Only the staff automation
## path calls [method accept]; the player path opens its meeting through
## [method schedule_offer] and [method open_project], so nothing in the game listens to
## this signal yet (A07-006: kept because the tests pin it; remove or wire it with a
## decision about the accept path).
signal meeting_requested(contract_id: StringName)

## Emitted after a delivery is paid, with the amount actually credited.
signal delivered(contract_id: StringName, payout: int)

const STATUS_NONE: StringName = &""
const STATUS_OFFER: StringName = &"offer"
const STATUS_NEGOTIATION: StringName = &"negotiation"
const STATUS_ACTIVE: StringName = &"active"
const STATUS_READY: StringName = &"ready"
const STATUS_LATE: StringName = &"late"
const STATUS_DELIVERED: StringName = &"delivered"
const STATUS_CANCELLED: StringName = &"cancelled"
const STATUS_LOST: StringName = &"lost"
const INTRO_CONTRACT_ID: StringName = &"intro_dashboard_chispazo"
## Floor of the intro payout: the starting debt (-80) plus the Freelancer
## Speedmin price (70), so the first project always funds the tutorial can.
const INTRO_MIN_PAYOUT: int = 150
## Statuses a contract can only reach after it was accepted. A cancelled
## contract may or may not have been accepted.
const ACCEPTED_STATUSES: Array[StringName] = [
	STATUS_ACTIVE, STATUS_READY, STATUS_LATE, STATUS_DELIVERED, STATUS_LOST,
]
## Statuses whose conditions a meeting may still change.
const NEGOTIABLE_STATUSES: Array[StringName] = [
	STATUS_ACTIVE, STATUS_READY, STATUS_LATE,
]

const SAVE_KEY_CONTRACTS: String = "contracts"
## Every field of a contract record and its exact type. A saved record must hold
## these fields and no other.
const SAVE_RECORD_TYPES: Dictionary[String, int] = {
	"id": TYPE_STRING_NAME,
	"client_id": TYPE_STRING_NAME,
	"work_required": TYPE_FLOAT,
	"work_done": TYPE_FLOAT,
	"agreed_price": TYPE_INT,
	"deadline_days": TYPE_INT,
	"deadline_day": TYPE_INT,
	"deadline_hour": TYPE_INT,
	"accepted_day": TYPE_INT,
	"quality": TYPE_FLOAT,
	"quality_expected": TYPE_FLOAT,
	"client_esteem": TYPE_FLOAT,
	"status": TYPE_STRING_NAME,
}

const WARNING_PREFIX: String = "ContractsState"
const EMPTY_ID: StringName = &""
const QUALITY_MIN: float = 0.0
const QUALITY_MAX: float = 100.0
## A contract always keeps a positive price and a positive work requirement.
const PRICE_MIN: int = 1
const WORK_REQUIRED_MIN: float = 0.1
## Game hours are counted from 08:00 of day 1, so day D starts at hour
## (D - 1) * 24. The workday a deadline day ends with is 04:00 of that day, 20
## hours after it starts; a v1.0.0 deadline (a day only) means exactly that hour.
const HOURS_PER_DAY: int = 24
const DAY_START_HOUR: int = 8
const WORKDAY_HOURS: int = 20

const DEFAULT_CONFIG: Dictionary = {
	"sawing_unlock_day": 3,
	## Quality a new contract starts at: 5 points of margin over the expected
	## quality, so a few misses do not cost money (BAL-D8, OQ-52).
	"starting_quality": 100.0,
	## Quality a client expects when its offer carries no figure.
	"default_quality_expected": 80.0,
	"default_client_esteem": 50.0,
	"late_payout_ratio": 0.6,
	"poor_quality_payout_ratio": 0.5,
	## Share paid when quality sits exactly `quality_tolerance` below the
	## expected value; the share falls linearly from 1.0 down to this.
	"graded_payout_floor_ratio": 0.7,
	"quality_tolerance": 25.0,
	"esteem_reward": 8.0,
	"esteem_minor_penalty": -3.0,
	"esteem_major_penalty": -10.0,
	"esteem_late_penalty": -8.0,
	"esteem_cancel_penalty": -12.0,
	## A failed recovery meeting loses the contract and the client's trust.
	"esteem_recovery_fail_penalty": -15.0,
	## Declining an offer is free (BUG-D3); only accepted work costs esteem.
	"esteem_decline_delta": 0.0,
}

## Client esteem registry used by this state (#123).
const ClientRelationsScript: GDScript = preload("res://game/gameplay/contracts/client_relations.gd")

## Collaborator method required from the money module (#115).
const ECONOMY_CREDIT_METHOD: StringName = &"credit"

var _config: Dictionary = {}
var _is_configured: bool = false
var _contracts: Dictionary[StringName, Dictionary] = {}
var _clients: ClientRelations


## Builds the registry from balance data. Missing config keys fall back to
## [constant DEFAULT_CONFIG]. [param clients] is optional: when omitted the state
## creates its own [ClientRelations] with the configured default esteem.
func _init(config: Dictionary = {}, clients: ClientRelations = null) -> void:
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)
	_is_configured = _validate_config()
	if clients != null:
		_clients = clients
	else:
		_clients = ClientRelationsScript.new({
			"default_esteem": float(_config["default_client_esteem"]),
		})


## Client esteem registry owned by this state, shared with offers and consumers.
func get_clients() -> ClientRelations:
	return _clients


## True when the injected config passed validation.
func is_configured() -> bool:
	return _is_configured


## Registers a contract offer from its definition. Returns false, without
## creating anything, for a duplicate id or an incomplete/invalid definition.
func add_offer(definition: Dictionary) -> bool:
	if not _is_configured:
		push_warning("%s: cannot add an offer with an invalid config" % WARNING_PREFIX)
		return false
	var record: Dictionary = _build_record(definition)
	if record.is_empty():
		return false
	var contract_id: StringName = record["id"]
	if _contracts.has(contract_id):
		push_warning("%s: contract '%s' already exists" % [WARNING_PREFIX, contract_id])
		return false
	var client_id: StringName = record["client_id"]
	if not _clients.has_client(client_id):
		_clients.register_client(client_id, float(record["client_esteem"]))
	record["client_esteem"] = _clients.get_esteem(client_id)
	_contracts[contract_id] = record
	contract_status_changed.emit(contract_id, STATUS_OFFER)
	return true


## Moves an offer to active and fixes its absolute deadline.
## [param current_day] is the game day of the acceptance. Returns false for an
## unknown contract, a contract that is not an offer, or a negative day.
func accept(contract_id: StringName, current_day: int) -> bool:
	var record: Dictionary = _require_status(contract_id, STATUS_OFFER)
	if record.is_empty() or current_day < 0:
		return false
	record["accepted_day"] = current_day
	_set_deadline_days(record, int(record["deadline_days"]))
	_set_status(contract_id, record, STATUS_ACTIVE)
	if current_day >= int(_config["sawing_unlock_day"]):
		meeting_requested.emit(contract_id)
	return true


## Player path. The offer waits for the acquisition meeting. Deadline is unset
## until [method open_project]. Staff automation keeps [method accept].
func schedule_offer(contract_id: StringName, current_day: int) -> bool:
	var record: Dictionary = _require_status(contract_id, STATUS_OFFER)
	if record.is_empty() or current_day < 1:
		return false
	record["accepted_day"] = current_day
	record["deadline_day"] = -1
	record["deadline_hour"] = -1
	_set_status(contract_id, record, STATUS_NEGOTIATION)
	return true


## Turns a won negotiation into an active project. [param day] is the close day,
## so later phrase deltas rebuild the deadline from that day.
func open_project(contract_id: StringName, day: int) -> bool:
	var record: Dictionary = _require_status(contract_id, STATUS_NEGOTIATION)
	if record.is_empty() or day < 1:
		return false
	record["accepted_day"] = day
	_set_deadline_days(record, int(record["deadline_days"]))
	_set_status(contract_id, record, STATUS_ACTIVE)
	return true


## Adds up to the missing work. A finished late project retains its late payout.
## Returns the amount actually applied. Only active contracts accept work.
func add_work(contract_id: StringName, units: float) -> float:
	var record: Dictionary = _record(contract_id)
	if record.is_empty() or record["status"] not in [STATUS_ACTIVE, STATUS_LATE] or units <= 0.0:
		return 0.0
	var remaining: float = get_remaining_work(contract_id)
	var applied: float = minf(units, remaining)
	if applied <= 0.0:
		return 0.0
	record["work_done"] = float(record["work_done"]) + applied
	var left: float = get_remaining_work(contract_id)
	work_added.emit(contract_id, applied, left)
	if left <= 0.0 and record["status"] == STATUS_ACTIVE:
		_set_status(contract_id, record, STATUS_READY)
	return applied


## Applies a quality delta to an active or ready contract, clamped to 0..100.
## Returns false for any other status.
func apply_quality_delta(contract_id: StringName, delta: float) -> bool:
	var record: Dictionary = _record(contract_id)
	if record.is_empty():
		return false
	var status: StringName = record["status"]
	if status != STATUS_ACTIVE and status != STATUS_READY:
		return false
	var quality: float = clampf(float(record["quality"]) + delta, QUALITY_MIN, QUALITY_MAX)
	record["quality"] = quality
	quality_changed.emit(contract_id, quality)
	return true


## Applies one condition change negotiated in a meeting (#121, #163).
##
## [param condition] is `&"price"` (lucas), `&"deadline"` (hours), `&"work_units"`
## (units) or `&"quality"` (points). Active, ready and late contracts accept the
## change; every other status rejects it. Price never drops below
## [constant PRICE_MIN], work required never below the work already done, quality
## is clamped to 0..100 and a deadline always keeps at least one day from the
## acceptance. A deadline change moves the deadline by exactly that many game
## hours (rounded to the hour).
## Returns false for an unknown contract, an unknown condition or a non-finite
## delta.
func apply_negotiated_change(contract_id: StringName, condition: StringName, delta: float) -> bool:
	var record: Dictionary = _record(contract_id)
	if record.is_empty() or not is_finite(delta):
		return false
	if not (StringName(record["status"]) in NEGOTIABLE_STATUSES):
		return false
	match condition:
		&"price":
			var price: int = maxi(PRICE_MIN, int(record["agreed_price"]) + roundi(delta))
			if price == int(record["agreed_price"]):
				return true
			record["agreed_price"] = price
			conditions_changed.emit(contract_id)
			return true
		&"deadline":
			var hours: int = roundi(delta)
			if hours == 0:
				return true
			var minimum: int = _deadline_hour_for(int(record["accepted_day"]), 1)
			var deadline_hour: int = maxi(minimum, int(record["deadline_hour"]) + hours)
			if deadline_hour == int(record["deadline_hour"]):
				return true
			_set_deadline_hour(record, deadline_hour)
			conditions_changed.emit(contract_id)
			return true
		&"work_units":
			var minimum: float = maxf(float(record["work_done"]), WORK_REQUIRED_MIN)
			var required: float = maxf(float(record["work_required"]) + delta, minimum)
			if is_equal_approx(required, float(record["work_done"])):
				required = float(record["work_done"])   # no float residue can strand a ready contract
			if is_equal_approx(required, float(record["work_required"])):
				return true
			record["work_required"] = required
			conditions_changed.emit(contract_id)
			var status: StringName = record["status"]
			if status == STATUS_ACTIVE and float(record["work_done"]) >= required:
				_set_status(contract_id, record, STATUS_READY)
			elif status == STATUS_READY and get_remaining_work(contract_id) > 0.0:
				# Added scope must be workable: a ready contract only takes delivery.
				_set_status(contract_id, record, STATUS_ACTIVE)
			return true
		&"quality":
			var quality: float = clampf(float(record["quality"]) + delta, QUALITY_MIN, QUALITY_MAX)
			record["quality"] = quality
			quality_changed.emit(contract_id, quality)
			return true
	push_warning("%s: unknown condition '%s'" % [WARNING_PREFIX, condition])
	return false


## Pays a deliverable contract (see [method can_deliver]) through
## [param economy] and marks it delivered. A late contract pays the late ratio.
##
## The movement id is derived from the contract id, so even a replay that reached
## the money module cannot credit the price twice. Returns false, without changing
## the status, when the economy rejects the credit.
func deliver(contract_id: StringName, economy: Object) -> bool:
	var record: Dictionary = _record(contract_id)
	if record.is_empty():
		return false
	if not can_deliver(contract_id):
		return false
	var status: StringName = record["status"]
	if economy == null or not economy.has_method(ECONOMY_CREDIT_METHOD):
		push_warning("%s: delivery needs an economy collaborator" % WARNING_PREFIX)
		return false
	return _settle_delivery(
		contract_id, record, _payout_for(record), _esteem_delta_for(record, status == STATUS_LATE), economy
	)


## Resolution of a recovery meeting (CON-021, OQ-10): an alternative delivery of
## a late project that ignores the late ratio. [param outcome] is one of
## `&"perfect"`, `&"partial"` or `&"failed"` (the meeting's result). A perfect
## outcome delivers as if on time (on-time payout and esteem); a partial outcome
## pays the full agreed price with the late esteem penalty; a failed outcome marks
## the contract lost, pays nothing and applies the recovery failure penalty.
## Returns false for an unknown outcome or contract, a contract that is not late
## with its work done, or an economy that rejects the credit.
func deliver_recovered(contract_id: StringName, economy: Object, outcome: StringName) -> bool:
	if outcome != &"perfect" and outcome != &"partial" and outcome != &"failed":
		push_warning("%s: unknown recovery outcome '%s'" % [WARNING_PREFIX, outcome])
		return false
	var record: Dictionary = _record(contract_id)
	if record.is_empty() or StringName(record["status"]) != STATUS_LATE \
			or get_remaining_work(contract_id) > 0.0:
		return false
	if outcome == &"failed":
		_set_status(contract_id, record, STATUS_LOST)
		record["client_esteem"] = _clients.adjust_esteem(
			StringName(record["client_id"]), float(_config["esteem_recovery_fail_penalty"])
		)
		return true
	if economy == null or not economy.has_method(ECONOMY_CREDIT_METHOD):
		push_warning("%s: recovery delivery needs an economy collaborator" % WARNING_PREFIX)
		return false
	if outcome == &"perfect":
		return _settle_delivery(
			contract_id, record, _on_time_payout(record), _esteem_delta_for(record, false), economy
		)
	return _settle_delivery(
		contract_id, record, int(record["agreed_price"]), float(_config["esteem_late_penalty"]), economy
	)


## Marks every active or ready contract whose deadline already passed as late,
## judging from the start of [param current_day]. Returns how many contracts
## changed. The deadline day itself is still on time.
func advance_day(current_day: int) -> int:
	if current_day < 0:
		return 0
	return _flip_late((current_day - 1) * HOURS_PER_DAY)


## Marks every active or ready contract whose deadline hour the clock has passed
## as late. [param hour] is the clock hour (0-23) of [param day]. A contract is
## still on time at its deadline hour itself. Returns how many contracts changed.
func advance_hour(day: int, hour: int) -> int:
	if day < 0 or hour < 0 or hour >= HOURS_PER_DAY:
		return 0
	return _flip_late(_hour_of(day, hour))


## Closes an offer with the decline esteem delta (free by default, BUG-D3).
## Returns false for an unknown contract or one that is not an offer.
func decline_offer(contract_id: StringName) -> bool:
	var record: Dictionary = _require_status(contract_id, STATUS_OFFER)
	if record.is_empty():
		return false
	_set_status(contract_id, record, STATUS_CANCELLED)
	var client_id: StringName = StringName(record["client_id"])
	record["client_esteem"] = _clients.adjust_esteem(client_id, float(_config["esteem_decline_delta"]))
	return true


## Cancels an active, ready or late contract with the cancellation esteem penalty.
## A contract still in negotiation has no work to lose: it is cancelled free of
## charge. An offer is declined instead, through [method decline_offer].
func cancel(contract_id: StringName) -> bool:
	var record: Dictionary = _record(contract_id)
	if record.is_empty():
		return false
	var status: StringName = record["status"]
	if status == STATUS_OFFER:
		return decline_offer(contract_id)
	if status == STATUS_NEGOTIATION:
		# Back to the shape of a cancelled offer: no acceptance, no deadline.
		record["accepted_day"] = -1
		record["deadline_day"] = -1
		record["deadline_hour"] = -1
		_set_status(contract_id, record, STATUS_CANCELLED)
		return true
	if status not in [STATUS_ACTIVE, STATUS_READY, STATUS_LATE]:
		return false
	_set_status(contract_id, record, STATUS_CANCELLED)
	var client_id: StringName = StringName(record["client_id"])
	record["client_esteem"] = _clients.adjust_esteem(client_id, float(_config["esteem_cancel_penalty"]))
	return true


## Marks an active, ready or late contract as lost.
func mark_lost(contract_id: StringName) -> bool:
	var record: Dictionary = _record(contract_id)
	if record.is_empty():
		return false
	var status: StringName = record["status"]
	if status != STATUS_ACTIVE and status != STATUS_READY and status != STATUS_LATE \
			and status != STATUS_NEGOTIATION:
		return false
	_set_status(contract_id, record, STATUS_LOST)
	return true


func has_contract(contract_id: StringName) -> bool:
	return _contracts.has(contract_id)


func get_status(contract_id: StringName) -> StringName:
	var record: Dictionary = _record(contract_id)
	return STATUS_NONE if record.is_empty() else StringName(record["status"])


func is_ready(contract_id: StringName) -> bool:
	return get_status(contract_id) == STATUS_READY


func get_work_required(contract_id: StringName) -> float:
	var record: Dictionary = _record(contract_id)
	return 0.0 if record.is_empty() else float(record["work_required"])


func get_work_done(contract_id: StringName) -> float:
	var record: Dictionary = _record(contract_id)
	return 0.0 if record.is_empty() else float(record["work_done"])


func get_remaining_work(contract_id: StringName) -> float:
	return maxf(get_work_required(contract_id) - get_work_done(contract_id), 0.0)


## True when the contract is ready or late and has no work left.
func can_deliver(contract_id: StringName) -> bool:
	return get_status(contract_id) in [STATUS_READY, STATUS_LATE] and get_remaining_work(contract_id) <= 0.0


func needs_development(contract_id: StringName) -> bool:
	return get_status(contract_id) in [STATUS_ACTIVE, STATUS_LATE] and get_remaining_work(contract_id) > 0.0


## Contracts that still need development work (active or late, with work
## left). Allocates nothing, so mission facts can poll it.
func count_development_projects() -> int:
	var count := 0
	for contract_id: StringName in _contracts:
		if needs_development(contract_id):
			count += 1
	return count


func get_quality(contract_id: StringName) -> float:
	var record: Dictionary = _record(contract_id)
	return 0.0 if record.is_empty() else float(record["quality"])


## Quality the client expects. Kept separate from progress: 100% work with low
## quality is a valid state.
func get_quality_expected(contract_id: StringName) -> float:
	var record: Dictionary = _record(contract_id)
	return 0.0 if record.is_empty() else float(record["quality_expected"])


func get_agreed_price(contract_id: StringName) -> int:
	var record: Dictionary = _record(contract_id)
	return 0 if record.is_empty() else int(record["agreed_price"])


func get_client_id(contract_id: StringName) -> StringName:
	var record: Dictionary = _record(contract_id)
	return EMPTY_ID if record.is_empty() else StringName(record["client_id"])


func get_client_esteem(contract_id: StringName) -> float:
	var record: Dictionary = _record(contract_id)
	if record.is_empty():
		return 0.0
	return _clients.get_esteem(StringName(record["client_id"]))


func get_accepted_day(contract_id: StringName) -> int:
	var record: Dictionary = _record(contract_id)
	return -1 if record.is_empty() else int(record["accepted_day"])


func get_deadline_day(contract_id: StringName) -> int:
	var record: Dictionary = _record(contract_id)
	return -1 if record.is_empty() else int(record["deadline_day"])


## Absolute game hour the contract is due, or -1 while it has no deadline.
func get_deadline_hour(contract_id: StringName) -> int:
	var record: Dictionary = _record(contract_id)
	return -1 if record.is_empty() else int(record["deadline_hour"])


## Game hours from [param hour] of [param day] until the deadline; negative once
## it passed, and 0 for a contract with no deadline.
func get_hours_until_deadline(contract_id: StringName, day: int, hour: int) -> int:
	var deadline_hour: int = get_deadline_hour(contract_id)
	return 0 if deadline_hour < 0 else deadline_hour - _hour_of(day, hour)


## Returns a detached copy of the contract record, or an empty dictionary.
func get_contract(contract_id: StringName) -> Dictionary:
	var record: Dictionary = _record(contract_id)
	return {} if record.is_empty() else record.duplicate(true)


func get_contract_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_contracts.keys())
	ids.sort()
	return ids


## Delivered contracts of [param client_id] (OQ-08 contacts). Records are never pruned.
func get_delivered_count(client_id: StringName) -> int:
	var count: int = 0
	for record: Dictionary in _contracts.values():
		if record["status"] == STATUS_DELIVERED and StringName(record["client_id"]) == client_id:
			count += 1
	return count


func get_ids_with_status(status: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	for contract_id: StringName in get_contract_ids():
		if get_status(contract_id) == status:
			ids.append(contract_id)
	return ids


## Returns a per-contract collaborator exposing the four methods the vibecoding
## session (#117) requires, or null for an unknown contract.
func create_view(contract_id: StringName) -> Object:
	if not _contracts.has(contract_id):
		return null
	return ContractView.new(self, contract_id)


## Save section for `SaveService` (#207, SAV-002): every contract record with
## its status, work, quality and days. Client esteem is the section of
## [ClientRelations], and the config is balance data, so neither is saved here.
func to_save() -> Dictionary:
	return {SAVE_KEY_CONTRACTS: _contracts.duplicate(true)}


## Replaces every contract with a section from [method to_save]. Returns false,
## changing nothing, for a malformed section. Emits no signal and pays nothing:
## a delivered contract comes back delivered, and the economy section holds its
## payment.
func from_save(data: Dictionary) -> bool:
	if not (data.size() == 1 and data.has(SAVE_KEY_CONTRACTS)) or typeof(data[SAVE_KEY_CONTRACTS]) != TYPE_DICTIONARY:
		return _reject_save("expected only the key '%s' holding a dictionary" % SAVE_KEY_CONTRACTS)
	var saved: Dictionary = data[SAVE_KEY_CONTRACTS]
	var contracts: Dictionary[StringName, Dictionary] = {}
	for contract_id: Variant in saved:
		var candidate: Variant = _with_deadline_hour(saved[contract_id])
		var problem: String = _saved_record_problem(contract_id, candidate)
		if not problem.is_empty():
			return _reject_save("contract '%s': %s" % [contract_id, problem])
		var record: Dictionary = candidate.duplicate(true)
		# Saves from before the reopen rule can hold a ready record with work left.
		if record["status"] == STATUS_READY and record["work_done"] < record["work_required"]:
			record["status"] = STATUS_ACTIVE
		contracts[contract_id] = record
	_contracts = contracts
	return true


## v1.0.0 saved the deadline as a day only. Returns [param record] with the
## deadline hour of the end of that workday added when it lacks the field; any
## other shape is returned untouched for validation to judge.
func _with_deadline_hour(record: Variant) -> Variant:
	if typeof(record) != TYPE_DICTIONARY or record.has("deadline_hour") \
			or typeof(record.get("deadline_day")) != TYPE_INT:
		return record
	var upgraded: Dictionary = record.duplicate(true)
	var day: int = upgraded["deadline_day"]
	upgraded["deadline_hour"] = -1 if day == -1 else _deadline_hour_for(0, day)
	return upgraded


## Why [param record] cannot be restored under [param contract_id], or "".
func _saved_record_problem(contract_id: Variant, record: Variant) -> String:
	if typeof(contract_id) != TYPE_STRING_NAME or contract_id == EMPTY_ID:
		return "the id must be a non-empty StringName"
	if typeof(record) != TYPE_DICTIONARY or record.size() != SAVE_RECORD_TYPES.size():
		return "the record must hold exactly the fields %s" % [SAVE_RECORD_TYPES.keys()]
	for field: String in SAVE_RECORD_TYPES:
		var value: Variant = record.get(field)
		if typeof(value) != SAVE_RECORD_TYPES[field]:
			return "field '%s' must have type %s" % [field, type_string(SAVE_RECORD_TYPES[field])]
		if typeof(value) == TYPE_FLOAT and not is_finite(value):
			return "field '%s' must be finite" % field
	if record["id"] != contract_id or record["client_id"] == EMPTY_ID:
		return "the record id must match its key and the client id cannot be empty"
	if record["work_required"] <= 0.0 or record["work_done"] < 0.0:
		return "work_required must be positive and work_done not negative"
	if record["agreed_price"] <= 0 or record["deadline_days"] < 1:
		return "agreed_price must be positive and deadline_days at least 1"
	for field: String in ["quality", "quality_expected", "client_esteem"]:
		if record[field] < QUALITY_MIN or record[field] > QUALITY_MAX:
			return "field '%s' must be within [0, 100]" % field
	var saved_hour: int = record["deadline_hour"]
	if (saved_hour == -1) != (record["deadline_day"] == -1) \
			or (saved_hour != -1 and (saved_hour < 0 or _day_of_hour(saved_hour) != record["deadline_day"])):
		return "the deadline hour and the deadline day do not agree"
	var status: StringName = record["status"]
	if status == STATUS_NEGOTIATION:
		if int(record["accepted_day"]) < 1 or int(record["deadline_day"]) != -1:
			return "negotiation needs an accepted day and no deadline"
		return ""
	if status != STATUS_OFFER and status != STATUS_CANCELLED and not status in ACCEPTED_STATUSES:
		return "unknown status '%s'" % status
	var accepted_day: int = record["accepted_day"]
	# A negotiation lost at its meeting never got a deadline. v1.0.0 saved it so.
	if status == STATUS_LOST and accepted_day >= 1 and record["deadline_day"] == -1:
		return ""
	if accepted_day == -1:
		if record["deadline_day"] != -1 or status in ACCEPTED_STATUSES:
			return "status '%s' needs an accepted day and a deadline" % status
	elif accepted_day < 0 or status == STATUS_OFFER or record["deadline_day"] != accepted_day + record["deadline_days"]:
		return "the accepted day and the deadline do not match status '%s'" % status
	return ""


func _reject_save(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false


## Payout rule: late deliveries pay the late ratio. On time, quality at or above
## the expected value pays the whole price; below it the share falls linearly to
## the graded floor (70 %) at the tolerance, and beyond the tolerance the poor
## ratio (50 %) applies (BAL-D8).
func _payout_for(record: Dictionary) -> int:
	if StringName(record["status"]) == STATUS_LATE:
		return roundi(float(int(record["agreed_price"])) * float(_config["late_payout_ratio"]))
	return _on_time_payout(record)


## What the contract pays when delivered on time: the agreed price graded by the
## gap between the expected and the delivered quality.
func _on_time_payout(record: Dictionary) -> int:
	var price: int = int(record["agreed_price"])
	var gap: float = float(record["quality_expected"]) - float(record["quality"])
	var tolerance: float = float(_config["quality_tolerance"])
	if gap <= 0.0:
		return price
	if gap > tolerance:
		return roundi(float(price) * float(_config["poor_quality_payout_ratio"]))
	var floor_ratio: float = float(_config["graded_payout_floor_ratio"])
	return roundi(float(price) * (1.0 - (1.0 - floor_ratio) * gap / tolerance))


## Credits [param payout], marks the contract delivered and applies the esteem
## change. The movement id is derived from the contract id so a replay cannot pay
## twice. Returns false, leaving the status untouched, when the economy rejects it.
func _settle_delivery(
	contract_id: StringName, record: Dictionary, payout: int, esteem_delta: float, economy: Object
) -> bool:
	if contract_id == INTRO_CONTRACT_ID:
		payout = maxi(payout, INTRO_MIN_PAYOUT)
	var movement_id: StringName = StringName("contract_delivery:%s" % contract_id)
	if not economy.credit(payout, movement_id):
		push_warning("%s: the economy rejected the delivery of '%s'" % [WARNING_PREFIX, contract_id])
		return false
	_set_status(contract_id, record, STATUS_DELIVERED)
	record["client_esteem"] = _clients.adjust_esteem(StringName(record["client_id"]), esteem_delta)
	delivered.emit(contract_id, payout)
	return true


## Esteem change applied once, at delivery or cancellation.
func _esteem_delta_for(record: Dictionary, was_late: bool) -> float:
	if was_late:
		return float(_config["esteem_late_penalty"])
	var gap: float = float(record["quality_expected"]) - float(record["quality"])
	if gap <= 0.0:
		return float(_config["esteem_reward"])
	if gap <= float(_config["quality_tolerance"]):
		return float(_config["esteem_minor_penalty"])
	return float(_config["esteem_major_penalty"])


## Absolute game hour at [param hour] (0-23 clock) of [param day].
func _hour_of(day: int, hour: int) -> int:
	return (day - 1) * HOURS_PER_DAY + posmod(hour - DAY_START_HOUR, HOURS_PER_DAY)


## Day an absolute game hour falls on.
@warning_ignore("integer_division")
func _day_of_hour(hour: int) -> int:
	return hour / HOURS_PER_DAY + 1


## Deadline hour of a contract accepted on [param accepted_day] that lasts
## [param days] days: the end of the workday of day accepted + days.
func _deadline_hour_for(accepted_day: int, days: int) -> int:
	return (accepted_day + days - 1) * HOURS_PER_DAY + WORKDAY_HOURS


func _set_deadline_days(record: Dictionary, days: int) -> void:
	_set_deadline_hour(record, _deadline_hour_for(int(record["accepted_day"]), days))


## Keeps the hour, the day it falls on and the days from the acceptance in step.
func _set_deadline_hour(record: Dictionary, deadline_hour: int) -> void:
	record["deadline_hour"] = deadline_hour
	record["deadline_day"] = _day_of_hour(deadline_hour)
	record["deadline_days"] = int(record["deadline_day"]) - int(record["accepted_day"])


func _flip_late(now_hour: int) -> int:
	var flipped: int = 0
	for contract_id: StringName in _contracts:
		var record: Dictionary = _contracts[contract_id]
		var status: StringName = record["status"]
		if status != STATUS_ACTIVE and status != STATUS_READY:
			continue
		if now_hour > int(record["deadline_hour"]):
			_set_status(contract_id, record, STATUS_LATE)
			flipped += 1
	return flipped


func _record(contract_id: StringName) -> Dictionary:
	return _contracts.get(contract_id, {})


func _require_status(contract_id: StringName, expected: StringName) -> Dictionary:
	var record: Dictionary = _record(contract_id)
	if record.is_empty():
		return {}
	if StringName(record["status"]) != expected:
		return {}
	return record


func _set_status(contract_id: StringName, record: Dictionary, status: StringName) -> void:
	record["status"] = status
	contract_status_changed.emit(contract_id, status)


func _build_record(definition: Dictionary) -> Dictionary:
	var required: Array[StringName] = [
		&"id", &"client_id", &"work_required", &"agreed_price", &"deadline_days",
	]
	if not definition.has_all(required):
		push_warning("%s: contract definition is missing required fields" % WARNING_PREFIX)
		return {}
	var contract_id: StringName = StringName(definition["id"])
	var client_id: StringName = StringName(definition["client_id"])
	if contract_id == EMPTY_ID or client_id == EMPTY_ID:
		push_warning("%s: contract and client ids cannot be empty" % WARNING_PREFIX)
		return {}
	if float(definition["work_required"]) <= 0.0:
		push_warning("%s: work_required must be positive" % WARNING_PREFIX)
		return {}
	if int(definition["agreed_price"]) <= 0:
		push_warning("%s: agreed_price must be positive" % WARNING_PREFIX)
		return {}
	if int(definition["deadline_days"]) < 1:
		push_warning("%s: deadline_days must be at least 1" % WARNING_PREFIX)
		return {}
	var quality_expected: float = float(definition.get("quality_expected", _config["default_quality_expected"]))
	if quality_expected < QUALITY_MIN or quality_expected > QUALITY_MAX:
		push_warning("%s: quality_expected must be within [0, 100]" % WARNING_PREFIX)
		return {}
	var client_esteem: float = float(definition.get("client_esteem", _config["default_client_esteem"]))
	if client_esteem < QUALITY_MIN or client_esteem > QUALITY_MAX:
		push_warning("%s: client_esteem must be within [0, 100]" % WARNING_PREFIX)
		return {}
	return {
		"id": contract_id,
		"client_id": client_id,
		"work_required": float(definition["work_required"]),
		"work_done": 0.0,
		"agreed_price": int(definition["agreed_price"]),
		"deadline_days": int(definition["deadline_days"]),
		"deadline_day": -1,
		"deadline_hour": -1,
		"accepted_day": -1,
		"quality": float(_config["starting_quality"]),
		"quality_expected": quality_expected,
		"client_esteem": client_esteem,
		"status": STATUS_OFFER,
	}


func _validate_config() -> bool:
	if float(_config["sawing_unlock_day"]) < 1.0:
		push_warning("%s: sawing_unlock_day must be at least 1" % WARNING_PREFIX)
		return false
	var starting_quality: float = float(_config["starting_quality"])
	if starting_quality < QUALITY_MIN or starting_quality > QUALITY_MAX:
		push_warning("%s: starting_quality must be within [0, 100]" % WARNING_PREFIX)
		return false
	var default_expected: float = float(_config["default_quality_expected"])
	if default_expected < QUALITY_MIN or default_expected > QUALITY_MAX:
		push_warning("%s: default_quality_expected must be within [0, 100]" % WARNING_PREFIX)
		return false
	var graded_floor: float = float(_config["graded_payout_floor_ratio"])
	if graded_floor < float(_config["poor_quality_payout_ratio"]) or graded_floor > 1.0:
		push_warning("%s: graded_payout_floor_ratio must sit between the poor ratio and 1" % WARNING_PREFIX)
		return false
	var default_esteem: float = float(_config["default_client_esteem"])
	if default_esteem < QUALITY_MIN or default_esteem > QUALITY_MAX:
		push_warning("%s: default_client_esteem must be within [0, 100]" % WARNING_PREFIX)
		return false
	if float(_config["late_payout_ratio"]) < 0.0 or float(_config["late_payout_ratio"]) > 1.0:
		push_warning("%s: late_payout_ratio must be within [0, 1]" % WARNING_PREFIX)
		return false
	if float(_config["poor_quality_payout_ratio"]) < 0.0 or float(_config["poor_quality_payout_ratio"]) > 1.0:
		push_warning("%s: poor_quality_payout_ratio must be within [0, 1]" % WARNING_PREFIX)
		return false
	if float(_config["quality_tolerance"]) < 0.0:
		push_warning("%s: quality_tolerance cannot be negative" % WARNING_PREFIX)
		return false
	if float(_config["esteem_reward"]) < 0.0:
		push_warning("%s: esteem_reward cannot be negative" % WARNING_PREFIX)
		return false
	for penalty_key: String in ["esteem_minor_penalty", "esteem_major_penalty", "esteem_late_penalty", "esteem_cancel_penalty", "esteem_recovery_fail_penalty", "esteem_decline_delta"]:
		if float(_config[penalty_key]) > 0.0:
			push_warning("%s: %s cannot be positive" % [WARNING_PREFIX, penalty_key])
			return false
	return true


## Minimal collaborator the vibecoding session can hold for one contract.
class ContractView extends RefCounted:
	var _state: Object
	var _contract_id: StringName

	func _init(state: Object, contract_id: StringName) -> void:
		_state = state
		_contract_id = contract_id

	func get_remaining_work() -> float:
		return _state.get_remaining_work(_contract_id)

	func add_work(units: float) -> float:
		return _state.add_work(_contract_id, units)

	func apply_quality_delta(delta: float) -> bool:
		return _state.apply_quality_delta(_contract_id, delta)

	func get_quality() -> float:
		return _state.get_quality(_contract_id)

	## True once the contract has nothing left to build: ready, or late and complete.
	func is_ready() -> bool:
		return _state.can_deliver(_contract_id)
