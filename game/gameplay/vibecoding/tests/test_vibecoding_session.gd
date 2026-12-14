extends SceneTree
## Headless unit test for the vibecoding session module (#117).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/vibecoding/tests/test_vibecoding_session.gd

const VibecodingSessionScript: GDScript = preload("res://game/gameplay/vibecoding/vibecoding_session.gd")
const StateModifiersScript: GDScript = preload("res://game/gameplay/wellbeing/state_modifiers.gd")

const TOOL_CONTINGENCY: StringName = &"contingency"
const TOOL_I: StringName = &"i"
const TOOL_IV: StringName = &"iv"
const TOOL_UNKNOWN: StringName = &"vi"
const STATION: StringName = &"station_desk"
const CONTRACT_ID: StringName = &"contract_intro"
const CONTRACT_OTHER: StringName = &"contract_other"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1
const JUMP: float = 0.25
const SEED: int = 1907
## Bars that trigger no state row.
const CALM_BARS: Dictionary = {&"dopamine": 0.5, &"stress": 0.0, &"sleep": 0.0, &"rumination": 0.0}


## Minimal stand-in for the contract state owned by #116.
class StubContract extends RefCounted:
	var work_required: float
	var work_done: float = 0.0
	var quality: float = 80.0
	var ready: bool = false
	var add_calls: int = 0

	func _init(required_work: float) -> void:
		work_required = required_work

	func get_remaining_work() -> float:
		return maxf(work_required - work_done, 0.0)

	func add_work(units: float) -> float:
		add_calls += 1
		var applied: float = minf(units, get_remaining_work())
		work_done += applied
		if get_remaining_work() <= 0.0:
			ready = true
		return applied

	func apply_quality_delta(delta: float) -> void:
		quality += delta

	func is_ready() -> bool:
		return ready


## Stand-in for the vitals state owned by #35.
class StubVitals extends RefCounted:
	var stress_deltas: Array[float] = []
	var dopamine_deltas: Array[float] = []

	func adjust_bar_value(bar_id: StringName, delta: float) -> bool:
		if bar_id == &"stress":
			stress_deltas.append(delta)
			return true
		if bar_id == &"dopamine":
			dopamine_deltas.append(delta)
			return true
		return false


## Stand-in for the protagonist attributes owned by #161.
class StubAttributes extends RefCounted:
	var multiplier: float = 1.0

	func _init(work_multiplier: float) -> void:
		multiplier = work_multiplier

	func get_work_multiplier() -> float:
		return multiplier


## Contract double missing the required API.
class IncompleteContract extends RefCounted:
	func get_remaining_work() -> float:
		return 10.0


var _failures: int = 0
var _attempts: Array = []
var _finished: Array[StringName] = []
var _streak_events: Array = []
var _vitals: StubVitals


func _initialize() -> void:
	_test_config_validation()
	_test_start_rules()
	_test_hit_adds_work_with_injected_factors()
	_test_hit_capped_at_remaining_work()
	_test_hit_does_not_change_quality()
	_test_miss_applies_penalties()
	_test_completion_closes_session()
	_test_leaving_preserves_state()
	_test_multiple_attempts_in_one_crossing()
	_test_buff_resolves_one_hit_per_crossing()
	_test_zone_bounds_and_edges()
	_test_state_modifiers_shape_the_zone()
	_test_state_modifiers_scale_work_once()
	_test_buff_slows_the_sweep()
	_test_buff_keeps_the_zone_inside_the_bar()
	_test_first_zone_is_centred()
	_test_hits_move_the_zone()
	_test_miss_does_not_move_the_zone()
	_test_zone_jump_falls_back_to_the_far_end()
	_test_seeded_rng_repeats_the_zone_path()
	_test_psychosis_decoy_zone()
	_test_decoy_needs_room()
	_test_invalid_attempts()
	_test_miss_without_vitals()
	_test_streak_awards_dopamine_at_threshold()
	_test_miss_resets_streak()
	_test_leaving_resets_streak()
	_test_streak_award_repeats()
	_test_attributes_scale_hit_work()
	_test_streak_is_disabled_by_default()
	_test_hits_speed_up_the_sweep_with_clamp()
	_test_hits_shrink_the_zone_with_clamp()
	_test_miss_keeps_the_ramp()
	_test_streak_award_keeps_the_ramp()
	_test_ramp_persists_for_the_contract()
	_test_base_zone_below_floor_never_widens()
	_test_wellbeing_applies_after_the_ramp_floor()
	_test_zone_never_drops_below_five_percent()
	_test_flat_contract_keeps_the_base_ramp()
	_test_higher_tools_widen_the_zone()
	_test_tower_hit_adds_twice_laptop_work()

	if _failures == 0:
		print("PASS test_vibecoding_session")
	else:
		printerr("FAIL test_vibecoding_session: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _config() -> Dictionary:
	return {
		"zone_ratio": 0.2,
		"min_zone_ratio": 0.08,
		"base_crossing_seconds": 2.0,
		"speed_factor": 0.9,
		"min_crossing_seconds": 0.7,
		"zone_shrink_factor": 0.85,
		"hit_work_units": 1.0,
		"tool_factors": {
			&"contingency": 0.5,
			&"i": 1.0,
			&"ii": 1.5,
			&"iii": 2.5,
			&"iv": 5.0,
		},
		"team_factors": {1: 1.0, 2: 1.25, 3: 1.5, 4: 2.0},
		"miss_quality_delta": -0.5,
		"miss_stress_delta": 0.02,
	}


func _new_session(
	overrides: Dictionary = {},
	with_vitals: bool = true,
	attributes: Object = null,
	rng: RandomNumberGenerator = null
) -> VibecodingSession:
	var config: Dictionary = _config()
	for key: Variant in overrides:
		config[key] = overrides[key]
	_attempts.clear()
	_finished.clear()
	_streak_events.clear()
	_vitals = StubVitals.new()
	var vitals: Object = _vitals if with_vitals else null
	var session: VibecodingSession = VibecodingSessionScript.new(config, vitals, attributes, rng)
	session.attempt_resolved.connect(_on_attempt)
	session.session_finished.connect(_on_finished)
	session.streak_reached.connect(_on_streak_reached)
	return session


## Builds the session config with the #161 streak rules enabled.
func _streak_config() -> Dictionary:
	return {
		"streak_threshold": 3,
		"streak_dopamine_bonus": 5.0,
	}


func _on_streak_reached(streak: int, dopamine_added: float) -> void:
	_streak_events.append([streak, dopamine_added])


func _on_attempt(hit: bool, work_added: float) -> void:
	_attempts.append([hit, work_added])


func _on_finished(reason: StringName) -> void:
	_finished.append(reason)


func _test_config_validation() -> void:
	_check(not VibecodingSessionScript.new({}).is_configured(), "an empty config is rejected")
	_check(
		VibecodingSessionScript.new(_config()).is_configured(),
		"the reference config is accepted"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("zone_ratio", 0.0)).is_configured(),
		"a zero zone ratio is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("min_zone_ratio", 0.0)).is_configured(),
		"a zero minimum zone ratio is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("base_crossing_seconds", 0.0)).is_configured(),
		"a zero base crossing time is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("speed_factor", 0.0)).is_configured(),
		"a zero speed factor is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("speed_factor", 1.5)).is_configured(),
		"a speed factor above one is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("min_crossing_seconds", 0.0)).is_configured(),
		"a zero minimum crossing time is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("min_crossing_seconds", 3.0)).is_configured(),
		"a minimum crossing time above the base is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("zone_shrink_factor", 0.0)).is_configured(),
		"a zero zone shrink factor is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("zone_shrink_factor", 1.5)).is_configured(),
		"a zone shrink factor above one is rejected"
	)
	for key: String in ["base_crossing_seconds", "speed_factor", "min_crossing_seconds", "zone_shrink_factor"]:
		_check(
			not VibecodingSessionScript.new(_config_without(key)).is_configured(),
			"a config without %s is rejected" % key
		)
	_check(
		not VibecodingSessionScript.new(_config_with("hit_work_units", 0.0)).is_configured(),
		"zero work per hit is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("miss_quality_delta", 0.5)).is_configured(),
		"a positive miss quality delta is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("miss_stress_delta", -0.02)).is_configured(),
		"a negative miss stress delta is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("tool_factors", {})).is_configured(),
		"an empty tool factor table is rejected"
	)
	_check(
		VibecodingSessionScript.new(_config_with("zone_jump_distance", JUMP)).is_configured(),
		"a zone jump distance inside the bar is accepted"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("zone_jump_distance", -0.1)).is_configured(),
		"a negative zone jump distance is rejected"
	)
	_check(
		not VibecodingSessionScript.new(_config_with("zone_jump_distance", 1.0)).is_configured(),
		"a zone jump distance of the whole bar is rejected"
	)


func _config_with(key: String, value: Variant) -> Dictionary:
	var config: Dictionary = _config()
	config[key] = value
	return config


func _config_without(key: String) -> Dictionary:
	var config: Dictionary = _config()
	config.erase(key)
	return config


func _test_start_rules() -> void:
	var session: VibecodingSession = _new_session()
	var contract: StubContract = StubContract.new(10.0)

	_check(session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1), "a valid start opens the session")
	_check(session.is_active(), "the session reports itself active")
	_check(session.get_contract_id() == CONTRACT_ID, "the contract id is kept")
	_check(session.get_station_id() == STATION, "the station id is kept")
	_check(not session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1), "a second start is rejected")
	_check(
		not _new_session().start(CONTRACT_ID, STATION, null, TOOL_I, 1),
		"a null contract is rejected"
	)
	_check(
		not _new_session().start(CONTRACT_ID, STATION, IncompleteContract.new(), TOOL_I, 1),
		"a contract without the required API is rejected"
	)
	_check(
		not _new_session().start(CONTRACT_ID, STATION, StubContract.new(0.0), TOOL_I, 1),
		"a contract with no work left is rejected"
	)
	_check(
		not _new_session().start(CONTRACT_ID, STATION, contract, TOOL_UNKNOWN, 1),
		"an unknown tool level is rejected"
	)
	_check(
		not _new_session().start(CONTRACT_ID, STATION, contract, TOOL_I, 9),
		"an unknown team level is rejected"
	)
	_check(
		not VibecodingSessionScript.new({}).start(CONTRACT_ID, STATION, contract, TOOL_I, 1),
		"a session with an invalid config cannot start"
	)


func _test_hit_adds_work_with_injected_factors() -> void:
	var basic: StubContract = StubContract.new(100.0)
	var basic_session: VibecodingSession = _new_session()
	basic_session.start(CONTRACT_ID, STATION, basic, TOOL_I, 1)
	_check(basic_session.attempt(0.5), "an attempt at the centre is accepted")
	_check(_attempts == [[true, 1.0]], "tool I with team 1 adds one work unit")
	_check(is_equal_approx(basic.work_done, 1.0), "the contract received the work")

	var high: StubContract = StubContract.new(100.0)
	var high_session: VibecodingSession = _new_session()
	high_session.start(CONTRACT_ID, STATION, high, TOOL_IV, 4)
	high_session.attempt(0.5)
	_check(_attempts == [[true, 10.0]], "tool IV with team 4 adds ten units")
	_check(is_equal_approx(high.work_done, 10.0), "the high-level work reaches the contract")

	var weak: StubContract = StubContract.new(100.0)
	var weak_session: VibecodingSession = _new_session()
	weak_session.start(CONTRACT_ID, STATION, weak, TOOL_CONTINGENCY, 1)
	weak_session.attempt(0.5)
	_check(_attempts == [[true, 0.5]], "contingency tool halves the hit")

	var data: StubContract = StubContract.new(100.0)
	var data_session: VibecodingSession = _new_session({
		"tool_factors": {&"i": 3.0},
		"team_factors": {1: 3.0},
	})
	data_session.start(CONTRACT_ID, STATION, data, TOOL_I, 1)
	data_session.attempt(0.5)
	_check(_attempts == [[true, 9.0]], "factors are read from the injected data, not the code")


func _test_hit_capped_at_remaining_work() -> void:
	var contract: StubContract = StubContract.new(0.25)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_IV, 4)

	_check(session.attempt(0.5), "the finishing attempt is accepted")
	_check(_attempts == [[true, 0.25]], "work is capped at what the contract still needs")
	_check(is_equal_approx(contract.work_done, 0.25), "the contract never exceeds its required work")
	_check(contract.is_ready(), "the contract becomes ready")
	_check(_finished == [VibecodingSessionScript.REASON_COMPLETED], "completion closes the session")


func _test_hit_does_not_change_quality() -> void:
	var contract: StubContract = StubContract.new(10.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.attempt(0.45)

	_check(is_equal_approx(contract.quality, 80.0), "a hit leaves the contract quality untouched")
	_check(_vitals.stress_deltas.is_empty(), "a hit does not change stress")


func _test_miss_applies_penalties() -> void:
	var contract: StubContract = StubContract.new(10.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(session.attempt(0.0), "an attempt outside the zone is accepted")
	_check(_attempts == [[false, 0.0]], "a miss adds no work")
	_check(is_equal_approx(contract.work_done, 0.0), "the contract receives nothing on a miss")
	_check(contract.add_calls == 0, "add_work is never called on a miss")
	_check(is_equal_approx(contract.quality, 79.5), "a miss lowers the contract quality")
	_check(_vitals.stress_deltas == [0.02], "a miss raises stress through the injected vitals")


func _test_completion_closes_session() -> void:
	var contract: StubContract = StubContract.new(2.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(session.attempt(0.5), "the first hit is accepted")
	_check(session.is_active(), "the session stays open while work remains")
	_check(_finished.is_empty(), "no finish signal while work remains")

	_check(session.attempt(0.5, 1), "the second hit is accepted")
	_check(_attempts.size() == 2, "both hits were reported")
	_check(contract.is_ready(), "the contract is ready after the last work unit")
	_check(_finished == [VibecodingSessionScript.REASON_COMPLETED], "the session finishes as completed")
	_check(not session.is_active(), "the session is closed after completion")

	_check(not session.attempt(0.5, 2), "attempts after completion are rejected")
	_check(_attempts.size() == 2, "rejected attempts emit nothing")


func _test_leaving_preserves_state() -> void:
	var contract: StubContract = StubContract.new(10.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.attempt(0.5)

	_check(session.finish(), "leaving an active session is accepted")
	_check(_finished == [VibecodingSessionScript.REASON_LEFT], "leaving reports the left reason")
	_check(not session.is_active(), "the session is closed after leaving")
	_check(is_equal_approx(contract.work_done, 1.0), "leaving keeps the work already done")
	_check(is_equal_approx(contract.quality, 80.0), "leaving does not change the quality")
	_check(_vitals.stress_deltas.is_empty(), "leaving does not change stress")
	_check(not session.finish(), "leaving twice is rejected")


func _test_multiple_attempts_in_one_crossing() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(session.attempt(0.5, 1), "the first attempt of a crossing resolves")
	_check(session.attempt(0.5, 1), "a second Enter in the same crossing resolves")
	_check(session.attempt(0.5, 1), "a third Enter in the same crossing also resolves")
	_check(_attempts.size() == 3, "every Enter of the crossing is reported")
	_check(is_equal_approx(contract.work_done, 3.0), "each Enter of the crossing adds work")
	_check(session.get_streak() == 3, "every hit of the crossing grows the streak")

	_check(session.attempt(0.0, 1), "a miss in the same crossing resolves too")
	_check(_attempts.size() == 4 and _attempts[3][0] == false, "the miss is reported")
	_check(is_equal_approx(contract.quality, 79.5), "the miss applies its penalty once")

	var legacy: StubContract = StubContract.new(100.0)
	var legacy_session: VibecodingSession = _new_session()
	legacy_session.start(CONTRACT_ID, STATION, legacy, TOOL_I, 1)
	_check(legacy_session.attempt(0.5), "an attempt without a crossing id resolves")
	_check(legacy_session.attempt(0.5), "a second attempt without a crossing id also resolves")
	_check(_attempts.size() == 2, "callers without a sweep id are not limited either")


func _test_zone_bounds_and_edges() -> void:
	var contract: StubContract = StubContract.new(100.0)
	# A flat ramp keeps the width fixed, so this test stays about the edges.
	var session: VibecodingSession = _new_session({"speed_factor": 1.0, "zone_shrink_factor": 1.0})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(session.get_zone_bounds() == Vector2(0.4, 0.6), "the default zone is centred and 20% wide")
	_check(session.attempt(0.4, 1), "the lower edge is a hit")
	_check(session.attempt(0.6, 2), "the upper edge is a hit")
	_check(session.attempt(0.39, 3) == true and _attempts[2][0] == false, "below the edge is a miss")
	_check(session.attempt(0.61, 4) == true and _attempts[3][0] == false, "above the edge is a miss")

	_check(session.set_zone_center(0.05), "a zone centre near the start is accepted")
	_check(is_equal_approx(session.get_zone_center(), 0.1), "the centre moves inward so the zone fits")
	var bounds: Vector2 = session.get_zone_bounds()
	_check(is_zero_approx(bounds.x) and is_equal_approx(bounds.y, 0.2), "the zone keeps its width at the bar start")
	_check(session.attempt(0.0, 5), "position 0 is a hit at the start edge")
	_check(not session.set_zone_center(-0.1), "a negative zone centre is rejected")
	_check(not session.set_zone_center(1.1), "a zone centre beyond the bar is rejected")


func _test_state_modifiers_shape_the_zone() -> void:
	var session: VibecodingSession = _new_session()

	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2), "no state keeps the full zone")
	_check(session.set_state_modifiers(_state({&"stress": 0.69})), "a snapshot is accepted")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2), "stress below 70 does not shrink the zone")
	session.set_state_modifiers(_state({&"stress": 0.70}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.17), "stress 70 shrinks the zone by 0.85")
	session.set_state_modifiers(_state({&"stress": 0.90}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.14), "stress 90 shrinks the zone by 0.7, applied once")
	session.set_state_modifiers(_state({&"stress": 0.90, &"sleep": 0.90}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2 * 0.7 * 0.85), "stress and sleep multiply")

	var floored: VibecodingSession = _new_session({"zone_ratio": 0.05})
	floored.set_state_modifiers(_state({&"stress": 0.95}))
	# BAL-D2 supersedes the old 8 % floor on the product: the ramp holds 8 %, stress narrows it.
	_check(is_equal_approx(floored.get_effective_zone_ratio(), 0.08 * 0.70), "a base zone below the ramp floor starts at the floor and stress narrows it")

	_check(not session.set_state_modifiers(null), "a null snapshot is rejected")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2 * 0.7 * 0.85), "a rejected snapshot keeps the previous one")


func _test_state_modifiers_scale_work_once() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({}, true, StubAttributes.new(1.5))
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.set_state_modifiers(_state({&"dopamine": 0.80}, true))
	_check(_hit(session), "a hit with high dopamine during the buff resolves")
	_check(
		is_equal_approx(contract.work_done, 1.5 * 1.2 * 2.0),
		"attributes, dopamine and buff multiply once each"
	)


## BAL-D1 / T-401: while the elucubración buff makes the whole bar valid, extra
## presses in the same crossing are ignored; outside the buff nothing is gated.
func _test_buff_resolves_one_hit_per_crossing() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({"speed_factor": 1.0, "zone_shrink_factor": 1.0})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.set_state_modifiers(_state({}, true))
	var stress_before: int = _vitals.stress_deltas.size()

	_check(session.attempt(0.2, 4), "the first press of a crossing resolves in the buff")
	var work_after_first: float = contract.work_done
	_check(work_after_first > 0.0, "the first press adds work")
	_check(not session.attempt(0.3, 4), "a second press in the same crossing is ignored in the buff")
	_check(not session.attempt(0.4, 4), "a third press in the same crossing is ignored in the buff")
	_check(_attempts.size() == 1, "an ignored press reports no attempt")
	_check(is_equal_approx(contract.work_done, work_after_first), "an ignored press adds no work")
	_check(is_equal_approx(contract.quality, 80.0), "an ignored press changes no quality")
	_check(_vitals.stress_deltas.size() == stress_before, "an ignored press adds no stress")
	_check(session.get_streak() == 1, "an ignored press does not grow the streak")
	_check(session.is_active(), "ignored presses keep the session active")

	_check(session.attempt(0.2, 5), "the next crossing resolves again in the buff")
	_check(session.attempt(0.2, 6) and _attempts.size() == 3, "every new crossing gets its one hit")
	_check(session.attempt(0.5) and session.attempt(0.5), "a press without a crossing id is never gated")

	session.set_state_modifiers(_state({}))
	_check(session.attempt(0.5, 6) and session.attempt(0.5, 6), "without the buff the same crossing resolves every press")

	session.set_state_modifiers(_state({}, true))
	_check(session.attempt(0.5, 6), "a new buff starts with an open gate even in the last crossing")
	_check(not session.attempt(0.5, 6), "the new buff gates that crossing from then on")
	session.finish()
	_check(session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1), "the session restarts")
	_check(session.attempt(0.5, 6), "a restarted session forgets the gated crossing")


func _test_buff_slows_the_sweep() -> void:
	var session: VibecodingSession = _new_session()
	session.set_state_modifiers(_state({}, true))
	_check(is_equal_approx(session.get_crossing_seconds(), 2.6), "the buff makes a 2 s sweep last 2.6 s")
	session.set_state_modifiers(_state({}))
	_check(is_equal_approx(session.get_crossing_seconds(), 2.0), "the sweep returns when the buff ends")


func _test_buff_keeps_the_zone_inside_the_bar() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({"speed_factor": 1.0, "zone_shrink_factor": 1.0})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.set_zone_center(0.9)
	session.set_state_modifiers(_state({&"stress": 0.95, &"sleep": 0.95}, true))
	_check(is_equal_approx(session.get_effective_zone_ratio(), 1.0), "the buff fills the bar despite stress and sleep")
	_check(is_equal_approx(session.get_zone_center(), 0.5), "the buff zone stays in the middle")
	var bounds: Vector2 = session.get_zone_bounds()
	_check(is_equal_approx(bounds.x, 0.0) and is_equal_approx(bounds.y, 1.0), "the buffed zone spans the whole bar")
	_check(session.attempt(0.0) and session.get_streak() == 1, "a press at the very start of the bar is a hit in the buff")
	_check(is_equal_approx(session.get_zone_center(), 0.5), "a hit in the buff keeps the zone in the middle")
	session.set_state_modifiers(_state({}))
	_check(is_equal_approx(session.get_zone_center(), 0.5), "the zone shrinks back around the middle when the buff ends")

	var narrow: VibecodingSession = _new_session({"zone_ratio": 0.08})
	narrow.set_state_modifiers(_state({}, true))
	_check(is_equal_approx(narrow.get_effective_zone_ratio(), 1.0), "a narrow ramp still fills the bar in the buff")


func _test_first_zone_is_centred() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({"zone_jump_distance": JUMP}, true, null, _seeded())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	_check(is_equal_approx(session.get_zone_center(), 0.5), "the first zone of a session is centred")
	_check(_hit(session), "a hit moves the zone")
	_check(not is_equal_approx(session.get_zone_center(), 0.5), "the zone left the centre after the hit")
	session.finish()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	_check(is_equal_approx(session.get_zone_center(), 0.5), "a new session starts centred again")


func _test_hits_move_the_zone() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session({"zone_jump_distance": JUMP}, true, null, _seeded())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	var previous: float = session.get_zone_center()
	var far_enough: bool = true
	var inside: bool = true
	var all_hits: bool = true
	for i in 60:
		all_hits = _hit(session) and _attempts.back()[0] and all_hits
		var bounds: Vector2 = session.get_zone_bounds()
		var center: float = session.get_zone_center()
		far_enough = far_enough and absf(center - previous) >= JUMP - 0.000001
		inside = inside and bounds.x >= 0.0 and bounds.y <= 1.0 \
			and is_equal_approx(bounds.y - bounds.x, session.get_effective_zone_ratio())
		previous = center
	_check(all_hits, "aiming at the moved zone keeps hitting")
	_check(far_enough, "every hit moves the centre at least 0.25 away")
	_check(inside, "every moved zone fits fully inside the bar")


func _test_miss_does_not_move_the_zone() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({"zone_jump_distance": JUMP}, true, null, _seeded())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	_hit(session)
	var center: float = session.get_zone_center()
	_check(session.attempt(_far_from_zone(session)), "a miss resolves")
	_check(_attempts.back()[0] == false, "the far position is a miss")
	_check(is_equal_approx(session.get_zone_center(), center), "a miss does not move the zone")


func _test_zone_jump_falls_back_to_the_far_end() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session(
		{"zone_ratio": 0.8, "zone_shrink_factor": 1.0, "zone_jump_distance": JUMP}, true, null, _seeded()
	)
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	_check(_hit(session), "a hit in a wide zone resolves")
	_check(is_equal_approx(session.get_zone_center(), 0.4), "with no room for 0.25 the zone goes to the farthest end")
	_check(_hit(session), "the next hit resolves")
	_check(is_equal_approx(session.get_zone_center(), 0.6), "the next jump takes the other end")


func _test_seeded_rng_repeats_the_zone_path() -> void:
	var paths: Array = []
	for run in 2:
		var contract: StubContract = StubContract.new(100.0)
		var session: VibecodingSession = _new_session({"zone_jump_distance": JUMP}, true, null, _seeded())
		session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
		var path: Array[float] = []
		for i in 5:
			_hit(session)
			path.append(session.get_zone_center())
		paths.append(path)
	_check(paths[0] == paths[1], "the same seed gives the same zone path")


func _test_psychosis_decoy_zone() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({"zone_jump_distance": JUMP}, true, null, _seeded())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	_check(not session.has_decoy_zone(), "no decoy without psychosis")
	_check(is_nan(session.get_decoy_center()), "no decoy reports a NAN centre")

	var psychosis: StateModifiers = StateModifiersScript.evaluate(
		{&"dopamine": 0.5, &"stress": 0.9, &"sleep": 0.9, &"rumination": 0.0}, false, true
	)
	session.set_state_modifiers(psychosis)
	_check(session.has_decoy_zone(), "psychosis places a decoy zone")
	_check(_decoy_is_valid(session), "the decoy fits in the bar and never overlaps the zone")
	var decoy: float = session.get_decoy_center()
	session.set_state_modifiers(psychosis)
	_check(is_equal_approx(session.get_decoy_center(), decoy), "a fresh snapshot keeps a decoy that still fits")

	var quality: float = contract.quality
	_check(session.attempt(decoy), "an attempt on the decoy resolves")
	_check(_attempts.back() == [false, 0.0], "the decoy counts as a miss")
	_check(is_equal_approx(contract.quality, quality - 0.5), "the decoy applies the miss penalty")

	_check(_hit(session), "a hit on the real zone resolves")
	_check(session.has_decoy_zone() and _decoy_is_valid(session), "the decoy moves with the zone and stays apart")

	session.set_state_modifiers(_state({}))
	_check(not session.has_decoy_zone(), "the decoy ends with psychosis")


func _test_decoy_needs_room() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({}, true, null, _seeded())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.set_state_modifiers(StateModifiersScript.evaluate(CALM_BARS, true, true))
	_check(is_equal_approx(session.get_effective_zone_ratio(), 1.0), "the buffed zone covers the whole bar")
	_check(not session.has_decoy_zone(), "no decoy while the buff fills the bar")


func _test_invalid_attempts() -> void:
	var inactive: VibecodingSession = _new_session()
	_check(not inactive.attempt(0.5), "an attempt without a session is rejected")
	_check(_attempts.is_empty(), "an inactive session emits nothing")

	var contract: StubContract = StubContract.new(10.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(not session.attempt(1.1), "a position beyond the bar is rejected")
	_check(not session.attempt(-0.1), "a negative position is rejected")
	_check(_attempts.is_empty(), "invalid positions emit nothing")
	_check(is_equal_approx(contract.work_done, 0.0), "invalid positions add no work")
	_check(is_equal_approx(contract.quality, 80.0), "invalid positions apply no penalty")


func _test_miss_without_vitals() -> void:
	var contract: StubContract = StubContract.new(10.0)
	var session: VibecodingSession = _new_session({}, false)
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(session.attempt(0.0), "a miss resolves without a vitals collaborator")
	_check(is_equal_approx(contract.quality, 79.5), "the quality penalty still applies without vitals")


func _test_streak_awards_dopamine_at_threshold() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session(_streak_config())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	session.attempt(0.5)
	_check(session.get_streak() == 1, "one hit starts a streak")
	session.attempt(0.5)
	_check(session.get_streak() == 2, "two hits keep the streak growing")
	_check(_vitals.dopamine_deltas.is_empty(), "no dopamine arrives before the threshold")

	session.attempt(0.5)
	_check(_streak_events == [[3, 5.0]], "the third hit reaches the threshold and reports the streak")
	_check(_vitals.dopamine_deltas == [5.0], "the threshold adds dopamine through the injected vitals")
	_check(session.get_streak() == 0, "the streak restarts after the award")


func _test_miss_resets_streak() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session(_streak_config())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	session.attempt(0.5)
	session.attempt(0.5)
	_check(session.attempt(0.0), "an attempt outside the zone is accepted")
	_check(session.get_streak() == 0, "a miss resets the streak")

	session.attempt(0.5)
	session.attempt(0.5)
	_check(_streak_events.is_empty(), "a reset streak does not reach the threshold")
	_check(_vitals.dopamine_deltas.is_empty(), "a reset streak adds no dopamine")


func _test_leaving_resets_streak() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session(_streak_config())
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.attempt(0.5)
	session.attempt(0.5)

	_check(session.finish(), "leaving the session is accepted")
	_check(session.get_streak() == 0, "leaving with E resets the streak")


func _test_streak_award_repeats() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session({
		"streak_threshold": 2,
		"streak_dopamine_bonus": 4.0,
	})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	for attempt: int in range(4):
		session.attempt(0.5)

	_check(_streak_events == [[2, 4.0], [2, 4.0]], "every full streak reports once")
	_check(_vitals.dopamine_deltas == [4.0, 4.0], "every full streak adds dopamine")


func _test_attributes_scale_hit_work() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var attributes: StubAttributes = StubAttributes.new(1.5)
	var session: VibecodingSession = _new_session({}, true, attributes)
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	session.attempt(0.5)

	_check(_attempts == [[true, 1.5]], "the protagonist work bonus scales the hit")
	_check(is_equal_approx(contract.work_done, 1.5), "the scaled work reaches the contract")


func _test_streak_is_disabled_by_default() -> void:
	var contract: StubContract = StubContract.new(100.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	for attempt: int in range(3):
		session.attempt(0.5)

	_check(session.get_streak() == 3, "hits still count when no threshold is configured")
	_check(_streak_events.is_empty(), "no streak award without a configured threshold")
	_check(_vitals.dopamine_deltas.is_empty(), "no dopamine without a configured threshold")


func _test_hits_speed_up_the_sweep_with_clamp() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(is_equal_approx(session.get_crossing_seconds(), 2.0), "a fresh session sweeps in 2 s")
	_check(session.attempt(0.5), "the first hit resolves")
	_check(is_equal_approx(session.get_crossing_seconds(), 1.8), "a hit applies the speed factor")
	var previous: float = session.get_crossing_seconds()
	for i in 20:
		_check(session.attempt(0.5), "hit %d resolves" % (i + 2))
		var now: float = session.get_crossing_seconds()
		_check(now <= previous, "hit %d never slows the sweep down (%.4f > %.4f)" % [i + 2, now, previous])
		_check(now > 0.0, "hit %d keeps a positive sweep time" % (i + 2))
		previous = now
	_check(is_equal_approx(session.get_crossing_seconds(), 0.7), "the sweep stops at the minimum crossing time")


func _test_hits_shrink_the_zone_with_clamp() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2), "a fresh session keeps the base zone")
	_check(session.attempt(0.5), "the first hit resolves")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.17), "a hit applies the shrink factor")
	_check(session.attempt(0.5), "the second hit resolves")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.1445), "each hit narrows the zone again")
	var previous: float = session.get_effective_zone_ratio()
	for i in 20:
		_check(session.attempt(0.5), "hit %d resolves" % (i + 3))
		var now: float = session.get_effective_zone_ratio()
		_check(now <= previous, "hit %d never widens the zone (%.4f > %.4f)" % [i + 3, now, previous])
		previous = now
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.08), "the zone stops at the minimum zone ratio")
	var bounds: Vector2 = session.get_zone_bounds()
	_check(is_equal_approx(bounds.y - bounds.x, 0.08), "the clamped bounds match the clamped ratio")
	_check(session.attempt(0.46), "the clamped lower edge is still a hit")


func _test_miss_keeps_the_ramp() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	session.attempt(0.5)
	var speed: float = session.get_crossing_seconds()
	var width: float = session.get_effective_zone_ratio()
	_check(session.attempt(0.0), "an attempt outside the zone is accepted")
	_check(session.get_streak() == 0, "the miss resets the streak")
	_check(is_equal_approx(contract.quality, 79.5), "the miss keeps the existing quality penalty")
	_check(_vitals.stress_deltas == [0.02], "the miss keeps the existing stress penalty")
	_check(is_equal_approx(session.get_crossing_seconds(), speed), "the miss does not slow the sweep back down")
	_check(is_equal_approx(session.get_effective_zone_ratio(), width), "the miss does not widen the zone back")
	_check(session.attempt(0.5), "the next hit resolves")
	_check(session.get_crossing_seconds() < speed, "the ramp continues from where the miss left it")
	_check(session.get_effective_zone_ratio() < width, "the zone keeps narrowing after the miss")


func _test_streak_award_keeps_the_ramp() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session({
		"streak_threshold": 2,
		"streak_dopamine_bonus": 4.0,
	})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	session.attempt(0.5)
	session.attempt(0.5)
	_check(session.get_streak() == 0, "the award restarts the streak")
	_check(is_equal_approx(session.get_crossing_seconds(), 1.62), "the award itself does not reset the speed ramp")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.1445), "the award itself does not reset the zone ramp")


func _test_ramp_persists_for_the_contract() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session()
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)

	session.attempt(0.5)
	session.attempt(0.5)
	var speed: float = session.get_crossing_seconds()
	var width: float = session.get_effective_zone_ratio()
	_check(session.finish(), "the session can be left")
	_check(session.get_crossing_seconds() < 2.0 and session.get_effective_zone_ratio() < 0.2, "leaving keeps the ramp state")
	_check(session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1), "the same contract can be reopened")
	_check(is_equal_approx(session.get_crossing_seconds(), speed), "returning to the contract keeps the speed ramp")
	_check(is_equal_approx(session.get_effective_zone_ratio(), width), "returning to the contract keeps the zone ramp")
	_check(session.finish(), "the session can be left again")
	_check(session.start(CONTRACT_OTHER, STATION, contract, TOOL_I, 1), "another contract starts")
	_check(is_equal_approx(session.get_crossing_seconds(), 2.0), "a different contract resets the speed ramp")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2), "a different contract resets the zone ramp")


func _test_base_zone_below_floor_never_widens() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session({"zone_ratio": 0.05})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.08), "a base zone below the floor starts at the floor")
	_check(session.attempt(0.5), "the first hit resolves")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.08), "the first hit never widens the zone")


## BAL-D2: the state modifiers apply after the ramp floor, so stress still bites
## when the ramp is spent. The old rule floored the product and hid the penalty.
func _test_wellbeing_applies_after_the_ramp_floor() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session({"zone_shrink_factor": 0.5})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	for hit: int in range(10):
		_hit(session)
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.08), "the ramp reaches its floor of 8 %")
	var calm_zone: float = session.get_effective_zone_ratio()
	session.set_state_modifiers(_state({&"stress": 0.95}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), calm_zone * 0.70), "at the ramp floor, stress 0.95 gives a zone 0.70 x narrower")
	session.set_state_modifiers(_state({&"stress": 0.70, &"sleep": 0.70}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), calm_zone * 0.85 * 0.90), "stress and sleep stack on top of the floor")
	session.set_state_modifiers(_state({}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), calm_zone), "the zone returns to the floor when the bars calm down")


func _test_zone_never_drops_below_five_percent() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session({"zone_ratio": 0.06, "min_zone_ratio": 0.06})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	session.set_state_modifiers(_state({&"stress": 0.95, &"sleep": 0.95}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.05), "a penalized zone never drops below 5 % of the bar")
	var bounds: Vector2 = session.get_zone_bounds()
	_check(is_equal_approx(bounds.y - bounds.x, 0.05), "the judged zone has the same 5 % width")


## T-405: the introduction contract keeps its base sweep and zone for the whole contract.
func _test_flat_contract_keeps_the_base_ramp() -> void:
	var contract: StubContract = StubContract.new(10000.0)
	var session: VibecodingSession = _new_session({"flat_contract_ids": [CONTRACT_ID]})
	session.start(CONTRACT_ID, STATION, contract, TOOL_I, 1)
	for hit: int in range(10):
		_hit(session)
	_check(is_equal_approx(session.get_crossing_seconds(), 2.0), "the flat contract keeps the base sweep")
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2), "the flat contract keeps the base zone")
	session.set_state_modifiers(_state({&"stress": 0.95}))
	_check(is_equal_approx(session.get_effective_zone_ratio(), 0.2 * 0.70), "the state modifiers still apply to a flat contract")

	var other: VibecodingSession = _new_session({"flat_contract_ids": [CONTRACT_ID]})
	other.start(CONTRACT_OTHER, STATION, StubContract.new(10000.0), TOOL_I, 1)
	for hit: int in range(10):
		_hit(other)
	_check(other.get_crossing_seconds() < 2.0 and other.get_effective_zone_ratio() < 0.2, "any other contract ramps as before")
	_check(not VibecodingSessionScript.new(_config_with("flat_contract_ids", "intro")).is_configured(), "flat_contract_ids must be an array")


## VIB-019 / T-525: a higher tool tier gives an equal or wider zone.
func _test_higher_tools_widen_the_zone() -> void:
	var factors: Dictionary = {&"contingency": 1.0, &"i": 1.0, &"ii": 1.1, &"iii": 1.2, &"iv": 1.3}
	var tiers: Array[StringName] = [&"contingency", &"i", &"ii", &"iii", &"iv"]
	var zones: Array[float] = []
	for tier: StringName in tiers:
		var session: VibecodingSession = _new_session({"zone_factors": factors})
		session.start(CONTRACT_ID, STATION, StubContract.new(10000.0), tier, 1)
		zones.append(session.get_effective_zone_ratio())
	for index: int in range(1, zones.size()):
		_check(zones[index] >= zones[index - 1], "zone of tool %s is not narrower than %s" % [tiers[index], tiers[index - 1]])
	_check(is_equal_approx(zones[1], 0.2) and is_equal_approx(zones[4], 0.2 * 1.3), "tool IV widens the base zone by its factor")

	var ramped: VibecodingSession = _new_session({"zone_factors": factors, "zone_shrink_factor": 0.5})
	ramped.start(CONTRACT_ID, STATION, StubContract.new(10000.0), &"iv", 1)
	for hit: int in range(10):
		_hit(ramped)
	_check(is_equal_approx(ramped.get_effective_zone_ratio(), 0.08 * 1.3), "the factor multiplies the ramped zone, floor included")
	ramped.set_state_modifiers(_state({&"stress": 0.95}))
	_check(is_equal_approx(ramped.get_effective_zone_ratio(), 0.08 * 1.3 * 0.70), "the wellbeing penalty still applies after the tool factor")
	ramped.set_state_modifiers(_state({}, true))
	_check(is_equal_approx(ramped.get_effective_zone_ratio(), 1.0), "the buff still fills the whole bar")

	var wide: VibecodingSession = _new_session({"zone_ratio": 0.9, "zone_factors": {&"iv": 2.0}})
	wide.start(CONTRACT_ID, STATION, StubContract.new(10000.0), &"iv", 1)
	_check(is_equal_approx(wide.get_effective_zone_ratio(), 1.0), "the zone never exceeds the bar")

	var legacy: VibecodingSession = _new_session()
	legacy.start(CONTRACT_ID, STATION, StubContract.new(10000.0), &"iv", 1)
	_check(is_equal_approx(legacy.get_effective_zone_ratio(), 0.2), "a config without zone_factors keeps the zone")
	_check(not VibecodingSessionScript.new(_config_with("zone_factors", {&"i": 0.0})).is_configured(), "a zone factor must be positive")
	_check(not VibecodingSessionScript.new(_config_with("zone_factors", [1.0])).is_configured(), "zone_factors must be a dictionary")


## T-505 / T-406 (VIB-022, OQ-19): using the balance computer tier resources,
## a hit on the high-end tower (tier 4, x2.0) adds 2.0x the basic laptop (tier 1, x1.0).
func _test_tower_hit_adds_twice_laptop_work() -> void:
	var laptop: ComputerTierData = load("res://game/content/balance/computers/computer_tier_1_basic_laptop.tres")
	var desktop: ComputerTierData = load("res://game/content/balance/computers/computer_tier_2_desktop.tres")
	var workstation: ComputerTierData = load("res://game/content/balance/computers/computer_tier_3_workstation.tres")
	var tower: ComputerTierData = load("res://game/content/balance/computers/computer_tier_4_high_end_tower.tres")
	var team_factors := {
		laptop.tier: laptop.equipment_factor,
		desktop.tier: desktop.equipment_factor,
		workstation.tier: workstation.equipment_factor,
		tower.tier: tower.equipment_factor,
	}
	var laptop_contract := StubContract.new(100.0)
	var laptop_session: VibecodingSession = _new_session({"team_factors": team_factors})
	_check(laptop_session.start(CONTRACT_ID, STATION, laptop_contract, TOOL_I, laptop.tier),
		"laptop session starts at tier 1")
	_check(_hit(laptop_session), "laptop hit resolves")

	var tower_contract := StubContract.new(100.0)
	var tower_session: VibecodingSession = _new_session({"team_factors": team_factors})
	_check(tower_session.start(CONTRACT_ID, STATION, tower_contract, TOOL_I, tower.tier),
		"tower session starts at tier 4")
	_check(_hit(tower_session), "tower hit resolves")

	_check(is_equal_approx(tower_contract.work_done, laptop_contract.work_done * 2.0),
		"a hit on the high-end tower adds 2.0x the laptop work")
	_check(is_equal_approx(tower_contract.quality, 80.0),
		"a hit leaves contract quality unchanged regardless of computer tier")


func _hit(session: VibecodingSession) -> bool:
	return session.attempt(session.get_zone_center())


## A position of the bar outside the zone: the end farther from it.
func _far_from_zone(session: VibecodingSession) -> float:
	return 1.0 if session.get_zone_center() < 0.5 else 0.0


func _decoy_is_valid(session: VibecodingSession) -> bool:
	var width: float = session.get_effective_zone_ratio()
	var decoy: float = session.get_decoy_center()
	return decoy >= width * 0.5 and decoy <= 1.0 - width * 0.5 \
		and absf(decoy - session.get_zone_center()) >= width


func _seeded() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	return rng


## A snapshot for calm bars with [param bars] on top.
func _state(bars: Dictionary, buff: bool = false) -> StateModifiers:
	var all: Dictionary = CALM_BARS.duplicate()
	all.merge(bars, true)
	return StateModifiersScript.evaluate(all, buff, false)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
