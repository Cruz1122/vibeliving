extends SceneTree
## Headless test of InputBindings (T-329, T-143, A14-007, A05-011, A31-010): reset brings
## back the project's own bindings even from a second instance, conflicts are looked up over
## every game action and ignore the pairs that never share a context.
##
## Run with:
##   godot --headless --path . -s res://game/core/settings/tests/test_input_bindings.gd

const InputBindingsScript: GDScript = preload("res://game/core/settings/input_bindings.gd")
const CONFIG_PATH := "user://test_input_bindings.cfg"

var _failures := 0


func _initialize() -> void:
	_test_reset_restores_project_defaults()
	_test_reset_after_a_new_instance()
	_test_conflicts()
	_test_pad_defaults()
	_test_context_pairs()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG_PATH))
	if _failures == 0:
		print("PASS test_input_bindings")
	else:
		printerr("FAIL test_input_bindings: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_reset_restores_project_defaults() -> void:
	var bindings = InputBindingsScript.new(CONFIG_PATH)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	_check(bindings.set_binding(&"jump", key), "a keyboard binding is accepted")
	_check(_has_key(&"jump", KEY_K) and not _has_key(&"jump", KEY_SPACE), "the new key replaced Space")
	bindings.reset()
	_check(_matches_project(&"jump"), "reset brings back the project's jump bindings")


## The bug: after returning to the title the session makes a new InputBindings, which used
## to snapshot the player's bindings (already in the InputMap) as the "defaults".
func _test_reset_after_a_new_instance() -> void:
	var first = InputBindingsScript.new(CONFIG_PATH)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_L
	first.set_binding(&"interact", key)
	var second = InputBindingsScript.new(CONFIG_PATH)
	second.reset()
	_check(_matches_project(&"interact"), "a second instance resets to the project default, not to the player's key")
	_check(not _has_key(&"interact", KEY_L), "the player's key is gone after the reset")
	for entry: Array in InputBindingsScript.ACTIONS:
		_check(_matches_project(entry[0]), "%s matches the project after a reset" % entry[0])


func _test_conflicts() -> void:
	var bindings = InputBindingsScript.new(CONFIG_PATH)
	bindings.reset()
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	var found: Array[StringName] = InputBindingsScript.find_conflicts(&"interact", space)
	_check(found.has(&"jump"), "Space is already jump")
	_check(not found.has(&"interact"), "an action never conflicts with itself")
	var unused := InputEventKey.new()
	unused.physical_keycode = KEY_F9
	_check(InputBindingsScript.find_conflicts(&"interact", unused).is_empty(), "an unused key has no conflict")
	# Game actions outside the remappable list count too (the hotbar keys, for instance).
	var one := InputEventKey.new()
	one.physical_keycode = KEY_1
	_check(InputBindingsScript.find_conflicts(&"interact", one).has(&"quick_1"), "a hotbar key conflicts although quick_1 is not in the menu")
	var accept := InputEventKey.new()
	accept.physical_keycode = KEY_ENTER
	_check(not InputBindingsScript.find_conflicts(&"interact", accept).has(&"ui_accept"), "ui_* actions are not game controls")
	var pad_a := InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	_check(InputBindingsScript.find_conflicts(&"interact", pad_a).has(&"jump") and not InputBindingsScript.find_conflicts(&"interact", space).has(&"ui_cancel"),
		"conflicts are looked up per device")


## A31-012 handoff: the actions that had no pad binding have one, and attempt is remappable.
func _test_pad_defaults() -> void:
	for action: StringName in [&"inventory", &"assign", &"rotate_left", &"rotate_right", &"inventory_store", &"attempt"]:
		var has_pad := false
		for event: InputEvent in _project_events(action):
			has_pad = has_pad or event is InputEventJoypadButton
		_check(has_pad, "%s has a default pad binding" % action)
	var labels: Array = []
	for entry: Array in InputBindingsScript.ACTIONS:
		labels.append(entry[0])
	_check(labels.has(&"attempt"), "attempt is remappable from the controls page")
	# Defaults the table lists must not warn about each other (jump and attempt share a pad button).
	var seen := {}
	for entry: Array in InputBindingsScript.ACTIONS:
		for event: InputEvent in _project_events(entry[0]):
			if event is InputEventJoypadButton:
				var key: int = (event as InputEventJoypadButton).button_index
				if seen.has(key):
					_check(InputBindingsScript.are_context_pair(seen[key], entry[0]), "pad button %d is shared by %s and %s without a context pair" % [key, seen[key], entry[0]])
				seen[key] = entry[0]


func _test_context_pairs() -> void:
	_check(InputBindingsScript.are_context_pair(&"use_item", &"assign"), "use_item and assign never share a context")
	_check(InputBindingsScript.are_context_pair(&"rotate_right", &"use_item"), "use_item and rotate_right never share a context")
	_check(not InputBindingsScript.are_context_pair(&"jump", &"interact"), "jump and interact do")
	var bindings = InputBindingsScript.new(CONFIG_PATH)
	bindings.reset()
	var f := InputEventKey.new()
	f.physical_keycode = KEY_F
	_check(not InputBindingsScript.find_conflicts(&"assign", f).has(&"use_item"), "F on assign is not a conflict with use_item")


func _project_events(action: StringName) -> Array:
	var setting: Variant = ProjectSettings.get_setting("input/%s" % action, null)
	return (setting as Dictionary).get("events", []) if setting is Dictionary else []


func _matches_project(action: StringName) -> bool:
	var expected: Array = _project_events(action)
	var actual: Array[InputEvent] = InputMap.action_get_events(action)
	if expected.size() != actual.size():
		return false
	for event: InputEvent in expected:
		var found := false
		for live: InputEvent in actual:
			if live.is_match(event, true) and live.get_class() == event.get_class():
				found = true
		if not found:
			return false
	return true


func _has_key(action: StringName, physical: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == physical:
			return true
	return false


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("  FAIL: %s" % label)
