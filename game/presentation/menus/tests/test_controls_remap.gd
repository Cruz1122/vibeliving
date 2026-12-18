extends SceneTree
## Headless test for the remapping list of Opciones > Controles (7/12): rows show the
## keyboard and gamepad bindings with the glyphs of the controller family in use (Xbox when
## none is connected), a binding listens for the next input of its column, Esc, pad ○/B and a
## click elsewhere cancel, conflicts are only reported between actions that share a context
## and can be swapped, and the choice leaves as an intent.

const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const Remap = preload("res://game/presentation/menus/scripts/controls_remap.gd")

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	var options: Control = load(OPTIONS_PATH).instantiate()
	root.add_child(options)
	await process_frame
	Remap.forced_pad_family = &"playstation"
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
	var square := InputEventJoypadButton.new()
	square.button_index = JOY_BUTTON_X
	square.pressed = true
	root.push_input(square)
	_check(requests.size() == 1 and requests[0][0] == &"jump" and requests[0][1] is InputEventJoypadButton \
			and requests[0][1].button_index == JOY_BUTTON_X, "□ is sent for jump")
	_check(not remap.is_listening(), "listening ends after a choice")

	# T-329 (A31-008): the pad's ○ / B cancels, and so does a click outside the button.
	remap.listen(&"jump", &"pad")
	var circle := InputEventJoypadButton.new()
	circle.button_index = JOY_BUTTON_B
	circle.pressed = true
	root.push_input(circle)
	_check(not remap.is_listening() and requests.size() == 1, "pad B cancels listening without binding it")
	remap.listen(&"jump", &"keyboard")
	root.push_input(circle)
	_check(not remap.is_listening() and requests.size() == 1, "pad B also cancels the keyboard column")
	remap.listen(&"jump", &"keyboard")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(-500, -500)
	root.push_input(click)
	_check(not remap.is_listening() and requests.size() == 1, "a click outside the button cancels without binding the click")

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

	_test_glyph_families()
	await _test_conflicts_and_swap(options, remap)

	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -1.0
	_check(Remap.describe(stick) == "Stick izq. ↑", "stick names")
	options.free()
	Remap.forced_pad_family = &""
	if _failures == 0:
		print("PASS test_controls_remap")
	quit(1 if _failures > 0 else 0)


## T-329 (A31-009): glyphs follow the controller family; Xbox is the fallback.
func _test_glyph_families() -> void:
	var south := InputEventJoypadButton.new()
	south.button_index = JOY_BUTTON_A
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	Remap.forced_pad_family = &"xbox"
	_check(Remap.describe(south) == "A" and Remap.describe(trigger) == "RT", "Xbox glyphs: A and RT")
	Remap.forced_pad_family = &"playstation"
	_check(Remap.describe(south) == "✕" and Remap.describe(trigger) == "R2", "PlayStation glyphs: ✕ and R2")
	Remap.forced_pad_family = &"nintendo"
	_check(Remap.describe(south) == "B" and Remap.describe(trigger) == "ZR", "Nintendo glyphs: B and ZR")
	Remap.forced_pad_family = &""
	_check(Remap.family_of("PS5 Controller") == &"playstation" and Remap.family_of("DualSense Wireless Controller") == &"playstation", "Sony names pick PlayStation")
	_check(Remap.family_of("Nintendo Switch Pro Controller") == &"nintendo", "Nintendo names pick Nintendo")
	_check(Remap.family_of("Xbox 360 Controller") == &"xbox" and Remap.family_of("Generic USB Gamepad") == &"xbox" and Remap.family_of("") == &"xbox",
		"Xbox and unknown names fall back to Xbox")
	_check(Remap.pad_family() == &"xbox" or not Input.get_connected_joypads().is_empty(), "no pad connected means Xbox")
	Remap.forced_pad_family = &"playstation"


## T-329 (A31-010): a shared key is reported unless the two actions never share a context,
## and the new binding's owner can swap with the action that had it.
func _test_conflicts_and_swap(options: Control, remap: Control) -> void:
	var key_q := InputEventKey.new()
	key_q.physical_keycode = KEY_Q
	var key_f := InputEventKey.new()
	key_f.physical_keycode = KEY_F
	var key_e := InputEventKey.new()
	key_e.physical_keycode = KEY_E
	var labels: Array = [[&"interact", "Interactuar"], [&"use_item", "Usar objeto"], [&"assign", "Asignar empleado"], [&"jump", "Saltar"]]
	options.set_input_bindings(labels, {
		&"interact": {&"keyboard": key_e, &"pad": null},
		&"use_item": {&"keyboard": key_f, &"pad": null},
		&"assign": {&"keyboard": key_f, &"pad": null},
		&"jump": {&"keyboard": key_q, &"pad": null},
	})
	await process_frame
	# A warning left over from an earlier choice (the hidden-action one) may still show;
	# this pair must not be what it lists.
	_check(not remap.get_warning_text().contains("Usar objeto y Asignar empleado"), "use_item and assign share F without a warning (%s)" % remap.get_warning_text())
	var swap: Button = remap.get_node("SwapBinding")
	_check(not swap.visible, "no swap offer without a conflict")
	var changes: Array = []
	options.input_binding_change_requested.connect(func(action: StringName, event: InputEvent) -> void: changes.append([action, event]))
	remap.listen(&"jump", &"keyboard")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	root.push_input(press)
	_check(changes.size() == 1 and changes[0][0] == &"jump", "binding E to jump is sent")
	options.set_input_bindings(labels, {
		&"interact": {&"keyboard": key_e, &"pad": null},
		&"use_item": {&"keyboard": key_f, &"pad": null},
		&"assign": {&"keyboard": key_f, &"pad": null},
		&"jump": {&"keyboard": key_e, &"pad": null},
	})
	await process_frame
	_check(remap.get_node("ConflictWarning").visible, "E on jump and interact is reported")
	_check(swap.visible, "the swap is offered when a conflict is created")
	swap.pressed.emit()
	_check(changes.size() == 2 and changes[1][0] == &"interact" and changes[1][1].physical_keycode == KEY_Q,
		"swapping gives interact the key jump had (Q)")
	_check(not swap.visible, "the offer is used up")

	# A key that a game action outside the table already uses (the hotbar) is reported too.
	remap.listen(&"jump", &"keyboard")
	var one := InputEventKey.new()
	one.physical_keycode = KEY_1
	one.pressed = true
	root.push_input(one)
	_check(remap.get_node("ConflictWarning").visible and remap.get_warning_text().contains("Casilla 1"),
		"binding 1 to jump warns about the hotbar slot (%s)" % remap.get_warning_text())
	remap.listen(&"jump", &"keyboard")
	_check(not remap.get_node("ConflictWarning").visible or not remap.get_warning_text().contains("Casilla 1"), "listening again clears that warning")
	remap.listen(&"jump", &"keyboard")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % label)
