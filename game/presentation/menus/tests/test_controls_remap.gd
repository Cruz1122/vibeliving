extends SceneTree
## Headless test for the remapping list of Opciones > Controles (7/12): rows show the
## keyboard and gamepad bindings with PlayStation names, a binding listens for the
## next input of its column, Esc cancels, and the choice leaves as an intent.

const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const Remap = preload("res://game/presentation/menus/scripts/controls_remap.gd")

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	var options: Control = load(OPTIONS_PATH).instantiate()
	root.add_child(options)
	await process_frame
	var jump_pad := InputEventJoypadButton.new()
	jump_pad.button_index = JOY_BUTTON_A
	var jump_key := InputEventKey.new()
	jump_key.physical_keycode = KEY_SPACE
	var use_pad := InputEventJoypadMotion.new()
	use_pad.axis = JOY_AXIS_TRIGGER_RIGHT
	use_pad.axis_value = 1.0
	options.set_input_bindings([[&"jump", "Saltar"], [&"use_item", "Usar objeto"]], {
		&"jump": {&"keyboard": jump_key, &"pad": jump_pad},
		&"use_item": {&"keyboard": null, &"pad": use_pad},
	})
	options.open_page(&"controls")
	await process_frame
	var remap: Control = options.get_controls_remap()
	_check(remap.get_binding_text(&"jump", &"pad") == "✕", "jump shows ✕ (%s)" % remap.get_binding_text(&"jump", &"pad"))
	_check(remap.get_binding_text(&"jump", &"keyboard") == "Space", "jump shows Space (%s)" % remap.get_binding_text(&"jump", &"keyboard"))
	_check(remap.get_binding_text(&"use_item", &"pad") == "R2", "use shows R2")
	_check(remap.get_binding_text(&"use_item", &"keyboard") == "—", "an empty binding shows a dash")

	var requests: Array = []
	options.input_binding_change_requested.connect(func(action: StringName, event: InputEvent) -> void: requests.append([action, event]))
	remap.listen(&"jump", &"pad")
	_check(remap.is_listening() and remap.get_binding_text(&"jump", &"pad") == "Pulsa un botón…", "the pad column listens")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	root.push_input(key)
	_check(requests.is_empty() and remap.is_listening(), "a key does not fit the pad column")
	var circle := InputEventJoypadButton.new()
	circle.button_index = JOY_BUTTON_B
	circle.pressed = true
	root.push_input(circle)
	_check(requests.size() == 1 and requests[0][0] == &"jump" and requests[0][1] is InputEventJoypadButton \
			and requests[0][1].button_index == JOY_BUTTON_B, "○ is sent for jump")
	_check(not remap.is_listening(), "listening ends after a choice")

	remap.listen(&"use_item", &"keyboard")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	_check(not remap.is_listening() and requests.size() == 1, "Esc cancels without a request")
	_check(options.current_page() == &"controls", "Esc while listening does not leave the page")

	remap.listen(&"use_item", &"keyboard")
	key.physical_keycode = KEY_G
	root.push_input(key)
	_check(requests.size() == 2 and requests[1][1] is InputEventKey and requests[1][1].physical_keycode == KEY_G, "G is sent for use")

	var resets: Array = []
	options.input_bindings_reset_requested.connect(func() -> void: resets.append(true))
	(options.get_node("%ResetControls") as Button).pressed.emit()
	_check(options.get_node("%ResetControls") != null and not options.get_node("%ControlsScroll").is_ancestor_of(options.get_node("%ResetControls")), "the reset stays pinned while the table scrolls")
	_check(resets.size() == 1, "Restablecer asks for the defaults")

	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -1.0
	_check(Remap.describe(stick) == "Stick izq. ↑", "stick names")
	options.free()
	if _failures == 0:
		print("PASS test_controls_remap")
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % label)
