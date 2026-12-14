class_name EconomyState
extends RefCounted
## Authoritative single-account money state for one save game (#115).
##
## Every income and every charge in the game writes through this one account:
## contract deliveries, shop purchases, tool subscriptions and payroll. There is
## no per-system wallet, no interest, no bankruptcy and no game over for debt:
## the balance is allowed to stay negative indefinitely.
##
## Every movement carries a caller-owned `id`. Replaying the same `id` on the
## day it was applied or the next day is a no-op, so a duplicated signal or a
## retried call never charges or pays twice. Older ids are forgotten (A07-008):
## an id that must stay unique for the whole run carries a serial number or a
## day, or is guarded by the state of the module that owns it.

## Emitted after the balance actually changes. Rejected calls never emit.
signal balance_changed(balance: int)

## Balance of a new game: the debt of the first AI subscription.
const STARTING_BALANCE: int = -80

const WARNING_PREFIX: String = "EconomyState"
const EMPTY_ID: StringName = &""

const SAVE_KEY_BALANCE: String = "balance"
const SAVE_KEY_APPLIED_IDS: String = "applied_ids"
## Optional: absent from sections saved by VibeLiving 1.0.
const SAVE_KEY_PREVIOUS_IDS: String = "previous_ids"
## Optional: absent from sections saved by VibeLiving 1.0.
const SAVE_KEY_DAY: String = "day"
const SAVE_KEYS: Array[String] = [SAVE_KEY_BALANCE, SAVE_KEY_APPLIED_IDS]
const OPTIONAL_SAVE_KEYS: Array[String] = [SAVE_KEY_PREVIOUS_IDS, SAVE_KEY_DAY]
## The day before the first [method begin_day], and of a v1.0 section.
const UNKNOWN_DAY: int = -1

var _balance: int = STARTING_BALANCE
## Ids applied today, in any direction. Only successful movements are recorded,
## so a rejected purchase can still succeed later under the same id.
var _applied_ids: Dictionary[StringName, bool] = {}
## Ids applied yesterday. They still reject a replay; the next day drops them.
var _previous_ids: Dictionary[StringName, bool] = {}
var _day: int = UNKNOWN_DAY


## Creates an account. Tests and future save loading may pass another starting
## balance; a new game keeps the card's debt of -80.
func _init(initial_balance: int = STARTING_BALANCE) -> void:
	_balance = initial_balance


## Returns the current balance in lucas. It may be negative.
func get_balance() -> int:
	return _balance


## Starts [param day]: today's ids become yesterday's and older ids are
## dropped. Idempotent: a replayed or past day changes nothing.
func begin_day(day: int) -> void:
	if day <= _day:
		return
	if day == _day + 1 or _day == UNKNOWN_DAY:
		_previous_ids.assign(_applied_ids)
	else:
		_previous_ids.clear()
	_applied_ids.clear()
	_day = day


## Adds [param amount] to the balance and records [param id] as applied.
## Returns false, without touching the balance, for a non-positive amount, an
## empty id, or an id that was already applied.
func credit(amount: int, id: StringName) -> bool:
	if not _is_valid_movement(amount, id, "credit"):
		return false
	if _is_applied(id):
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
	if _is_applied(id):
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
	if _is_applied(id):
		_warn_duplicate(id)
		return false
	_applied_ids[id] = true
	_apply_delta(-amount)
	return true


## Save section for `SaveService` (#207, SAV-002, SAV-010): the balance, the
## day and the movement ids of today and yesterday, so a load never charges or
## pays twice.
func to_save() -> Dictionary:
	var applied_ids: Array[StringName] = []
	applied_ids.assign(_applied_ids.keys())
	var previous_ids: Array[StringName] = []
	previous_ids.assign(_previous_ids.keys())
	return {
		SAVE_KEY_BALANCE: _balance,
		SAVE_KEY_APPLIED_IDS: applied_ids,
		SAVE_KEY_PREVIOUS_IDS: previous_ids,
		SAVE_KEY_DAY: _day,
	}


## Replaces the account with a section from [method to_save]. Returns false,
## changing nothing, for a malformed section. Emits no signal: a load restores
## the balance, it does not move money. A VibeLiving 1.0 section holds only the
## balance and a flat id list: its ids count as applied today, so the first day
## change keeps them as yesterday's and the second drops them.
func from_save(data: Dictionary) -> bool:
	if not data.has_all(SAVE_KEYS):
		return _reject_save("expected the keys %s" % [SAVE_KEYS])
	for key: Variant in data:
		if not (key in SAVE_KEYS or key in OPTIONAL_SAVE_KEYS):
			return _reject_save("unknown key '%s'" % key)
	var balance: Variant = data[SAVE_KEY_BALANCE]
	if typeof(balance) != TYPE_INT:
		return _reject_save("balance must be an int")
	var day: Variant = data.get(SAVE_KEY_DAY, UNKNOWN_DAY)
	if typeof(day) != TYPE_INT or day < UNKNOWN_DAY:
		return _reject_save("day must be an int of %d or more" % UNKNOWN_DAY)
	var applied_ids: Variant = _read_ids(data[SAVE_KEY_APPLIED_IDS], {})
	if applied_ids == null:
		return _reject_save("applied_ids must hold distinct non-empty StringNames")
	var previous_ids: Variant = _read_ids(data.get(SAVE_KEY_PREVIOUS_IDS, []), applied_ids)
	if previous_ids == null:
		return _reject_save("previous_ids must hold distinct non-empty StringNames not applied today")
	_balance = balance
	_applied_ids = applied_ids
	_previous_ids = previous_ids
	_day = day
	return true


## [param saved] as an id set, or null unless it is an array of distinct
## non-empty StringNames, none of them in [param excluded].
static func _read_ids(saved: Variant, excluded: Dictionary) -> Variant:
	if typeof(saved) != TYPE_ARRAY:
		return null
	var ids: Dictionary[StringName, bool] = {}
	for id: Variant in saved:
		if typeof(id) != TYPE_STRING_NAME or id == EMPTY_ID or ids.has(id) or excluded.has(id):
			return null
		ids[id] = true
	return ids


func _is_applied(id: StringName) -> bool:
	return _applied_ids.has(id) or _previous_ids.has(id)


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
