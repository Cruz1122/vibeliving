extends SceneTree
## Headless integration test for R1 HUD mounting and vitals-to-HUD wiring (#45).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_hud_vitals_composition.gd

const MAIN_SCENE_PATH: String = "res://game/app/app_root.tscn"
const PRESENTATION_MOUNT_PATH: NodePath = ^"PresentationMount"

const BAR_DOPAMINE: StringName = &"dopamine"
const BAR_SLEEP: StringName = &"sleep"
const BAR_STRESS: StringName = &"stress"
const BAR_RUMINATION: StringName = &"rumination"
const BAR_IDS: Array[StringName] = [BAR_DOPAMINE, BAR_SLEEP, BAR_STRESS, BAR_RUMINATION]

const ATTRIBUTE_STAMINA: StringName = &"stamina"
const CATEGORY_BAR: StringName = &"bar"
const CATEGORY_ATTRIBUTE: StringName = &"attribute"
const CATEGORY_VICE: StringName = &"vice"
const TEST_VICE_ID: StringName = &"test_vice"
const EMPTY_NAME: StringName = &""
const UNUSED_VALUE: float = -1.0

const MISSING_BAR_SENTINEL: float = -1.0
const EPSILON: float = 0.0001


## Provider that only speaks the two-argument signal still used by stubs.
class LegacyVitals extends Node:
	signal bar_changed(bar_id: StringName, new_value: float)

	var _bars: Dictionary[StringName, float] = {
		BAR_DOPAMINE: 0.75,
		BAR_SLEEP: 0.60,
		BAR_STRESS: 0.25,
		BAR_RUMINATION: 0.10,
	}

	func get_bar_value(bar_id: StringName) -> float:
		return _bars.get(bar_id, 0.0)

	func emit_bar_update(bar_id: StringName, new_value: float) -> void:
		_bars[bar_id] = new_value
		bar_changed.emit(bar_id, new_value)


## Provider with a reduced capacity, which the real module cannot produce until
## the vice catalog exists.
class CappedVitals extends RefCounted:
	signal value_changed(
		category: StringName,
		id: StringName,
		new_value: float,
		affected_bar_id: StringName,
		affected_bar_value: float,
		affected_bar_capacity: float
	)

	var value: float = 0.5
	var capacity: float = 0.6

	func get_bar_value(_bar_id: StringName) -> float:
		return value

	func get_bar_capacity(_bar_id: StringName) -> float:
		return capacity


## HUD double that also accepts the capacity proposed in `gameplay_vitals.md`.
class RecordingHud extends Control:
	var bar_values: Dictionary[StringName, float] = {}
	var bar_capacities: Dictionary[StringName, float] = {}
	var call_count: int = 0

	func set_bar_value(bar_id: StringName, value: float) -> void:
		bar_values[bar_id] = value
		call_count += 1

	func set_bar_capacity(bar_id: StringName, capacity: float) -> void:
		bar_capacities[bar_id] = capacity
		call_count += 1


var _failures: int = 0


func _initialize() -> void:
	await _test_main_scene_feeds_real_hud_from_real_vitals()
	_test_capacity_and_attribute_routing()
	_test_legacy_signal_fallback_and_teardown()
	if _failures == 0:
		print("PASS test_hud_vitals_composition")
	quit(1 if _failures > 0 else 0)


func _test_main_scene_feeds_real_hud_from_real_vitals() -> void:
	var app_root: AppRoot = _make_app_root()
	if app_root == null:
		return
	await process_frame

	var mount: Node = app_root.get_node_or_null(PRESENTATION_MOUNT_PATH)
	var huds: Array[Node] = []
	if mount != null:
		for child: Node in mount.get_children():
			if child.has_method(&"set_bar_value"):
				huds.append(child)
	_check(huds.size() == 1, "app_root.tscn mounts exactly one HUD under PresentationMount")
	var vitals: VitalsState = app_root.get_player_vitals()
	_check(vitals != null, "app_root.tscn owns a VitalsState for the player")
	if huds.size() != 1 or vitals == null:
		app_root.free()
		return
	var hud: Node = huds[0]

	var expected: Dictionary[StringName, float] = {
		BAR_DOPAMINE: 0.42,
		BAR_SLEEP: 0.15,
		BAR_STRESS: 0.30,
		BAR_RUMINATION: 0.80,
	}
	for bar_id: StringName in BAR_IDS:
		vitals.set_bar_value(bar_id, expected[bar_id])
	for bar_id: StringName in BAR_IDS:
		_check_float(hud.get_bar_value(bar_id), expected[bar_id], "HUD shows the vitals value of %s" % bar_id)

	vitals.adjust_bar_value(BAR_SLEEP, 0.25)
	_check_float(hud.get_bar_value(BAR_SLEEP), 0.40, "HUD follows adjust_bar_value")

	_check(not hud.is_stress_tint_active(), "no red tint below 100% stress")
	vitals.set_bar_value(BAR_STRESS, 1.0)
	_check(hud.is_stress_tint_active(), "red tint when the vitals stress reaches 100%")
	vitals.set_bar_value(BAR_STRESS, 0.40)
	_check(not hud.is_stress_tint_active(), "red tint removed when the vitals stress drops")

	vitals.set_attribute_value(ATTRIBUTE_STAMINA, 0.90)
	_check_float(hud.get_bar_value(BAR_DOPAMINE), 0.42, "an attribute change leaves the bars untouched")
	await process_frame

	# Binding another worker pushes its snapshot and releases the previous one.
	var other_vitals: VitalsState = VitalsState.new()
	other_vitals.set_bar_value(BAR_DOPAMINE, 0.90)
	other_vitals.set_bar_value(BAR_RUMINATION, 0.05)
	_check(app_root.bind_vitals_to_hud(other_vitals, hud), "a second VitalsState binds to the HUD")
	_check_float(hud.get_bar_value(BAR_DOPAMINE), 0.90, "initial sync pushes the new dopamine")
	_check_float(hud.get_bar_value(BAR_RUMINATION), 0.05, "initial sync pushes the new rumination")
	_check_float(hud.get_bar_value(BAR_STRESS), 0.0, "initial sync pushes the new stress")
	vitals.set_bar_value(BAR_DOPAMINE, 0.10)
	_check_float(hud.get_bar_value(BAR_DOPAMINE), 0.90, "the previous VitalsState no longer drives the HUD")

	app_root.unbind_vitals_from_hud()
	other_vitals.set_bar_value(BAR_DOPAMINE, 0.20)
	_check_float(hud.get_bar_value(BAR_DOPAMINE), 0.90, "no update reaches the HUD after unbind")

	app_root.free()
	# Must not error: the freed composition root left no connection behind.
	vitals.set_bar_value(BAR_SLEEP, 0.70)


func _test_capacity_and_attribute_routing() -> void:
	var app_root: AppRoot = _make_app_root()
	if app_root == null:
		return
	var vitals: CappedVitals = CappedVitals.new()
	var hud: RecordingHud = RecordingHud.new()

	_check(app_root.mount_hud(hud) == hud, "mount_hud returns the mounted node")
	_check(hud.get_parent() == app_root.get_node_or_null(PRESENTATION_MOUNT_PATH), "mount_hud parents the HUD to PresentationMount")
	_check(app_root.bind_vitals_to_hud(vitals, hud), "a value_changed provider binds")
	_check_float(_recorded(hud.bar_capacities, BAR_DOPAMINE), 0.6, "initial sync forwards the capacity")
	_check_float(_recorded(hud.bar_values, BAR_DOPAMINE), 0.5, "initial sync forwards the value")

	vitals.value_changed.emit(CATEGORY_VICE, TEST_VICE_ID, 2.0, BAR_DOPAMINE, 0.4, 0.4)
	_check_float(_recorded(hud.bar_capacities, BAR_DOPAMINE), 0.4, "a vice event updates the affected bar capacity")
	_check_float(_recorded(hud.bar_values, BAR_DOPAMINE), 0.4, "a vice event updates the affected bar value")

	vitals.value_changed.emit(CATEGORY_BAR, BAR_SLEEP, 0.9, BAR_SLEEP, 0.9, 0.3)
	_check_float(_recorded(hud.bar_values, BAR_SLEEP), 0.3, "a value above the capacity is clamped to it")

	var calls_before: int = hud.call_count
	vitals.value_changed.emit(CATEGORY_ATTRIBUTE, ATTRIBUTE_STAMINA, 0.9, EMPTY_NAME, UNUSED_VALUE, UNUSED_VALUE)
	_check(hud.call_count == calls_before, "an attribute event does not call the HUD")

	app_root.free()


func _test_legacy_signal_fallback_and_teardown() -> void:
	var app_root: AppRoot = _make_app_root()
	if app_root == null:
		return
	var vitals: LegacyVitals = LegacyVitals.new()
	app_root.add_child(vitals)
	var hud: RecordingHud = RecordingHud.new()
	app_root.mount_hud(hud)

	_check(app_root.bind_vitals_to_hud(vitals, hud), "a bar_changed provider binds")
	_check_float(_recorded(hud.bar_values, BAR_DOPAMINE), 0.75, "initial dopamine synced")
	_check_float(_recorded(hud.bar_values, BAR_SLEEP), 0.60, "initial sleep synced")
	_check_float(_recorded(hud.bar_values, BAR_STRESS), 0.25, "initial stress synced")
	_check_float(_recorded(hud.bar_values, BAR_RUMINATION), 0.10, "initial rumination synced")
	_check(hud.bar_capacities.is_empty(), "no capacity is sent for a provider that reports none")

	vitals.emit_bar_update(BAR_STRESS, 1.0)
	_check_float(_recorded(hud.bar_values, BAR_STRESS), 1.0, "bar_changed reaches the HUD")
	vitals.emit_bar_update(BAR_DOPAMINE, 1.5)
	_check_float(_recorded(hud.bar_values, BAR_DOPAMINE), 1.0, "a value above 1.0 is clamped")
	vitals.emit_bar_update(BAR_RUMINATION, -0.2)
	_check_float(_recorded(hud.bar_values, BAR_RUMINATION), 0.0, "a value below 0.0 is clamped")

	var calls_before: int = hud.call_count
	app_root.unbind_vitals_from_hud()
	vitals.emit_bar_update(BAR_SLEEP, 0.90)
	_check(hud.call_count == calls_before, "no update reaches the HUD after unbind")

	_check(app_root.bind_vitals_to_hud(vitals, hud), "the provider binds again after unbind")
	hud.free()
	# Must not error: the binding drops itself once its HUD is gone.
	vitals.emit_bar_update(BAR_SLEEP, 0.50)

	app_root.free()


func _make_app_root() -> AppRoot:
	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	var app_root: AppRoot = packed.instantiate() as AppRoot if packed != null else null
	_check(app_root != null, "app_root.tscn instantiates an AppRoot")
	if app_root != null:
		root.add_child(app_root)
	return app_root


func _recorded(values: Dictionary[StringName, float], bar_id: StringName) -> float:
	return values.get(bar_id, MISSING_BAR_SENTINEL)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL: %s" % message)


func _check_float(actual: float, expected: float, message: String) -> void:
	_check(absf(actual - expected) <= EPSILON, "%s (expected %.4f, got %.4f)" % [message, expected, actual])
