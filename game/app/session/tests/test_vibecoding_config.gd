extends SceneTree
## The shipped vibecoding difficulty curve (BAL-D2, T-405): the ramp floors, the
## wellbeing penalty on top of them, and the flat introduction contract.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_vibecoding_config.gd

const SessionContentScript := preload("res://game/app/session/session_content.gd")
const INTRO_ID := &"intro_dashboard_chispazo"
const OTHER_ID := &"freelancer_01_pedidos_contradictorios"
const SEED := 4052

var _failures := 0


class StubContract extends RefCounted:
	var done := 0.0

	func get_remaining_work() -> float:
		return 100000.0 - done

	func add_work(units: float) -> float:
		done += units
		return units

	func apply_quality_delta(_delta: float) -> bool:
		return true

	func is_ready() -> bool:
		return false


func _initialize() -> void:
	var content: RefCounted = SessionContentScript.new()
	var config: Dictionary = content.vibecoding_config()
	_check(is_equal_approx(float(config["min_crossing_seconds"]), 0.9), "the sweep ramp floors at 0.9 s")
	_check(is_equal_approx(float(config["min_zone_ratio"]), 0.12), "the zone ramp floors at 12 % of the bar")
	_check(config["flat_contract_ids"] == [INTRO_ID], "only the introduction contract is flat")

	_test_tunables_come_from_the_resource(content)

	var intro := _session(config, INTRO_ID)
	var other := _session(config, OTHER_ID)
	var base_sweep: float = intro.get_crossing_seconds()
	var base_zone: float = intro.get_effective_zone_ratio()
	for hit: int in range(60):
		_hit(intro)
		_hit(other)
	_check(is_equal_approx(intro.get_crossing_seconds(), base_sweep), "the introduction keeps its base sweep after 60 hits")
	_check(is_equal_approx(intro.get_effective_zone_ratio(), base_zone), "the introduction keeps its base zone after 60 hits")
	_check(is_equal_approx(other.get_crossing_seconds(), 0.9), "another contract reaches the 0.9 s floor")
	_check(is_equal_approx(other.get_effective_zone_ratio(), 0.12), "another contract reaches the 12 % floor")

	var calm: float = other.get_effective_zone_ratio()
	other.set_state_modifiers(StateModifiers.evaluate({&"dopamine": 0.5, &"stress": 0.95, &"sleep": 0.0, &"rumination": 0.0}, false, false))
	_check(is_equal_approx(other.get_effective_zone_ratio(), calm * 0.70), "at the floor, stress 0.95 gives a zone 0.70 x narrower")
	other.set_state_modifiers(StateModifiers.evaluate({&"dopamine": 0.5, &"stress": 0.95, &"sleep": 0.95, &"rumination": 0.0}, false, false))
	_check(other.get_effective_zone_ratio() >= 0.05, "the worst bars keep at least 5 % of the bar")

	if _failures == 0:
		print("PASS test_vibecoding_config")
	quit(0 if _failures == 0 else 1)


## ECO-018 / T-539: editing vibecoding_config.tres changes the session config with no code edit,
## and session_content.gd keeps no literal of those tunables.
func _test_tunables_come_from_the_resource(content: RefCounted) -> void:
	var resource := load(SessionContentScript.VIBECODING_PATH) as VibecodingConfigData
	var shipped_floor: float = resource.min_crossing_seconds
	var shipped_miss: float = resource.miss_quality_delta
	resource.min_crossing_seconds = 0.5
	resource.miss_quality_delta = -2.0
	var changed: Dictionary = content.vibecoding_config()
	_check(is_equal_approx(float(changed["min_crossing_seconds"]), 0.5), "a changed sweep floor reaches the config")
	_check(is_equal_approx(float(changed["miss_quality_delta"]), -2.0), "a changed miss penalty reaches the config")
	resource.min_crossing_seconds = shipped_floor
	resource.miss_quality_delta = shipped_miss

	var source: String = FileAccess.get_file_as_string("res://game/app/session/session_content.gd")
	var literal: RegEx = RegEx.create_from_string('"(zone_ratio|min_zone_ratio|base_crossing_seconds|speed_factor|min_crossing_seconds|zone_shrink_factor|hit_work_units|zone_jump_distance|miss_quality_delta|miss_stress_delta)":\\s*-?[0-9]')
	_check(literal.search(source) == null, "session_content.gd keeps no vibecoding tunable literal")


func _session(config: Dictionary, contract_id: StringName) -> VibecodingSession:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var session := VibecodingSession.new(config, null, null, rng)
	var tool: StringName = config["tool_factors"].keys()[0]
	session.start(contract_id, &"station", StubContract.new(), tool, config["team_factors"].keys()[0])
	return session


func _hit(session: VibecodingSession) -> void:
	session.attempt(session.get_zone_center())


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_vibecoding_config: %s" % message)
