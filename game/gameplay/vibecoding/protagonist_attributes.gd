class_name ProtagonistAttributes
extends RefCounted
## Work capacity and communication for the protagonist (#161).
##
## Delivering contracts raises the work capacity level; winning meetings raises
## the communication level. Each level adds a percentage to the work per hit and
## a little time to every Aserrador phrase. The module owns only the counters and
## the level arithmetic: it does not know about contracts, meetings or sessions.
##
## Every number (levels, bonuses per level, how many deliveries or meetings a
## level costs) comes from the injected config, because the values are
## provisional until R5 signs the balance data in #191.

const WARNING_PREFIX: String = "ProtagonistAttributes"

const SAVE_KEY_DELIVERED: String = "delivered_contracts"
const SAVE_KEY_MEETINGS: String = "won_meetings"
const SAVE_KEYS: Array[String] = [SAVE_KEY_DELIVERED, SAVE_KEY_MEETINGS]

const DEFAULT_CONFIG: Dictionary = {
	"work_capacity_levels": 5,
	"work_bonus_per_level": 0.05,
	"communication_levels": 3,
	"communication_bonus_seconds": 0.5,
	"deliveries_per_level": 5,
	"meetings_per_level": 5,
}

var _config: Dictionary = {}
var _is_configured: bool = false
var _delivered_contracts: int = 0
var _won_meetings: int = 0


func _init(config: Dictionary = {}) -> void:
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)
	_is_configured = _validate_config()


func is_configured() -> bool:
	return _is_configured


## Counts one delivered contract and returns the resulting work capacity level.
func register_delivery() -> int:
	_delivered_contracts += 1
	return get_work_capacity_level()


## Counts one won meeting and returns the resulting communication level.
func register_meeting_won() -> int:
	_won_meetings += 1
	return get_communication_level()


func get_delivered_contracts() -> int:
	return _delivered_contracts


func get_won_meetings() -> int:
	return _won_meetings


func get_work_capacity_level() -> int:
	return _level(_delivered_contracts, "deliveries_per_level", "work_capacity_levels")


func get_communication_level() -> int:
	return _level(_won_meetings, "meetings_per_level", "communication_levels")


## Multiplier applied to the work of every hit: 1.0 at level 1.
func get_work_multiplier() -> float:
	if not _is_configured:
		return 1.0
	return 1.0 + float(_config["work_bonus_per_level"]) * float(get_work_capacity_level() - 1)


## Extra seconds added to every Aserrador phrase: 0.0 at level 1.
func get_phrase_bonus_seconds() -> float:
	if not _is_configured:
		return 0.0
	return float(_config["communication_bonus_seconds"]) * float(get_communication_level() - 1)


## Save section for `SaveService` (#207, SAV-002): the two counters. Levels
## and bonuses are derived from them and the injected config, so they are not
## saved.
func to_save() -> Dictionary:
	return {
		SAVE_KEY_DELIVERED: _delivered_contracts,
		SAVE_KEY_MEETINGS: _won_meetings,
	}


## Replaces both counters with a section from [method to_save]. Returns false,
## changing nothing, unless both are non-negative ints.
func from_save(data: Dictionary) -> bool:
	if not (data.size() == SAVE_KEYS.size() and data.has_all(SAVE_KEYS)):
		push_warning("%s: save section rejected: expected exactly the keys %s" % [WARNING_PREFIX, SAVE_KEYS])
		return false
	var delivered: Variant = data[SAVE_KEY_DELIVERED]
	var meetings: Variant = data[SAVE_KEY_MEETINGS]
	if typeof(delivered) != TYPE_INT or typeof(meetings) != TYPE_INT or delivered < 0 or meetings < 0:
		push_warning("%s: save section rejected: counters must be non-negative ints" % WARNING_PREFIX)
		return false
	_delivered_contracts = delivered
	_won_meetings = meetings
	return true


func _level(count: int, per_level_key: String, max_level_key: String) -> int:
	if not _is_configured:
		return 1
	var per_level: int = int(_config[per_level_key])
	var max_level: int = int(_config[max_level_key])
	return clampi(1 + int(count / per_level), 1, max_level)


func _validate_config() -> bool:
	for key: String in ["work_capacity_levels", "communication_levels", "deliveries_per_level", "meetings_per_level"]:
		if int(_config[key]) < 1:
			push_warning("%s: %s must be at least 1" % [WARNING_PREFIX, key])
			return false
	for key: String in ["work_bonus_per_level", "communication_bonus_seconds"]:
		if float(_config[key]) < 0.0:
			push_warning("%s: %s cannot be negative" % [WARNING_PREFIX, key])
			return false
	return true
