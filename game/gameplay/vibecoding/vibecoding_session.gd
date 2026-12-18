class_name VibecodingSession
extends RefCounted
## Domain rules for one vibecoding session (#117).
##
## A session accepts every attempt, with no limit per sweep of the timing bar,
## except while the elucubración buff makes the whole bar valid: then one attempt
## per crossing resolves and the rest are ignored (BAL-D1), so mashing Enter
## cannot turn a free zone into free work. A hit adds work to the contract and ramps the minigame: the bar sweeps faster
## and the target zone narrows. A miss only resets the streak and applies the
## quality and stress penalties; it keeps the ramp. The ramp lasts the session
## and the contract: leaving and returning to the same contract keeps it, and only
## a different contract resets it. The module owns the verdict, the work
## arithmetic, the sweep speed, the effective zone and the session lifecycle. It
## does not draw the bar, read input, or own health: the presentation layer
## reports the indicator position, and the contract and vitals collaborators are
## injected.
##
## Every rule number (zone width, sweep speed, ramp factors, work per hit, tool
## and team factors, miss penalties, zone jump) comes from the injected config.
## Nothing here is hardcoded, because the values are provisional until R5 signs
## the balance data. The effects of the well-being state (stress, sleep,
## dopamine, buff, psychosis) arrive as one StateModifiers snapshot through
## set_state_modifiers(); its numbers live in StateModifiers only.

## Emitted for every resolved attempt. A rejected attempt (invalid position,
## inactive session, or a repeat in a buffed crossing) emits nothing.
signal attempt_resolved(hit: bool, work_added: float)

## Emitted once when the session stops, with the documented reason.
signal session_finished(reason: StringName)

## Emitted when a full streak reaches the configured threshold (#161).
signal streak_reached(streak: int, dopamine_added: float)

const REASON_COMPLETED: StringName = &"completed"
const REASON_LEFT: StringName = &"left"

const BAR_MIN: float = 0.0
const BAR_MAX: float = 1.0
## Crossing index of a caller that does not track the sweep; it is never gated.
const NO_CROSSING: int = -1

const BAR_CENTER: float = 0.5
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
## Zone width multiplier of the selected tool (VIB-019); 1.0 without zone_factors.
var _tool_zone_factor: float = 1.0
var _team_factor: float = 1.0
var _modifiers: StateModifiers = StateModifiers.new()
var _rng: RandomNumberGenerator
## Requested center; get_zone_center() keeps the zone inside the bar.
var _zone_center: float = BAR_CENTER
## Psychosis decoy center, NAN while there is no decoy.
var _decoy_center: float = NAN
var _streak: int = 0
## Crossing of the last attempt resolved under the buff, NO_CROSSING otherwise.
var _buff_crossing: int = NO_CROSSING
## Current working width after the ramp, before the state modifiers.
var _zone_ratio: float = 0.0
## Seconds one sweep of the bar takes now; a hit shortens it.
var _crossing_seconds: float = 0.0
## Contract that owns the current ramp. Returning to it keeps the ramp.
var _ramp_contract_id: StringName = &""


## Builds a session from balance data. [param vitals] is optional: when it
## exposes `adjust_bar_value(bar_id, delta)`, a miss moves the stress bar and a
## full streak moves the dopamine bar through it. [param attributes] is optional:
## when it exposes `get_work_multiplier()`, the protagonist work capacity scales
## every hit (#161). [param rng] places the zone after a hit and the psychosis
## decoy; tests inject a seeded one, and a randomized one is made when null.
func _init(
	config: Dictionary,
	vitals: Object = null,
	attributes: Object = null,
	rng: RandomNumberGenerator = null
) -> void:
	_config = config
	_vitals = vitals
	_attributes = attributes
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	_is_configured = _validate_config()
	if _is_configured:
		_reset_ramp()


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


## Current effective zone width as a ratio of the bar: the ramp (already held at
## `min_zone_ratio`) times the tool's `zone_factors` entry, then the state modifiers, never below the modifiers' own
## floor nor wider than the bar. The wellbeing penalty comes after the ramp
## floor, so stress and sleep still narrow a zone the ramp has spent.
func get_effective_zone_ratio() -> float:
	if not _is_configured:
		return BAR_MIN
	return _modifiers.apply_zone(_zone_ratio * _tool_zone_factor)


## Seconds the indicator takes to cross the bar once: the ramp of this session
## with the state modifiers applied. The presentation layer forwards it.
func get_crossing_seconds() -> float:
	return _modifiers.apply_sweep(_crossing_seconds) if _is_configured else 0.0


## Center of the zone, moved inward as needed so the whole zone fits in the bar.
func get_zone_center() -> float:
	var half: float = get_effective_zone_ratio() * 0.5
	return clampf(_zone_center, half, BAR_MAX - half)


## Inclusive [start, end] bounds of the effective zone, always inside the bar.
func get_zone_bounds() -> Vector2:
	var half: float = get_effective_zone_ratio() * 0.5
	var center: float = get_zone_center()
	return Vector2(maxf(BAR_MIN, center - half), minf(BAR_MAX, center + half))


## Moves the zone centre. Out-of-bar values are rejected.
func set_zone_center(center: float) -> bool:
	if center < BAR_MIN or center > BAR_MAX:
		push_warning("%s: zone centre must be within [0, 1], got %s" % [WARNING_PREFIX, center])
		return false
	_zone_center = center
	_place_decoy(true)
	return true


## Applies the effects of the well-being state from now on. The caller sends a
## fresh snapshot whenever the bars, the buff or psychosis change, and draws the
## zone from the getters afterwards, so the verdict and the bar always agree.
func set_state_modifiers(modifiers: StateModifiers) -> bool:
	if modifiers == null:
		push_warning("%s: state modifiers cannot be null" % WARNING_PREFIX)
		return false
	if modifiers.ignores_zone_penalties and not _modifiers.ignores_zone_penalties:
		_buff_crossing = NO_CROSSING
	_modifiers = modifiers
	if modifiers.ignores_zone_penalties:
		# The buff fills the bar from the middle and ends there (spec 19, section 4).
		_zone_center = BAR_CENTER
	_place_decoy(true)
	return true


## True while psychosis shows a decoy zone that fits beside the real one.
func has_decoy_zone() -> bool:
	return not is_nan(_decoy_center)


## Center of the decoy zone, NAN without one. It has the width of the real zone,
## never overlaps it, and an attempt inside it is a miss like any other.
func get_decoy_center() -> float:
	return _decoy_center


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
	_tool_zone_factor = float(_config.get("zone_factors", {}).get(tool_level, 1.0))
	_team_factor = float(_config["team_factors"][team_level])
	_streak = 0
	_buff_crossing = NO_CROSSING
	if _ramp_contract_id != contract_id:
		_reset_ramp()
		_ramp_contract_id = contract_id
	_zone_center = BAR_CENTER
	_place_decoy(false)
	_is_active = true
	return true


## Resolves one attempt at [param position] (0.0-1.0 along the bar).
##
## Every call resolves while the session is active: Enter can be spammed, with no
## one-attempt-per-sweep limit. The exception is the elucubración buff: while it
## is active, [param crossing_index] (the timing-bar crossing the press happened
## in) lets one attempt per crossing resolve; later ones return false and change
## no work, quality, stress or streak. A caller that passes NO_CROSSING is never
## gated.
func attempt(position: float, crossing_index: int = NO_CROSSING) -> bool:
	if not _is_active:
		push_warning("%s: no active session" % WARNING_PREFIX)
		return false
	if position < BAR_MIN or position > BAR_MAX:
		push_warning("%s: indicator position must be within [0, 1], got %s" % [WARNING_PREFIX, position])
		return false
	if _modifiers.ignores_zone_penalties and crossing_index != NO_CROSSING:
		if crossing_index == _buff_crossing:
			return false
		_buff_crossing = crossing_index

	var bounds: Vector2 = get_zone_bounds()
	var hit: bool = position >= bounds.x and position <= bounds.y
	var work_added: float = 0.0

	if hit:
		work_added = _award_work()
		_register_hit()
		_ramp_up()
		_move_zone()
		_place_decoy(false)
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
	var requested: float = float(_config["hit_work_units"]) * _tool_factor * _team_factor \
		* _work_multiplier() * _modifiers.work_multiplier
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


## Back to the values of the first attempt of a contract. start() calls it when
## the contract changes, so leaving and returning to the same contract keeps the
## ramp the whole contract. Misses and streak awards never call it.
func _reset_ramp() -> void:
	_zone_ratio = maxf(float(_config["zone_ratio"]), float(_config["min_zone_ratio"]))
	_crossing_seconds = float(_config["base_crossing_seconds"])


## One hit: the bar sweeps faster and the zone narrows, both clamped by the
## injected floors. The ramp is session state, never presentation state. A contract
## listed in `flat_contract_ids` (the introduction) never ramps.
func _ramp_up() -> void:
	if _config.get("flat_contract_ids", []).has(_contract_id):
		return
	_crossing_seconds = maxf(
		float(_config["min_crossing_seconds"]),
		_crossing_seconds * float(_config["speed_factor"])
	)
	_zone_ratio = maxf(
		float(_config["min_zone_ratio"]),
		_zone_ratio * float(_config["zone_shrink_factor"])
	)


## After a hit the zone jumps to a random center at least `zone_jump_distance`
## from the previous one (19_state_modifiers.md, section 4). When the bar has no
## such center, the farthest end wins. A config without the key keeps the zone.
func _move_zone() -> void:
	if not _config.has("zone_jump_distance") or _modifiers.ignores_zone_penalties:
		return
	var half: float = get_effective_zone_ratio() * 0.5
	var previous: float = get_zone_center()
	var next: float = _pick_center(half, previous, float(_config["zone_jump_distance"]))
	if is_nan(next):
		var low: float = half
		var high: float = BAR_MAX - half
		next = low if previous - low >= high - previous else high
	_zone_center = next


## Places the psychosis decoy, or removes it outside psychosis. With
## [param keep_valid], a decoy that still fits beside the zone stays put.
func _place_decoy(keep_valid: bool) -> void:
	if not _modifiers.has_decoy_zone:
		_decoy_center = NAN
		return
	if keep_valid and _decoy_fits():
		return
	var width: float = get_effective_zone_ratio()
	_decoy_center = _pick_center(width * 0.5, get_zone_center(), width)


func _decoy_fits() -> bool:
	if is_nan(_decoy_center):
		return false
	var width: float = get_effective_zone_ratio()
	var half: float = width * 0.5
	return _decoy_center >= half and _decoy_center <= BAR_MAX - half \
		and absf(_decoy_center - get_zone_center()) >= width


## Uniform random center for a zone of half width [param half] that stays inside
## the bar and at least [param gap] away from [param avoid]. NAN when none exists.
func _pick_center(half: float, avoid: float, gap: float) -> float:
	var low: float = half
	var high: float = BAR_MAX - half
	var left_end: float = minf(avoid - gap, high)
	var right_start: float = maxf(avoid + gap, low)
	var left: float = maxf(0.0, left_end - low)
	var right: float = maxf(0.0, high - right_start)
	if left + right <= 0.0:
		return NAN
	var pick: float = _rng.randf() * (left + right)
	return low + pick if pick < left else right_start + (pick - left)


func _apply_miss() -> void:
	_contract.apply_quality_delta(float(_config["miss_quality_delta"]))
	if _vitals != null and _vitals.has_method(&"adjust_bar_value"):
		_vitals.adjust_bar_value(STRESS_BAR_ID, float(_config["miss_stress_delta"]))


func _finish(reason: StringName) -> void:
	_is_active = false
	_streak = 0
	session_finished.emit(reason)


func _has_contract_api(contract: Object) -> bool:
	for method: StringName in CONTRACT_METHODS:
		if not contract.has_method(method):
			return false
	return true


func _validate_config() -> bool:
	if not _config.has_all([
		"zone_ratio", "min_zone_ratio", "hit_work_units", "tool_factors",
		"team_factors", "miss_quality_delta", "miss_stress_delta",
		"base_crossing_seconds", "speed_factor", "min_crossing_seconds",
		"zone_shrink_factor",
	]):
		push_warning("%s: config is missing required keys" % WARNING_PREFIX)
		return false
	if float(_config["zone_ratio"]) <= 0.0 or float(_config["zone_ratio"]) > 1.0:
		push_warning("%s: zone_ratio must be within (0, 1]" % WARNING_PREFIX)
		return false
	if float(_config["min_zone_ratio"]) <= 0.0 or float(_config["min_zone_ratio"]) > 1.0:
		push_warning("%s: min_zone_ratio must be within (0, 1]" % WARNING_PREFIX)
		return false
	if float(_config["base_crossing_seconds"]) <= 0.0:
		push_warning("%s: base_crossing_seconds must be positive" % WARNING_PREFIX)
		return false
	if float(_config["speed_factor"]) <= 0.0 or float(_config["speed_factor"]) > 1.0:
		push_warning("%s: speed_factor must be within (0, 1]" % WARNING_PREFIX)
		return false
	if float(_config["min_crossing_seconds"]) <= 0.0:
		push_warning("%s: min_crossing_seconds must be positive" % WARNING_PREFIX)
		return false
	if float(_config["min_crossing_seconds"]) > float(_config["base_crossing_seconds"]):
		push_warning("%s: min_crossing_seconds cannot exceed base_crossing_seconds" % WARNING_PREFIX)
		return false
	if float(_config["zone_shrink_factor"]) <= 0.0 or float(_config["zone_shrink_factor"]) > 1.0:
		push_warning("%s: zone_shrink_factor must be within (0, 1]" % WARNING_PREFIX)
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
	if _config.has("zone_factors"):
		if not (_config["zone_factors"] is Dictionary):
			push_warning("%s: zone_factors must be a dictionary" % WARNING_PREFIX)
			return false
		for factor: Variant in _config["zone_factors"].values():
			if float(factor) <= 0.0:
				push_warning("%s: every zone factor must be positive" % WARNING_PREFIX)
				return false
	if _config.has("flat_contract_ids") and not (_config["flat_contract_ids"] is Array):
		push_warning("%s: flat_contract_ids must be an array" % WARNING_PREFIX)
		return false
	if _config.has("zone_jump_distance") \
			and (float(_config["zone_jump_distance"]) < 0.0 or float(_config["zone_jump_distance"]) >= 1.0):
		push_warning("%s: zone_jump_distance must be within [0, 1)" % WARNING_PREFIX)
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
