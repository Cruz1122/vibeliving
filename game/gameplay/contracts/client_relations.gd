class_name ClientRelations
extends RefCounted
## Client esteem for one save game (#123).
##
## Estima (esteem) is the player's standing with one client, 0 to 100, starting at
## 50 for a new client. Deliveries raise or lower it, cancelling costs the most,
## and a client below [code]min_offer_esteem[/code] stops offering until it
## recovers [code]daily_recovery[/code] points per day.
##
## The module owns only the storage, the clamping, the offer gate and the daily
## recovery. It does not know about contract quality, prices or offers: the
## contracts module decides which delta a delivery or a cancellation applies.

## Emitted after a client's esteem actually changes.
signal esteem_changed(client_id: StringName, esteem: float)

const WARNING_PREFIX: String = "ClientRelations"
const EMPTY_ID: StringName = &""
const ESTEEM_MIN: float = 0.0
const ESTEEM_MAX: float = 100.0

const SAVE_KEY_ESTEEM: String = "esteem"

const DEFAULT_CONFIG: Dictionary = {
	"default_esteem": 50.0,
	"min_offer_esteem": 20.0,
	"daily_recovery": 2.0,
	# OQ-08: a contact (listed in Mensajes Redactar) has this esteem or more...
	"contact_esteem": 50.0,
	# ...and at least this many delivered contracts.
	"contact_deliveries": 1,
}

var _config: Dictionary = {}
var _is_configured: bool = false
var _esteem: Dictionary[StringName, float] = {}


func _init(config: Dictionary = {}) -> void:
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)
	_is_configured = _validate_config()


## True when the injected config passed validation.
func is_configured() -> bool:
	return _is_configured


## Registers a client with [param initial_esteem] (clamped), or with the default
## when the value is negative. Registering an existing client changes nothing.
func register_client(client_id: StringName, initial_esteem: float = -1.0) -> bool:
	if client_id == EMPTY_ID:
		push_warning("%s: client id cannot be empty" % WARNING_PREFIX)
		return false
	if _esteem.has(client_id):
		return true
	var initial: float = float(_config["default_esteem"]) if initial_esteem < 0.0 else initial_esteem
	_esteem[client_id] = clampf(initial, ESTEEM_MIN, ESTEEM_MAX)
	return true


func has_client(client_id: StringName) -> bool:
	return _esteem.has(client_id)


## Returns the current esteem, or the default for a client that was never
## registered. An unknown client is not created by this read.
func get_esteem(client_id: StringName) -> float:
	return float(_esteem.get(client_id, _config["default_esteem"]))


## Overwrites one client's esteem, clamped to 0..100. Returns false for an empty
## id or an unfinished config.
func set_esteem(client_id: StringName, value: float) -> bool:
	if not _is_configured or client_id == EMPTY_ID:
		return false
	return _store(client_id, value)


## Adds [param delta] to one client's esteem, clamped to 0..100, and returns the
## stored value.
func adjust_esteem(client_id: StringName, delta: float) -> float:
	if not _is_configured or client_id == EMPTY_ID:
		return get_esteem(client_id)
	_store(client_id, get_esteem(client_id) + delta)
	return get_esteem(client_id)


## True when the client is allowed to make offers.
func can_offer(client_id: StringName) -> bool:
	return get_esteem(client_id) >= float(_config["min_offer_esteem"])


## True when the client is a contact (OQ-08): [code]contact_esteem[/code] or more and
## at least [code]contact_deliveries[/code] delivered contracts. The deliveries come from
## the caller (ContractsState.get_delivered_count) so this save section stays esteem-only.
func is_contact(client_id: StringName, delivered_contracts: int) -> bool:
	return has_client(client_id) and get_esteem(client_id) >= float(_config["contact_esteem"]) \
		and delivered_contracts >= int(_config["contact_deliveries"])


## Recovers [code]daily_recovery[/code] points for every client still below the
## offer threshold. Returns how many clients recovered.
func recover_day() -> int:
	var minimum: float = float(_config["min_offer_esteem"])
	var recovery: float = float(_config["daily_recovery"])
	var recovered: int = 0
	for client_id: StringName in _esteem:
		var current: float = float(_esteem[client_id])
		if current >= minimum:
			continue
		_store(client_id, current + recovery)
		recovered += 1
	return recovered


func get_client_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_esteem.keys())
	ids.sort()
	return ids


## Average esteem over the registered clients, or the default when there are
## none. Display only.
func get_reputation() -> float:
	if _esteem.is_empty():
		return float(_config["default_esteem"])
	var total: float = 0.0
	for value: float in _esteem.values():
		total += value
	return total / float(_esteem.size())


## Save section for `SaveService` (#207, SAV-002): the esteem of every
## registered client.
func to_save() -> Dictionary:
	return {SAVE_KEY_ESTEEM: _esteem.duplicate()}


## Replaces every client's esteem with a section from [method to_save]. Returns
## false, changing nothing, for a malformed section. Emits no
## [signal esteem_changed]: a load restores standing, it does not change it.
func from_save(data: Dictionary) -> bool:
	if not (data.size() == 1 and data.has(SAVE_KEY_ESTEEM)) or typeof(data[SAVE_KEY_ESTEEM]) != TYPE_DICTIONARY:
		return _reject_save("expected only the key '%s' holding a dictionary" % SAVE_KEY_ESTEEM)
	var saved: Dictionary = data[SAVE_KEY_ESTEEM]
	var esteem: Dictionary[StringName, float] = {}
	for client_id: Variant in saved:
		var value: Variant = saved[client_id]
		if typeof(client_id) != TYPE_STRING_NAME or client_id == EMPTY_ID:
			return _reject_save("client ids must be non-empty StringNames")
		if typeof(value) != TYPE_FLOAT or not (value >= ESTEEM_MIN and value <= ESTEEM_MAX):
			return _reject_save("esteem of '%s' must be a float in [0, 100]" % client_id)
		esteem[client_id] = value
	_esteem = esteem
	return true


func _reject_save(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false


func _store(client_id: StringName, value: float) -> bool:
	var clamped: float = clampf(value, ESTEEM_MIN, ESTEEM_MAX)
	var changed: bool = not _esteem.has(client_id) or not is_equal_approx(float(_esteem[client_id]), clamped)
	_esteem[client_id] = clamped
	if changed:
		esteem_changed.emit(client_id, clamped)
	return true


func _validate_config() -> bool:
	var default_esteem: float = float(_config["default_esteem"])
	if default_esteem < ESTEEM_MIN or default_esteem > ESTEEM_MAX:
		push_warning("%s: default_esteem must be within [0, 100]" % WARNING_PREFIX)
		return false
	var minimum: float = float(_config["min_offer_esteem"])
	if minimum < ESTEEM_MIN or minimum > ESTEEM_MAX:
		push_warning("%s: min_offer_esteem must be within [0, 100]" % WARNING_PREFIX)
		return false
	if float(_config["daily_recovery"]) <= 0.0:
		push_warning("%s: daily_recovery must be positive" % WARNING_PREFIX)
		return false
	return true
