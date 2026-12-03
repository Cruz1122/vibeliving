class_name EconomyState
extends RefCounted
## Authoritative single-account money state for one save game (#115).
##
## Every income and every charge in the game writes through this one account:
## contract deliveries, shop purchases, tool subscriptions and payroll. There is
## no per-system wallet, no interest, no bankruptcy and no game over for debt:
## the balance is allowed to stay negative indefinitely.
##
## Every movement carries a caller-owned `id`. Replaying the same `id` is a
## no-op so a duplicated signal or a retried call never charges or pays twice.

## Emitted after the balance actually changes. Rejected calls never emit.
signal balance_changed(balance: int)

## Balance of a new game: the debt of the first AI subscription.
const STARTING_BALANCE: int = -80

const WARNING_PREFIX: String = "EconomyState"
const EMPTY_ID: StringName = &""

const SAVE_KEY_BALANCE: String = "balance"
const SAVE_KEY_APPLIED_IDS: String = "applied_ids"
const SAVE_KEYS: Array[String] = [SAVE_KEY_BALANCE, SAVE_KEY_APPLIED_IDS]

var _balance: int = STARTING_BALANCE
## Ids already applied, in any direction. Only successful movements are
## recorded, so a rejected purchase can still succeed later under the same id.
var _applied_ids: Dictionary[StringName, bool] = {}


## Creates an account. Tests and future save loading may pass another starting
## balance; a new game keeps the card's debt of -80.
func _init(initial_balance: int = STARTING_BALANCE) -> void:
	_balance = initial_balance


## Returns the current balance in lucas. It may be negative.
func get_balance() -> int:
	return _balance


## Adds [param amount] to the balance and records [param id] as applied.
## Returns false, without touching the balance, for a non-positive amount, an
## empty id, or an id that was already applied.
func credit(amount: int, id: StringName) -> bool:
	if not _is_valid_movement(amount, id, "credit"):
		return false
	if _applied_ids.has(id):
		_warn_duplicate(id)
		return false
	_applied_ids[id] = true
	_apply_delta(amount)
	return true


## Buys something for [param price] only when the balance covers it.
## Returns false, without touching the balance, for a non-positive price, an
## empty id, a duplicate id, or insufficient funds. A rejected purchase does not
## record its id, so the same purchase can be retried once the player has money.
func try_purchase(price: int, id: StringName) -> bool:
	if not _is_valid_movement(price, id, "purchase"):
		return false
	if _applied_ids.has(id):
		_warn_duplicate(id)
		return false
	if _balance < price:
		push_warning("%s: insufficient balance for purchase '%s' (price %d, balance %d)" % [
			WARNING_PREFIX, id, price, _balance,
		])
		return false
	_applied_ids[id] = true
	_apply_delta(-price)
	return true


## Charges [param amount] unconditionally, even when the balance ends negative.
## Used by obligations that must never be skipped: payroll, rent, subscriptions.
func charge_obligation(amount: int, id: StringName) -> bool:
	if not _is_valid_movement(amount, id, "obligation"):
		return false
	if _applied_ids.has(id):
		_warn_duplicate(id)
		return false
	_applied_ids[id] = true
	_apply_delta(-amount)
	return true


## Save section for `SaveService` (#207, SAV-002, SAV-010): the balance and
## every movement id already applied, so a load never charges or pays twice.
func to_save() -> Dictionary:
	var applied_ids: Array[StringName] = []
	applied_ids.assign(_applied_ids.keys())
	return {
		SAVE_KEY_BALANCE: _balance,
		SAVE_KEY_APPLIED_IDS: applied_ids,
	}


## Replaces the account with a section from [method to_save]. Returns false,
## changing nothing, for a malformed section. Emits no signal: a load restores
## the balance, it does not move money.
func from_save(data: Dictionary) -> bool:
	if not (data.size() == SAVE_KEYS.size() and data.has_all(SAVE_KEYS)):
		return _reject_save("expected exactly the keys %s" % [SAVE_KEYS])
	var balance: Variant = data[SAVE_KEY_BALANCE]
	if typeof(balance) != TYPE_INT:
		return _reject_save("balance must be an int")
	var saved_ids: Variant = data[SAVE_KEY_APPLIED_IDS]
	if typeof(saved_ids) != TYPE_ARRAY:
		return _reject_save("applied_ids must be an array")
	var applied_ids: Dictionary[StringName, bool] = {}
	for id: Variant in saved_ids:
		if typeof(id) != TYPE_STRING_NAME or id == EMPTY_ID or applied_ids.has(id):
			return _reject_save("applied_ids must hold distinct non-empty StringNames")
		applied_ids[id] = true
	_balance = balance
	_applied_ids = applied_ids
	return true


func _reject_save(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false


func _is_valid_movement(amount: int, id: StringName, operation: String) -> bool:
	if id == EMPTY_ID:
		push_warning("%s: %s needs a non-empty id" % [WARNING_PREFIX, operation])
		return false
	if amount <= 0:
		push_warning("%s: %s amount must be positive, got %d" % [WARNING_PREFIX, operation, amount])
		return false
	return true


func _warn_duplicate(id: StringName) -> void:
	push_warning("%s: id '%s' was already applied" % [WARNING_PREFIX, id])


func _apply_delta(delta: int) -> void:
	_balance += delta
	balance_changed.emit(_balance)
