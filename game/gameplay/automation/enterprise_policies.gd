class_name EnterprisePolicies
extends RefCounted
## Enterprise acquisition and coordination policies (#124, AUT-001 to AUT-004).
##
## The module consumes only the public APIs of [CompanyState] and
## [ContractsState]. An acquisition employee decides each offer against the
## active policies and a coordination employee assigns accepted projects to free
## developers. Each decision can be wrong with the provisional OQ-41 chance:
## 5 % + 0.4 per stress point above 50 + 10 while distracted, capped at 50 %.
##
## No role means no automation: without an acquisition and a coordination
## employee the policies do not run. The player keeps the manual API through
## [method accept_manually], [method assign_manually] and
## [method cancel_manually] (AUT-004).

## Emitted after a policy value or toggle changes, with the whole policy.
signal policy_changed(policy_id: StringName, value: int, enabled: bool)
## Emitted for every evaluated offer, accepted or not.
signal decision_made(decision: Dictionary)

const POLICY_MIN_PROFIT: StringName = &"min_profit"
const POLICY_VIABLE_DEADLINE: StringName = &"viable_deadline"
const POLICY_MAX_DIFFICULTY: StringName = &"max_difficulty"
const POLICY_STATION_RESERVE: StringName = &"station_reserve"
const POLICY_IDS: Array[StringName] = [
	POLICY_MIN_PROFIT, POLICY_VIABLE_DEADLINE, POLICY_MAX_DIFFICULTY, POLICY_STATION_RESERVE,
]

## Provisional ranges of the phone contract (`presentation_phone.md`, #203).
const DEFAULT_POLICIES: Dictionary = {
	POLICY_MIN_PROFIT: {"value": 0, "enabled": false, "min": 0, "max": 20000, "step": 500},
	POLICY_VIABLE_DEADLINE: {"value": 1, "enabled": false, "min": 1, "max": 10, "step": 1},
	POLICY_MAX_DIFFICULTY: {"value": 1, "enabled": false, "min": 1, "max": 5, "step": 1},
	POLICY_STATION_RESERVE: {"value": 0, "enabled": false, "min": 0, "max": 10, "step": 1},
}

const BASE_ERROR_CHANCE: float = 0.05
const STRESS_ERROR_PER_POINT: float = 0.004
const STRESS_THRESHOLD: float = 50.0
const DISTRACTED_ERROR_CHANCE: float = 0.10
const MAX_ERROR_CHANCE: float = 0.50
## Hours of one paid workday used to turn the estimated hours into salary days.
## The shortest workday is 09:00 to 17:00 (OQ-34), so the estimate is cautious.
const STAFF_DAY_HOURS: float = 8.0
## Decisions kept for the UI log; older ones are dropped.
const MAX_DECISIONS: int = 50
const UNKNOWN_DIFFICULTY: int = -1
const EMPTY_ID: StringName = &""
const WARNING_PREFIX: String = "EnterprisePolicies"
const SAVE_KEY_POLICIES: String = "policies"
const SAVE_KEY_VALUE: String = "value"
const SAVE_KEY_ENABLED: String = "enabled"

var _company: CompanyState = null
var _contracts: ContractsState = null
var _policies: Dictionary[StringName, Dictionary] = {}
var _error_roll: Callable = Callable()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_decisions: Array[Dictionary] = []
## `func(contract_id: StringName) -> int`: canonical difficulty of a contract,
## [constant UNKNOWN_DIFFICULTY] when it has none. [ContractsState] records omit
## difficulty, so stored offers are looked up here instead of passing the filter.
var _difficulty_source: Callable = Callable()
## Last day the operations idle notice was taken. Not saved: after a load the
## notice may show once more that day.
var _idle_notice_day: int = -1


## [param error_roll] is `func(chance: float) -> bool` or a
## [RandomNumberGenerator]. Tests inject either; the game leaves it empty and
## the module rolls its own generator. [param initial] may hold
## `id -> {value, enabled}` or `id -> [value, enabled]`.
func _init(
	company: CompanyState,
	contracts: ContractsState,
	error_roll: Variant = null,
	initial: Dictionary = {}
) -> void:
	_company = company
	_contracts = contracts
	_policies = _default_policies()
	for policy_id: Variant in initial:
		if not (policy_id is StringName) or not (initial[policy_id] is Dictionary):
			continue
		var entry: Dictionary = initial[policy_id]
		set_policy(policy_id, int(entry.get("value", 0)), bool(entry.get("enabled", false)))
	if error_roll is Callable and error_roll.is_valid():
		_error_roll = error_roll
	elif error_roll is RandomNumberGenerator:
		_rng = error_roll
		_error_roll = _roll
	else:
		_rng.randomize()
		_error_roll = _roll


# --- Policies ---


## Sets where the max-difficulty policy finds the difficulty of an offer that
## carries none (a stored [ContractsState] record). The session passes its
## content catalog; an invalid callable clears the source.
func set_difficulty_source(source: Callable) -> void:
	_difficulty_source = source


## Sets the value and enabled flag of [param policy_id]. Returns false, changing
## nothing, for an unknown id or a value outside the provisional range.
func set_policy(policy_id: StringName, value: int, enabled: bool) -> bool:
	var spec: Dictionary = _policies.get(policy_id, {})
	if spec.is_empty():
		return _warn("unknown policy '%s'" % policy_id)
	if value < int(spec["min"]) or value > int(spec["max"]):
		return _warn(
			"policy '%s' must be %d to %d, got %d" % [policy_id, spec["min"], spec["max"], value]
		)
	spec["value"] = value
	spec["enabled"] = enabled
	policy_changed.emit(policy_id, value, enabled)
	return true


## Whole policy `{id, value, enabled, min, max, step}`, or `{}` for an unknown id.
func get_policy(policy_id: StringName) -> Dictionary:
	var spec: Dictionary = _policies.get(policy_id, {})
	if spec.is_empty():
		return {}
	return {
		"id": policy_id,
		"value": spec["value"],
		"enabled": spec["enabled"],
		"min": spec["min"],
		"max": spec["max"],
		"step": spec["step"],
	}


## Every policy in phone order.
func get_policies() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for policy_id: StringName in POLICY_IDS:
		result.append(get_policy(policy_id))
	return result


func is_policy_enabled(policy_id: StringName) -> bool:
	return bool(_policies.get(policy_id, {}).get("enabled", false))


func has_active_policies() -> bool:
	for policy_id: StringName in POLICY_IDS:
		if is_policy_enabled(policy_id):
			return true
	return false


## True when at least one policy is enabled and the offer satisfies every active
## one. `min_profit` compares the price minus the estimated salary cost of the
## project (the days the best free developer needs, times its salary) with the
## value; `viable_deadline` keeps the value as the shortest deadline in days and
## also needs the estimated days to fit the offer's deadline. Without an eligible
## developer there is no estimate, so these two do not fail the offer: the lack
## of capacity does (AUT-002). With no active policy the automation takes nothing, so this returns false.
## `station_reserve` keeps that many free developers unassigned. While
## `max_difficulty` is enabled an offer of unknown difficulty is deferred.
func matches_policies(offer: Dictionary) -> bool:
	return _matches(offer, true)


## The rules of [method matches_policies]. [param with_capacity] false skips
## `station_reserve`: it depends on who is free and on shift right now, so an
## offer it defers must stay open, while one the content policies reject is
## declined.
func _matches(offer: Dictionary, with_capacity: bool) -> bool:
	return has_active_policies() and _failed_policy(offer, with_capacity) == EMPTY_ID


## The first enabled policy, in [constant POLICY_IDS] order, that [param offer]
## breaks, or `&""` when it breaks none. [param with_capacity] as in [method _matches].
func _failed_policy(offer: Dictionary, with_capacity: bool) -> StringName:
	for policy_id: StringName in POLICY_IDS:
		if not is_policy_enabled(policy_id):
			continue
		var value: int = int(_policies[policy_id]["value"])
		match policy_id:
			POLICY_MIN_PROFIT:
				if _offer_price(offer) - _staff_cost(offer) < value:
					return policy_id
			POLICY_VIABLE_DEADLINE:
				if _offer_deadline(offer) < value or _staff_days(offer) > _offer_deadline(offer):
					return policy_id
			POLICY_MAX_DIFFICULTY:
				var difficulty: int = _offer_difficulty(offer)
				if difficulty == UNKNOWN_DIFFICULTY or difficulty > value:
					return policy_id
			POLICY_STATION_RESERVE:
				if with_capacity and _company.get_eligible_developers().size() <= value:
					return policy_id
	return EMPTY_ID


## Alias used by the app when it marks an offer card.
func get_policy_match(offer: Dictionary) -> bool:
	return matches_policies(offer)


# --- Decisions ---


## Employee with the highest social skill in [param role], or `&""` when the
## role is not on staff (OQ-41). Ties keep the earliest hire.
func get_role_employee(role: StringName) -> StringName:
	var best: StringName = EMPTY_ID
	var best_social: float = -1.0
	for employee: Dictionary in _company.get_employees_by_role(role):
		var employee_id: StringName = employee["id"]
		var social: float = _company.get_employee_social_skill(employee_id)
		if social > best_social:
			best = employee_id
			best_social = social
	return best


func get_acquisition_employee() -> StringName:
	return _get_admin_employee(&"")


func get_coordination_employee() -> StringName:
	return _get_admin_employee(&"crews")


func _get_admin_employee(duty: StringName) -> StringName:
	var best: StringName = EMPTY_ID
	var best_social: float = -1.0
	for employee: Dictionary in _company.get_employees_by_role(CompanyState.ROLE_ADMINISTRATIVE):
		if employee.get("admin_duty", EMPTY_ID) != duty:
			continue
		var employee_id: StringName = employee["id"]
		var social: float = _company.get_employee_social_skill(employee_id)
		if social > best_social:
			best = employee_id
			best_social = social
	return best


## OQ-41 error chance of one decision, in [0.05, 0.50].
func get_error_chance(employee_id: StringName) -> float:
	var stress: float = _company.get_employee_stress_points(employee_id)
	var chance: float = BASE_ERROR_CHANCE + STRESS_ERROR_PER_POINT * maxf(stress - STRESS_THRESHOLD, 0.0)
	if _company.is_employee_distracted(employee_id):
		chance += DISTRACTED_ERROR_CHANCE
	return clampf(chance, 0.0, MAX_ERROR_CHANCE)


## Evaluates one offer. The offer must exist in [ContractsState] or be a valid
## definition from `add_offer`. Returns a decision dictionary and emits
## [signal decision_made]. Without both roles the policy does not run and nothing
## changes.
func evaluate_offer(offer: Dictionary, current_day: int) -> Dictionary:
	var contract_id: StringName = StringName(offer.get("id", EMPTY_ID))
	if contract_id == EMPTY_ID:
		return _blocked(contract_id, &"invalid_offer")
	if current_day < 0:
		return _blocked(contract_id, &"invalid_day")
	if not has_active_policies():
		return _blocked(contract_id, &"no_active_policies")
	var acquisition: StringName = get_acquisition_employee()
	var coordination: StringName = get_coordination_employee()
	if acquisition == EMPTY_ID or coordination == EMPTY_ID:
		return _blocked(contract_id, &"missing_roles")
	if not _contracts.has_contract(contract_id):
		if not _contracts.add_offer(offer):
			return _blocked(contract_id, &"invalid_offer")
	if _contracts.get_status(contract_id) != ContractsState.STATUS_OFFER:
		return _blocked(contract_id, &"not_an_offer")

	var matches: bool = matches_policies(offer)
	var acquisition_error: bool = _roll_error(acquisition)
	var accept: bool = matches != acquisition_error
	var decision: Dictionary = {
		"offer_id": contract_id,
		"accepted": false,
		"assigned_to": EMPTY_ID,
		"matches_policies": matches,
		"failed_policy": _failed_policy(offer, true),
		"acquisition_employee": acquisition,
		"acquisition_error": acquisition_error,
		"coordination_employee": coordination,
		"coordination_error": false,
		"acquisition_error_chance": get_error_chance(acquisition),
		"wrong": acquisition_error,
		"reason": &"",
	}
	if not accept:
		decision["reason"] = &"wrong_discard" if acquisition_error else &"policy_rejected"
		# An offer the content policies reject leaves the board so the next day can
		# publish new ones. A capacity deferral (reserve) or a mistake stays open.
		if not acquisition_error and not _matches(offer, false):
			_contracts.decline_offer(contract_id)
		return _record(decision)
	if _company.get_eligible_developers().is_empty():
		decision["reason"] = &"no_free_developer"
		return _record(decision)
	if not _contracts.accept(contract_id, current_day):
		decision["reason"] = &"accept_failed"
		return _record(decision)
	decision["accepted"] = true
	var coordination_error: bool = _roll_error(coordination)
	decision["coordination_error"] = coordination_error
	decision["coordination_error_chance"] = get_error_chance(coordination)
	decision["wrong"] = acquisition_error or coordination_error
	var developer: StringName = _pick_developer(coordination_error)
	if developer == EMPTY_ID:
		decision["reason"] = &"no_free_developer"
	elif _company.assign(developer, contract_id):
		decision["assigned_to"] = developer
		decision["reason"] = &"assigned"
	else:
		decision["reason"] = &"assign_failed"
	return _record(decision)


## Evaluates every open offer of the day. [param offers] may hold raw offer
## dictionaries (with `difficulty` for the max-difficulty policy); when empty the
## module reads the current offers of [ContractsState]. Returns the decision log.
## Without both roles or active policies it changes nothing and returns `[]`.
func run_day(current_day: int, offers: Array = []) -> Array[Dictionary]:
	var decisions: Array[Dictionary] = []
	if current_day < 0 or not has_active_policies():
		return decisions
	if get_acquisition_employee() == EMPTY_ID or get_coordination_employee() == EMPTY_ID:
		return decisions
	if offers.is_empty():
		for contract_id: StringName in _contracts.get_ids_with_status(ContractsState.STATUS_OFFER):
			decisions.append(evaluate_offer(_contracts.get_contract(contract_id), current_day))
		return decisions
	for raw: Variant in offers:
		if raw is Dictionary:
			decisions.append(evaluate_offer(raw, current_day))
	return decisions


## Operations duty accepts and assigns available offers without requiring a
## separate acquisition or crews administrator. It only acts under at least one
## enabled policy: with every policy off it accepts nothing (AUT-001, AUT-004).
## It does not wait for a negotiation meeting; the player path does (AUT-004).
## An offer that fails the policies is declined so the board refills.
func run_operations(day: int, intro_id: StringName = &"") -> Array[Dictionary]:
	var decisions: Array[Dictionary] = []
	if day < 0 or not has_active_policies() or not _company.has_available_operations_admin():
		return decisions
	for contract_id: StringName in _contracts.get_ids_with_status(ContractsState.STATUS_OFFER):
		var offer: Dictionary = _contracts.get_contract(contract_id)
		if offer.is_empty() or contract_id == intro_id:
			continue
		# Read once: accepting consumes a free developer and changes the reserve.
		var matches: bool = matches_policies(offer)
		if not matches:
			if not _matches(offer, false):
				_contracts.decline_offer(contract_id)
			continue
		var developer: StringName = _pick_available_operations_developer()
		if developer == EMPTY_ID:
			continue
		var accepted: bool = _contracts.accept(contract_id, day)
		var assigned: StringName = developer if accepted and _company.assign(developer, contract_id) else EMPTY_ID
		var decision := _blocked(contract_id, &"assigned" if assigned != EMPTY_ID else &"accept_failed")
		decision["accepted"] = accepted
		decision["assigned_to"] = assigned
		decision["matches_policies"] = matches
		decisions.append(_record(decision))
	return decisions


## True the first time per [param day] that an operations admin is available but
## every policy is off, so the session can say why nothing is being accepted.
func take_operations_idle_notice(day: int) -> bool:
	if has_active_policies() or not _company.has_available_operations_admin() or day == _idle_notice_day:
		return false
	_idle_notice_day = day
	return true


func _pick_available_operations_developer() -> StringName:
	var eligible: Array[Dictionary] = _company.get_eligible_developers()
	return EMPTY_ID if eligible.is_empty() else eligible[0]["id"]


## The latest [constant MAX_DECISIONS] decisions, for the UI log.
func get_last_decisions() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for decision: Dictionary in _last_decisions:
		copy.append(decision.duplicate(true))
	return copy


# --- Manual path (AUT-004) ---


## The player accepts an offer without the policies. Nothing in this module
## blocks it.
func accept_manually(offer_id: StringName, current_day: int) -> bool:
	return _contracts.accept(offer_id, current_day)


## The player assigns a project to any employee; the domain enforces the rest.
func assign_manually(project_id: StringName, employee_id: StringName) -> bool:
	return _company.assign(employee_id, project_id)


## The player cancels an offer, an active project or a ready one.
func cancel_manually(contract_id: StringName) -> bool:
	return _contracts.cancel(contract_id)


# --- Save (core_save.md) ---


## Save provider: the value and toggle of every policy. The decision log is a
## view of the latest run and starts empty after a load.
func to_save() -> Dictionary:
	var policies: Dictionary[StringName, Dictionary] = {}
	for policy_id: StringName in POLICY_IDS:
		var spec: Dictionary = _policies[policy_id]
		policies[policy_id] = {SAVE_KEY_VALUE: spec["value"], SAVE_KEY_ENABLED: spec["enabled"]}
	return {SAVE_KEY_POLICIES: policies}


## Replaces every policy with [param data] from `to_save()`. Emits nothing.
## Returns false and changes nothing for a missing policy or a value outside its
## range.
func from_save(data: Dictionary) -> bool:
	var saved: Variant = data.get(SAVE_KEY_POLICIES)
	if data.size() != 1 or not (saved is Dictionary) or saved.size() != POLICY_IDS.size():
		return _warn("save rejected, expected exactly the %d policies" % POLICY_IDS.size())
	var restored: Dictionary[StringName, Dictionary] = _default_policies()
	for policy_id: StringName in POLICY_IDS:
		var entry: Variant = saved.get(policy_id)
		if not (entry is Dictionary) or entry.size() != 2:
			return _warn("save rejected, invalid policy '%s'" % policy_id)
		var value: Variant = entry.get(SAVE_KEY_VALUE)
		var enabled: Variant = entry.get(SAVE_KEY_ENABLED)
		var spec: Dictionary = restored[policy_id]
		if typeof(value) != TYPE_INT or typeof(enabled) != TYPE_BOOL:
			return _warn("save rejected, invalid policy '%s'" % policy_id)
		if value < int(spec["min"]) or value > int(spec["max"]):
			return _warn("save rejected, policy '%s' out of range" % policy_id)
		spec["value"] = value
		spec["enabled"] = enabled
	_policies = restored
	_last_decisions.clear()
	return true


# --- Rules ---


func _default_policies() -> Dictionary[StringName, Dictionary]:
	var result: Dictionary[StringName, Dictionary] = {}
	for policy_id: StringName in POLICY_IDS:
		var spec: Dictionary = DEFAULT_POLICIES[policy_id]
		result[policy_id] = spec.duplicate(true)
	return result


func _offer_price(offer: Dictionary) -> int:
	if offer.has("agreed_price"):
		return int(offer["agreed_price"])
	return int(offer.get("base_price", 0))


func _offer_deadline(offer: Dictionary) -> int:
	return int(offer.get("deadline_days", -1))


## Salary days the best free developer needs for [param offer] at its nominal
## rate, or 0 when there is no estimate (no eligible developer, no work figure,
## cannot produce). Failing open here is deliberate: with nobody to estimate, the
## policies fall back to the price check and the days floor, and the lack of staff
## is a capacity matter (`no_free_developer`) that leaves the offer open instead of
## declining it.
func _staff_days(offer: Dictionary) -> int:
	var estimate: Dictionary = _staff_estimate(offer)
	return int(estimate.get("days", 0))


## Salary paid for those days, or 0 when there is no estimate.
func _staff_cost(offer: Dictionary) -> int:
	var estimate: Dictionary = _staff_estimate(offer)
	return int(estimate.get("days", 0)) * int(estimate.get("salary", 0))


func _staff_estimate(offer: Dictionary) -> Dictionary:
	var work: float = float(offer.get("work_required", 0.0))
	var developer: StringName = _pick_developer(false)
	if work <= 0.0 or developer == EMPTY_ID:
		return {}
	var hours: float = _company.estimate_offer_hours(developer, work)
	if hours < 0.0:
		return {}
	var salary: int = 0
	for employee: Dictionary in _company.get_employees():
		if employee["id"] == developer:
			salary = int(employee["salary"])
	return {"days": ceili(hours / STAFF_DAY_HOURS), "salary": salary}


## The offer's own difficulty, else the catalog's, else [constant UNKNOWN_DIFFICULTY].
func _offer_difficulty(offer: Dictionary) -> int:
	if offer.has("difficulty"):
		return int(offer["difficulty"])
	if _difficulty_source.is_valid():
		return int(_difficulty_source.call(StringName(offer.get("id", EMPTY_ID))))
	return UNKNOWN_DIFFICULTY


## Normal decisions assign the most productive free developer; a coordination
## error assigns the least productive one (OQ-41).
func _pick_developer(lowest: bool) -> StringName:
	var free: Array[Dictionary] = _company.get_eligible_developers()
	if free.is_empty():
		return EMPTY_ID
	var chosen: Dictionary = free[0]
	var chosen_productivity: int = int(chosen["attributes"].get("productivity", 0))
	for employee: Dictionary in free:
		var productivity: int = int(employee["attributes"].get("productivity", 0))
		if (lowest and productivity < chosen_productivity) or (not lowest and productivity > chosen_productivity):
			chosen = employee
			chosen_productivity = productivity
	return chosen["id"]


func _roll_error(employee_id: StringName) -> bool:
	return _error_roll.call(get_error_chance(employee_id))


func _roll(chance: float) -> bool:
	return _rng.randf() < chance


func _blocked(contract_id: StringName, reason: StringName) -> Dictionary:
	return {
		"offer_id": contract_id,
		"accepted": false,
		"assigned_to": EMPTY_ID,
		"matches_policies": false,
		"failed_policy": EMPTY_ID,
		"acquisition_employee": EMPTY_ID,
		"acquisition_error": false,
		"coordination_employee": EMPTY_ID,
		"coordination_error": false,
		"acquisition_error_chance": 0.0,
		"wrong": false,
		"reason": reason,
	}


func _record(decision: Dictionary) -> Dictionary:
	_last_decisions.append(decision.duplicate(true))
	if _last_decisions.size() > MAX_DECISIONS:
		_last_decisions.pop_front()
	decision_made.emit(decision.duplicate(true))
	return decision


func _warn(message: String) -> bool:
	push_warning("%s: %s" % [WARNING_PREFIX, message])
	return false
