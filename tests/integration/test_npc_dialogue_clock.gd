extends SceneTree
## NPC dialogue leaves the world clock and real-time well-being effects running.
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

	var vitals: VitalsState = app.get_player_vitals()
	vitals.set_bar_value(&"rumination", 0.99)
	flow._wellbeing.awake_hour(false, false, false)
	_check(flow._wellbeing.is_buff_active(), "the test starts with a running real-time well-being effect")
	var clock_before: float = flow.session.clock.get_hour_float()
	var buff_before: float = flow._wellbeing.get_buff_remaining_seconds()
	flow._open_npc_talk(target)
	await process_frame
	_check(flow._npc_talk.visible, "the talk panel opens on a target with character_id")
	_check(flow.session.clock.time_scale > 0.0, "the clock scale remains positive while talking")
	await create_timer(0.6).timeout
	_check(flow.session.clock.get_hour_float() > clock_before, "the game clock advances during the conversation")
	_check(flow._wellbeing.get_buff_remaining_seconds() < buff_before,
		"the real-time well-being effect counts down during the conversation")

	flow._npc_talk.dismiss()
	await process_frame
	_check(not flow._npc_talk.visible, "the panel closes")
	_check(is_equal_approx(flow.session.clock.time_scale, 1.0), "the clock scale remains normal after talking")

	target.free()
	app.free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_npc_dialogue_clock: the clock and well-being continue during dialogue")
		quit(0)
		return
	printerr("FAIL test_npc_dialogue_clock: %d check(s) failed" % _failures)
	quit(1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
