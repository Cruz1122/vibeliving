extends SceneTree
## No view is a dead end: a console gesture that never finishes returns to the
## world after its clip plus a margin or on ui_cancel, and an ending that cannot
## play finishes the run instead of leaving the cinematic view on (T-138:
## A13-004, A01-023).
## Run: godot --headless --path . -s res://tests/integration/test_view_recovery.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const ENDING_SCRIPT := preload("res://game/content/narrative/ending_admiria_d2.tres")
const SAVE_PATH := "user://view_recovery_%d.save"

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
	_ensure_test_waste_display(flow)

	await _check_gesture_timeout(flow)
	_check_gesture_cancel(flow)
	await _check_failed_ending(app, flow)

	if is_instance_valid(current_scene):
		current_scene.free()
	await process_frame
	var save_path: String = SAVE_PATH % OS.get_process_id()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	if _failures == 0:
		print("PASS test_view_recovery")
	quit(0 if _failures == 0 else 1)


func _check_gesture_timeout(flow: Node) -> void:
	flow._set_view(flow.View.WORLD)
	# The clip never reports its end, as when its model is swapped out mid-gesture.
	flow._viewmodel.action_finished.disconnect(flow._on_viewmodel_action)
	flow._on_interaction(&"wastestation", &"test", null)
	_check(flow._view == flow.View.CONSOLE_GESTURE, "the WasteStation interaction enters its console gesture")
	var clip: float = flow._viewmodel.get_gesture_seconds()
	_check(clip > 0.0, "the gesture reports its clip length")
	await create_timer(clip + 0.2).timeout
	_check(flow._view == flow.View.CONSOLE_GESTURE, "the gesture view waits for the whole clip")
	await create_timer(0.6).timeout
	_check(flow._view == flow.View.WORLD, "a gesture that never finishes returns to the world after its clip plus 0.5 s")
	flow._viewmodel.action_finished.connect(flow._on_viewmodel_action)


func _check_gesture_cancel(flow: Node) -> void:
	flow._set_view(flow.View.WORLD)
	flow._on_interaction(&"wastestation", &"test", null)
	_check(flow._view == flow.View.CONSOLE_GESTURE, "the console gesture starts again")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	flow._input(cancel)
	_check(flow._view == flow.View.WORLD, "ui_cancel leaves the console gesture for the world")


func _check_failed_ending(app: AppRoot, flow: Node) -> void:
	var broken := ENDING_SCRIPT.duplicate() as Resource
	broken.set(&"news_headline", "")
	flow._ending_script = broken
	# The finished run reloads the current scene, as the game does after the ending.
	current_scene = app
	flow._play_ending()
	_check(flow._view != flow.View.CINEMATIC, "an ending that cannot play leaves the cinematic view")
	_check(not is_instance_valid(flow._ending), "the ending that could not play is freed")
	_check(flow._ending_complete, "an ending that cannot play still finishes the run")
	await process_frame
	await process_frame


func _ensure_test_waste_display(flow: Node) -> void:
	if is_instance_valid(flow._tv_surface):
		return
	var surface := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.36, 0.78)
	surface.mesh = quad
	surface.position = flow._player.global_position + Vector3(0.0, 1.5, -2.0)
	flow._world.add_child(surface)
	flow.assign_waste_display(surface, false)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
