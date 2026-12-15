extends SceneTree
## SessionFlow's per-frame office work runs only in the world view and only when
## the game minute or the team changes; balance changes relabel the shops once a
## frame (T-216: A01-005, A01-006, A04-006, A01-024).
## Run: godot --headless --path . -s res://game/app/session/tests/test_session_polling.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SAVE_PATH := "user://session_polling_%d.save"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = SAVE_PATH % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node("SessionFlow")

	_check_office_schedule_gates(flow)
	_check_stand_prompt_cache(flow)
	await _check_shop_relabel_coalesces(flow)

	app.free()
	await process_frame
	var save_path: String = SAVE_PATH % OS.get_process_id()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	if _failures == 0:
		print("PASS test_session_polling")
	quit(0 if _failures == 0 else 1)


func _check_office_schedule_gates(flow: Node) -> void:
	flow._set_view(flow.View.WORLD)
	flow.session.clock.set_process(false)
	flow._update_office_schedule()
	var refreshes: int = flow._office_schedule_refreshes
	flow._update_office_schedule()
	flow._update_office_schedule()
	_check(flow._office_schedule_refreshes == refreshes, "the same game minute refreshes the office once")
	_next_minute(flow)
	flow._update_office_schedule()
	_check(flow._office_schedule_refreshes == refreshes + 1, "a new game minute refreshes the office")
	flow.company.team_changed.emit()
	flow._update_office_schedule()
	_check(flow._office_schedule_refreshes == refreshes + 2, "a team change refreshes the office in the same minute")
	flow._set_view(flow.View.INVENTORY)
	_next_minute(flow)
	flow._update_office_schedule()
	_check(flow._office_schedule_refreshes == refreshes + 2, "outside the world view the office schedule is skipped")
	flow._set_view(flow.View.WORLD)
	flow._update_office_schedule()
	_check(flow._office_schedule_refreshes == refreshes + 3, "back in the world the missed minute is shown")


func _check_stand_prompt_cache(flow: Node) -> void:
	var text: String = flow._stand_prompt()
	_check(text.ends_with("· Levantarse") and text == flow._stand_prompt(), "the stand-up prompt is built once")
	var pad: bool = flow._using_pad
	flow._using_pad = not pad
	flow._stand_prompt()
	_check(flow._stand_prompt_pad == flow._using_pad, "a device change rebuilds the stand-up prompt")
	flow._using_pad = pad
	flow._refresh_input_bindings()
	_check(flow._stand_prompt_text.is_empty(), "new bindings rebuild the stand-up prompt")


func _check_shop_relabel_coalesces(flow: Node) -> void:
	await process_frame
	var before: int = flow._shop_relabels
	flow.economy.credit(10, &"test_one")
	flow.economy.credit(10, &"test_two")
	flow.economy.credit(10, &"test_three")
	_check(flow._shop_relabels == before, "balance changes wait for the end of the frame")
	await process_frame
	_check(flow._shop_relabels == before + 1, "three balance changes in one frame relabel the shops once")


func _next_minute(flow: Node) -> void:
	var clock: GameClock = flow.session.clock
	var minute := clock.get_minute()
	for step in 600:
		clock.advance(0.05)
		if clock.get_minute() != minute:
			return


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
