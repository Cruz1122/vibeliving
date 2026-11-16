extends SceneTree
## Headless integration test for R1 HUD mounting and Vitals-to-HUD contract binding (#45).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_hud_vitals_composition.gd

const MAIN_SCENE_PATH: String = "res://game/app/main.tscn"
const PRESENTATION_MOUNT_PATH: NodePath = ^"PresentationMount"

const METHOD_MOUNT_HUD: StringName = &"mount_hud"
const METHOD_BIND_VITALS_TO_HUD: StringName = &"bind_vitals_to_hud"
const METHOD_UNBIND_VITALS_FROM_HUD: StringName = &"unbind_vitals_from_hud"

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_SLEEP: StringName = &"sleep"
const BAR_STRESS: StringName = &"stress"
const BAR_RUMINATION: StringName = &"rumination"

const MIN_BAR_VALUE: float = 0.0
const MAX_BAR_VALUE: float = 1.0
const MISSING_BAR_SENTINEL: float = -1.0
const EPSILON: float = 0.0001

const INITIAL_DOPAMINE: float = 0.75
const INITIAL_SLEEP: float = 0.60
const INITIAL_STRESS: float = 0.25
const INITIAL_RUMINATION: float = 0.10

const CRITICAL_STRESS_VALUE: float = 1.0
const RECOVERED_STRESS_VALUE: float = 0.40
const OVERFLOW_TEST_VALUE: float = 1.5
const UNDERFLOW_TEST_VALUE: float = -0.2
const POST_UNBIND_SLEEP_VALUE: float = 0.90
const POST_FREE_SLEEP_VALUE: float = 0.50

const FAKE_VITALS_NODE_NAME: String = "FakeVitals"
const FAKE_HUD_NODE_NAME: String = "FakeHud"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1


class FakeVitals extends Node:
	signal bar_changed(bar_id: StringName, new_value: float)

	var _bars: Dictionary = {
		BAR_DOPAMINE: INITIAL_DOPAMINE,
		BAR_SLEEP: INITIAL_SLEEP,
		BAR_STRESS: INITIAL_STRESS,
		BAR_RUMINATION: INITIAL_RUMINATION,
	}

	func get_bar_value(bar_id: StringName) -> float:
		return float(_bars.get(bar_id, MIN_BAR_VALUE))

	func get_vital(bar_id: StringName) -> float:
		return get_bar_value(bar_id)

	func emit_bar_update(bar_id: StringName, new_value: float) -> void:
		_bars[bar_id] = new_value
		bar_changed.emit(bar_id, new_value)


class FakeHud extends Control:
	var bar_values: Dictionary = {}
	var stress_critical_red_tint: bool = false
	var update_call_count: int = 0

	func set_bar_value(bar_id: StringName, value: float) -> void:
		bar_values[bar_id] = value
		update_call_count += 1
		if bar_id == BAR_STRESS:
			stress_critical_red_tint = is_equal_approx(value, CRITICAL_STRESS_VALUE)


var _failures: Array[String] = []


func _init() -> void:
	_run_all()
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error("FAIL: " + failure)
		print("INTEGRATION TEST FAILED (%d failure(s))." % _failures.size())
		quit(EXIT_FAILURE_CODE)
		return

	print("OK: HUD PresentationMount composition and Vitals contract wiring verified.")
	quit(EXIT_SUCCESS_CODE)


func _run_all() -> void:
	var packed_main: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_assert_true(packed_main != null, "main.tscn must load as a PackedScene.")
	if packed_main == null:
		return

	var app_root: Node = packed_main.instantiate()
	root.add_child(app_root)

	_assert_true(
		app_root.has_method(METHOD_MOUNT_HUD) and app_root.has_method(METHOD_BIND_VITALS_TO_HUD),
		"AppRoot must expose mount_hud and bind_vitals_to_hud."
	)

	var fake_vitals: FakeVitals = FakeVitals.new()
	fake_vitals.name = FAKE_VITALS_NODE_NAME
	app_root.add_child(fake_vitals)

	var fake_hud: FakeHud = FakeHud.new()
	fake_hud.name = FAKE_HUD_NODE_NAME

	# 1. Mount FakeHud inside AppRoot/PresentationMount.
	var mounted: Node = app_root.call(METHOD_MOUNT_HUD, fake_hud)
	var presentation_mount: Node = app_root.get_node_or_null(PRESENTATION_MOUNT_PATH)
	_assert_true(mounted == fake_hud, "mount_hud must return the mounted HUD node.")
	_assert_true(
		presentation_mount != null and fake_hud.get_parent() == presentation_mount,
		"FakeHud must be mounted as a direct child of AppRoot/PresentationMount."
	)

	# 2. Bind FakeVitals to FakeHud and verify initial synchronization of all 4 canonical bars.
	var bound_ok: bool = bool(app_root.call(METHOD_BIND_VITALS_TO_HUD, fake_vitals, fake_hud))
	_assert_true(bound_ok, "bind_vitals_to_hud must succeed for compliant contract doubles.")
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_DOPAMINE, MISSING_BAR_SENTINEL)),
		INITIAL_DOPAMINE,
		"Initial dopamine must sync to initial provider value."
	)
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_SLEEP, MISSING_BAR_SENTINEL)),
		INITIAL_SLEEP,
		"Initial sleep must sync to initial provider value."
	)
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_STRESS, MISSING_BAR_SENTINEL)),
		INITIAL_STRESS,
		"Initial stress must sync to initial provider value."
	)
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_RUMINATION, MISSING_BAR_SENTINEL)),
		INITIAL_RUMINATION,
		"Initial rumination must sync to initial provider value."
	)
	_assert_true(not fake_hud.stress_critical_red_tint, "Stress red-tint must be inactive below critical threshold.")

	# 3. Emit bar_changed(&"stress", 1.0) and verify reactive update + critical state, then lower it.
	fake_vitals.emit_bar_update(BAR_STRESS, CRITICAL_STRESS_VALUE)
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_STRESS, MISSING_BAR_SENTINEL)),
		CRITICAL_STRESS_VALUE,
		"Stress must update to critical value on bar_changed."
	)
	_assert_true(fake_hud.stress_critical_red_tint, "Stress red-tint must activate at critical threshold.")

	fake_vitals.emit_bar_update(BAR_STRESS, RECOVERED_STRESS_VALUE)
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_STRESS, MISSING_BAR_SENTINEL)),
		RECOVERED_STRESS_VALUE,
		"Stress must lower to recovered value on subsequent bar_changed."
	)
	_assert_true(not fake_hud.stress_critical_red_tint, "Stress red-tint must deactivate when stress drops below critical threshold.")

	# 4. Out-of-range values are safely clamped to [MIN_BAR_VALUE, MAX_BAR_VALUE].
	fake_vitals.emit_bar_update(BAR_DOPAMINE, OVERFLOW_TEST_VALUE)
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_DOPAMINE, MISSING_BAR_SENTINEL)),
		MAX_BAR_VALUE,
		"Values above MAX_BAR_VALUE must be clamped to MAX_BAR_VALUE."
	)

	fake_vitals.emit_bar_update(BAR_RUMINATION, UNDERFLOW_TEST_VALUE)
	_assert_float_eq(
		float(fake_hud.bar_values.get(BAR_RUMINATION, MISSING_BAR_SENTINEL)),
		MIN_BAR_VALUE,
		"Values below MIN_BAR_VALUE must be clamped to MIN_BAR_VALUE."
	)

	# 5. Unbinding and freeing nodes leaves no orphan signal errors or further updates.
	var count_before_unbind: int = fake_hud.update_call_count
	app_root.call(METHOD_UNBIND_VITALS_FROM_HUD)
	fake_vitals.emit_bar_update(BAR_SLEEP, POST_UNBIND_SLEEP_VALUE)
	_assert_true(
		fake_hud.update_call_count == count_before_unbind,
		"Emitting bar_changed after unbind_vitals_from_hud must not invoke FakeHud.set_bar_value."
	)

	# Re-bind and verify freeing FakeHud before emitting does not error.
	var rebound_ok: bool = bool(app_root.call(METHOD_BIND_VITALS_TO_HUD, fake_vitals, fake_hud))
	_assert_true(rebound_ok, "Re-binding FakeVitals to FakeHud must succeed.")
	fake_hud.free()
	fake_vitals.emit_bar_update(BAR_SLEEP, POST_FREE_SLEEP_VALUE)

	fake_vitals.free()
	app_root.free()


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _assert_float_eq(actual: float, expected: float, message: String) -> void:
	if absf(actual - expected) > EPSILON:
		_failures.append("%s (expected %.4f, got %.4f)" % [message, expected, actual])
