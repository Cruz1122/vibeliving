extends SceneTree
## The dialogue panel freezes game time while it is open.
##
##   godot --headless --path . -s res://tests/integration/test_npc_dialogue_clock.gd

const MAIN := preload("res://game/app/app_root.tscn")

var _failures: int = 0
var _save_path := "user://npc_dialogue_clock_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app: AppRoot = MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	await process_frame

	var flow := app.get_node("SessionFlow")
	var ui: CanvasLayer = app.presentation_mount
	var title: Control = ui.get_node("TitleMenu") as Control
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic") as Control
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame

	var target := Node.new()
	target.name = "DialogueTarget"
	target.set_meta(&"character_id", &"vendor_d2")
	root.add_child(target)

	var before := _clock_reading(flow)
	flow._open_npc_talk(target)
	await process_frame
	_check(flow._npc_talk.visible, "the talk panel opens on a target with character_id")
	_check(is_zero_approx(flow.session.clock.time_scale), "the clock scale is zero while talking")
	await create_timer(0.6).timeout
	_check(_clock_reading(flow) == before, "the clock does not advance during the conversation")

	flow._npc_talk.dismiss()
	await process_frame
	_check(not flow._npc_talk.visible, "the panel closes")
	_check(is_equal_approx(flow.session.clock.time_scale, 1.0), "the clock scale is restored after talking")

	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR * 0.5)
	_check(_clock_reading(flow) != before, "the clock advances again after the conversation")

	target.free()
	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_npc_dialogue_clock: the conversation freezes and restores the clock")
		quit(0)
		return
	printerr("FAIL test_npc_dialogue_clock: %d check(s) failed" % _failures)
	quit(1)


func _clock_reading(flow: Node) -> Array[int]:
	return [flow.session.clock.get_day(), flow.session.clock.get_hour(), flow.session.clock.get_minute()]


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
