extends SceneTree
## The new-game creator asks before the home button leaves it (the run's
## character is lost); the wardrobe and the step back from the hair do not ask.
## godot --headless --path . -s res://game/presentation/character_creator/tests/test_creator_exit_confirm.gd

const CREATOR := preload("res://game/presentation/character_creator/character_creator.tscn")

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
	var left := [0]
	creator.back_requested.connect(func() -> void: left[0] += 1)
	await process_frame

	# Without the question (the wardrobe): home leaves at once.
	creator.get_node("%BackButton").pressed.emit()
	_check(left[0] == 1, "without the question home leaves at once")

	creator.set_confirm_exit(true)
	var panel: Control = creator.get_exit_confirm()
	_check(panel != null and not panel.visible, "the question waits hidden")

	creator.set_step(1, false)
	creator.get_node("%BackButton").pressed.emit()
	_check(creator.get_step() == 0 and left[0] == 1, "back from the hair returns to the name, without asking")

	creator.get_node("%BackButton").pressed.emit()
	_check(left[0] == 1 and panel.visible, "home asks before leaving")
	_check(String(panel.get_text()).contains("personaje"), "the question says what is lost: %s" % panel.get_text())
	panel.get_node("%CancelButton").pressed.emit()
	_check(left[0] == 1 and not panel.visible, "Cancelar stays in the creator")

	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	creator._unhandled_input(cancel)
	_check(left[0] == 1 and panel.visible, "Escape asks too")
	panel.get_node("%AcceptButton").pressed.emit()
	_check(left[0] == 2 and not panel.visible, "accepting leaves once")

	creator.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_creator_exit_confirm")
	quit(0)
