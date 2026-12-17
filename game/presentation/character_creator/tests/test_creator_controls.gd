extends SceneTree
## The creator's gamepad button opens «Controles»: the options' remapping list in a
## glass panel. It shows the bindings it receives, relays a new binding and the reset
## as the creator's own intents, and Escape or the close button closes it without
## leaving the creator.
## godot --headless --path . -s res://game/presentation/character_creator/tests/test_creator_controls.gd

const CREATOR := preload("res://game/presentation/character_creator/character_creator.tscn")
const InputBindings := preload("res://game/core/settings/input_bindings.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var creator: Control = CREATOR.instantiate()
	root.add_child(creator)
	await process_frame
	var bindings := InputBindings.new()
	creator.set_input_bindings(InputBindings.get_labels(), bindings.get_bindings())

	var button: Button = creator.find_child("ControlsButton", true, false)
	var panel: Control = creator.get_controls_panel()
	_check(button != null and panel != null, "the creator has a controls button and its panel")
	_check(not creator.is_controls_open() and not panel.visible, "the panel starts closed")

	button.pressed.emit()
	await process_frame
	_check(creator.is_controls_open() and panel.visible, "the gamepad button opens the controls")
	var remap: Control = panel.get_remap()
	_check(remap.get_rows().get_child_count() > 0, "the panel lists the remappable actions")
	var first: Array = InputBindings.get_labels()[0]
	_check(not remap.get_binding_text(first[0], &"keyboard").is_empty(), "it shows the current keyboard binding")

	var asked: Array = []
	var resets: Array = [0]
	creator.input_binding_change_requested.connect(func(action: StringName, event: InputEvent) -> void: asked.append([action, event]))
	creator.input_bindings_reset_requested.connect(func() -> void: resets[0] += 1)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	remap.binding_change_requested.emit(first[0], key)
	_check(asked.size() == 1 and asked[0][0] == first[0] and asked[0][1] == key, "a new binding reaches the creator's intent")
	remap.reset_requested.emit()
	_check(resets[0] == 1, "the reset reaches the creator's intent")

	var left: Array = [0]
	creator.back_requested.connect(func() -> void: left[0] += 1)
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	root.push_input(cancel)
	await process_frame
	_check(not creator.is_controls_open() and left[0] == 0, "Escape closes the controls and stays in the creator")

	creator.open_controls()
	var close: Button = panel.find_child("CloseButton", true, false)
	close.pressed.emit()
	_check(not creator.is_controls_open(), "the close button closes the controls")

	creator.set_reduce_motion(true)
	_check(panel.reduce_motion, "reduce motion reaches the controls panel")

	creator.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_creator_controls")
	quit(0)
