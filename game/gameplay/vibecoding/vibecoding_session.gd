class_name VibecodingSession
extends RefCounted
## Domain rules for one vibecoding session (#117).
##
## A session resolves one attempt per sweep of the timing bar: a hit adds work
## to the contract, a miss lowers the contract quality and raises stress. The
## module owns the verdict, the work arithmetic and the session lifecycle. It
## does not draw the bar, read input, or own health: the presentation layer
## reports the indicator position, and the contract and vitals collaborators are
## injected.
##
## Every rule number (zone width, work per hit, tool and team factors, stress
## thresholds, miss penalties) comes from the injected config. Nothing here is
## hardcoded, because the values are provisional until R5 signs the balance data.

## Emitted for every resolved attempt. A rejected attempt (duplicate crossing,
## invalid position, inactive session) emits nothing.
signal attempt_resolved(hit: bool, work_added: float)

## Emitted once when the session stops, with the documented reason.
signal session_finished(reason: StringName)

## Emitted when a full streak reaches the configured threshold (#161).
signal streak_reached(streak: int, dopamine_added: float)

const REASON_COMPLETED: StringName = &"completed"
const REASON_LEFT: StringName = &"left"

const BAR_MIN: float = 0.0
const BAR_MAX: float = 1.0
## Sentinel for callers that cannot provide a sweep id yet (see attempt()).
const NO_CROSSING: int = -1

const WARNING_PREFIX: String = "VibecodingSession"
const STRESS_BAR_ID: StringName = &"stress"
const DOPAMINE_BAR_ID: StringName = &"dopamine"

## Collaborator methods required from the contract (#116 while it lands).
const CONTRACT_METHODS: Array[StringName] = [
	&"get_remaining_work", &"add_work", &"apply_quality_delta", &"is_ready",
]

var _config: Dictionary = {}
var _vitals: Object = null
var _attributes: Object = null
var _is_configured: bool = false

var _is_active: bool = false
var _contract: Object = null
var _contract_id: StringName = &""
var _station_id: StringName = &""
var _tool_factor: float = 1.0
var _team_factor: float = 1.0
var _stress: float = 0.0
var _zone_center: float = 0.5
var _last_crossing: int = NO_CROSSING
var _has_last_crossing: bool = false
var _streak: int = 0


## Builds a session from balance data. [param vitals] is optional: when it
## exposes `adjust_bar_value(bar_id, delta)`, a miss moves the stress bar and a
## full streak moves the dopamine bar through it. [param attributes] is optional:
## when it exposes `get_work_multiplier()`, the protagonist work capacity scales
## every hit (#161).
func _init(config: Dictionary, vitals: Object = null, attributes: Object = null) -> void:
	_config = config
	_vitals = vitals
	_attributes = attributes
	_is_configured = _validate_config()


## True when the injected config passed validation.
func is_configured() -> bool:
	return _is_configured


## True while attempts are accepted.
func is_active() -> bool:
	return _is_active


func get_contract_id() -> StringName:
	return _contract_id


func get_station_id() -> StringName:
	return _station_id


## Current effective zone width as a ratio of the bar, after stress.
func get_effective_zone_ratio() -> float:
	if not _is_configured:
		return BAR_MIN
	var ratio: float = _config["zone_ratio"] * _stress_multiplier()
	return maxf(ratio, float(_config["min_zone_ratio"]))


## Inclusive [start, end] bounds of the effective zone, clipped to the bar.
func get_zone_bounds() -> Vector2:
	var half: float = get_effective_zone_ratio() * 0.5
	return Vector2(maxf(BAR_MIN, _zone_center - half), minf(BAR_MAX, _zone_center + half))


## Moves the zone centre. Out-of-bar values are rejected.
func set_zone_center(center: float) -> bool:
	if center < BAR_MIN or center > BAR_MAX:
		push_warning("%s: zone centre must be within [0, 1], got %s" % [WARNING_PREFIX, center])
		return false
	_zone_center = center
	return true


## Reports the current stress on the GDD 0-100 scale. The config decides which
## thresholds shrink the zone, so the caller only forwards the value.
func set_stress(stress: float) -> bool:
	if stress < 0.0:
		push_warning("%s: stress cannot be negative, got %s" % [WARNING_PREFIX, stress])
		return false
	_stress = stress
	return true


func get_stress() -> float:
	return _stress


## Consecutive hits since the last miss, leave or award.
func get_streak() -> int:
	return _streak


## Opens a session for [param contract_id] at [param station_id].
##
## [param contract] is the contract state (#116); the four methods listed in
## CONTRACT_METHODS are required. Tool and team levels select the injected
## factors. Returns false, without opening, for a missing collaborator, an
## already active session, an unfinished config, an unknown level, or a
## contract with no work left.
func start(
	contract_id: StringName,
	station_id: StringName,
	contract: Object,
	tool_level: StringName,
	team_level: int
) -> bool:
	if not _is_configured:
		push_warning("%s: cannot start with an invalid config" % WARNING_PREFIX)
		return false
	if _is_active:
		push_warning("%s: a session is already active" % WARNING_PREFIX)
		return false
	if contract == null or not _has_contract_api(contract):
		push_warning("%s: contract does not expose the required API" % WARNING_PREFIX)
		return false
	if not _config["tool_factors"].has(tool_level):
		push_warning("%s: unknown tool level '%s'" % [WARNING_PREFIX, tool_level])
		return false
	if not _config["team_factors"].has(team_level):
		push_warning("%s: unknown team level %d" % [WARNING_PREFIX, team_level])
		return false
	if float(contract.get_remaining_work()) <= 0.0:
		push_warning("%s: contract '%s' has no work left" % [WARNING_PREFIX, contract_id])
		return false

	_contract = contract
	_contract_id = contract_id
	_station_id = station_id
	_tool_factor = float(_config["tool_factors"][tool_level])
	_team_factor = float(_config["team_factors"][team_level])
	_last_crossing = NO_CROSSING
	_has_last_crossing = false
	_streak = 0
	_is_active = true
	return true


## Resolves one attempt at [param position] (0.0-1.0 along the bar).
##
## [param crossing_index] identifies the sweep of the indicator. Several
## attempts with the same index count once: the extra ones return false and
## emit nothing. Callers that cannot supply a sweep id yet pass NO_CROSSING and
## every call resolves, which keeps the view's own per-sweep limit working.
func attempt(position: float, crossing_index: int = NO_CROSSING) -> bool:
	if not _is_active:
		push_warning("%s: no active session" % WARNING_PREFIX)
		return false
	if position < BAR_MIN or position > BAR_MAX:
		push_warning("%s: indicator position must be within [0, 1], got %s" % [WARNING_PREFIX, position])
		return false
	if crossing_index != NO_CROSSING:
		if _has_last_crossing and crossing_index == _last_crossing:
			return false
		_last_crossing = crossing_index
		_has_last_crossing = true

	var bounds: Vector2 = get_zone_bounds()
	var hit: bool = position >= bounds.x and position <= bounds.y
	var work_added: float = 0.0

	if hit:
		work_added = _award_work()
		_register_hit()
	else:
		_streak = 0
		_apply_miss()

	attempt_resolved.emit(hit, work_added)

	if hit and _contract.is_ready():
		_finish(REASON_COMPLETED)
	return true


## Stops the session, keeping the work and quality already applied.
func finish(reason: StringName = REASON_LEFT) -> bool:
	if not _is_active:
		return false
	_finish(reason)
	return true


func _award_work() -> float:
	var remaining: float = float(_contract.get_remaining_work())
	var requested: float = float(_config["hit_work_units"]) * _tool_factor * _team_factor * _work_multiplier()
	var capped: float = minf(requested, remaining)
	if capped <= 0.0:
		return 0.0
	var applied: float = float(_contract.add_work(capped))
	return maxf(applied, 0.0)


## Counts one hit; at the configured threshold it awards dopamine and restarts
## the streak. A threshold of 0 disables the award but still counts hits.
func _register_hit() -> void:
	_streak += 1
	var threshold: int = int(_config.get("streak_threshold", 0))
	if threshold <= 0 or _streak < threshold:
		return
	var bonus: float = float(_config.get("streak_dopamine_bonus", 0.0))
	var reached: int = _streak
	_streak = 0
	if bonus > 0.0 and _vitals != null and _vitals.has_method(&"adjust_bar_value"):
		_vitals.adjust_bar_value(DOPAMINE_BAR_ID, bonus)
	streak_reached.emit(reached, bonus)


func _work_multiplier() -> float:
	if _attributes == null or not _attributes.has_method(&"get_work_multiplier"):
		return 1.0
	return maxf(float(_attributes.get_work_multiplier()), 0.0)


func _apply_miss() -> void:
	_contract.apply_quality_delta(float(_config["miss_quality_delta"]))
	if _vitals != null and _vitals.has_method(&"adjust_bar_value"):
		_vitals.adjust_bar_value(STRESS_BAR_ID, float(_config["miss_stress_delta"]))


func _finish(reason: StringName) -> void:
	_is_active = false
	_streak = 0
	session_finished.emit(reason)


func _stress_multiplier() -> float:
	var multiplier: float = 1.0
	for entry: Dictionary in _config["stress_zone_multipliers"]:
		if _stress >= float(entry["threshold"]):
			multiplier = minf(multiplier, float(entry["multiplier"]))
	return multiplier


func _has_contract_api(contract: Object) -> bool:
	for method: StringName in CONTRACT_METHODS:
		if not contract.has_method(method):
			return false
	return true


func _validate_config() -> bool:
	if not _config.has_all([
		"zone_ratio", "min_zone_ratio", "hit_work_units", "tool_factors",
		"team_factors", "stress_zone_multipliers", "miss_quality_delta",
		"miss_stress_delta",
	]):
		push_warning("%s: config is missing required keys" % WARNING_PREFIX)
		return false
	if float(_config["zone_ratio"]) <= 0.0 or float(_config["zone_ratio"]) > 1.0:
		push_warning("%s: zone_ratio must be within (0, 1]" % WARNING_PREFIX)
		return false
	if float(_config["min_zone_ratio"]) <= 0.0 or float(_config["min_zone_ratio"]) > 1.0:
		push_warning("%s: min_zone_ratio must be within (0, 1]" % WARNING_PREFIX)
		return false
	if float(_config["hit_work_units"]) <= 0.0:
		push_warning("%s: hit_work_units must be positive" % WARNING_PREFIX)
		return false
	if not (_config["tool_factors"] is Dictionary) or _config["tool_factors"].is_empty():
		push_warning("%s: tool_factors must be a non-empty dictionary" % WARNING_PREFIX)
		return false
	if not (_config["team_factors"] is Dictionary) or _config["team_factors"].is_empty():
		push_warning("%s: team_factors must be a non-empty dictionary" % WARNING_PREFIX)
		return false
	if not (_config["stress_zone_multipliers"] is Array):
		push_warning("%s: stress_zone_multipliers must be an array" % WARNING_PREFIX)
		return false
	for entry: Variant in _config["stress_zone_multipliers"]:
		if not (entry is Dictionary) or not entry.has("threshold") or not entry.has("multiplier"):
			push_warning("%s: every stress entry needs threshold and multiplier" % WARNING_PREFIX)
			return false
		if float(entry["multiplier"]) <= 0.0 or float(entry["multiplier"]) > 1.0:
			push_warning("%s: stress multipliers must be within (0, 1]" % WARNING_PREFIX)
			return false
	if float(_config["miss_quality_delta"]) > 0.0:
		push_warning("%s: miss_quality_delta must not be positive" % WARNING_PREFIX)
		return false
	if float(_config["miss_stress_delta"]) < 0.0:
		push_warning("%s: miss_stress_delta must not be negative" % WARNING_PREFIX)
		return false
	if _config.has("streak_threshold") and int(_config["streak_threshold"]) < 0:
		push_warning("%s: streak_threshold cannot be negative" % WARNING_PREFIX)
		return false
	if _config.has("streak_dopamine_bonus") and float(_config["streak_dopamine_bonus"]) < 0.0:
		push_warning("%s: streak_dopamine_bonus cannot be negative" % WARNING_PREFIX)
		return false
	return true
