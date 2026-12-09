extends SceneTree
## Integration test of the objective chain through the real AppRoot/SessionFlow:
## the first mission, its tracker, the phone transition and the 3D model.
##   godot --headless --path . -s res://tests/integration/test_mission_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")
const SessionFlowScript := preload("res://game/app/session/session_flow.gd")
const CHAIN: MissionChainData = preload("res://game/content/missions/mission_chain.tres")

var _failures := 0
var _save_path := "user://mission_flow_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_remove_save()
	for mission: MissionData in CHAIN.missions:
		_check(mission.model_id.is_empty() or SessionFlowScript.MISSION_MODEL_PATHS.has(mission.model_id),
			"mission %s has an injected model" % mission.id)
		for task: MissionTaskData in mission.tasks:
			_check(task.model_id.is_empty() or SessionFlowScript.MISSION_MODEL_PATHS.has(task.model_id),
				"task %s/%s has an injected model" % [mission.id, task.id])
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var tracker: CanvasLayer = ui.get_node("MissionTracker")
	var manager: MissionManager = flow.get_mission_manager()
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	ui.get_node("IntroCinematic").cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_check(tracker.get_title_text() == "Primeros pasos (o eso dicen)", "M01 follows S01")
	_check(tracker.get_task_rows().size() == 5, "M01 shows five tasks")
	_check(tracker.get_child(0).visible, "the tracker is visible in the world")
	_check(manager.get_current_mission().id == &"m01_first_steps", "the manager starts at M01")
	_check(tracker.find_children("*", "PanelContainer", true, false).is_empty(), "the tracker has no panel")

	var run_row: MissionTaskRow = tracker.get_task_row(&"run")
	_check(run_row != null and run_row.get_key_glyphs().size() == 1, "run has one keycap")
	_check(run_row.get_key_glyphs()[0] == "Shift", "the keycap starts as Shift")
	var old_events := InputMap.action_get_events(&"run").duplicate()
	InputMap.action_erase_events(&"run")
	var ctrl := InputEventKey.new()
	ctrl.physical_keycode = KEY_CTRL
	InputMap.action_add_event(&"run", ctrl)
	tracker.set_ui_scale(1.0)
	_check(tracker.get_task_row(&"run").get_key_glyphs()[0] == "Ctrl", "a remapped key updates the mission copy")
	InputMap.action_erase_events(&"run")
	for event: InputEvent in old_events:
		InputMap.action_add_event(&"run", event)

	tracker.layout_for_size(Vector2(1920, 1080))
	var rect: Rect2 = tracker.get_layout_rect()
	_check(is_equal_approx(rect.end.x, 1896.0) and is_equal_approx(rect.position.y, 104.0),
		"the tracker sits under the balance at 1920x1080 (%s)" % rect)
	tracker.layout_for_size(Vector2(1280, 720))
	rect = tracker.get_layout_rect()
	_check(is_equal_approx(rect.end.x, 1256.0), "the tracker follows 1280x720 (%s)" % rect)

	manager.report(&"event:walk_m", 8.0)
	manager.report(&"event:look_deg", 120.0)
	manager.report(&"event:run_m", 4.0)
	manager.report(&"event:jump", 1.0)
	manager.report(&"event:interact", 1.0)
	await create_timer(1.4).timeout
	_check(manager.get_current_mission().id == &"m02_phone_unemployment", "M01 advances to M02 after its hold")
	_check(tracker.get_title_text() == "El teléfono del desempleo", "M02 appears in the tracker")
	_check(tracker.get_model_preview().visible, "M02 shows its phone model")
	var preview: MissionModelPreview = tracker.get_model_preview()
	_check(preview.get_viewport_node() != null and preview.get_viewport_node().transparent_bg,
		"the mission model has a transparent background")
	var spin: float = preview.get_spin().rotation.y
	await create_timer(0.2).timeout
	_check(preview.get_spin().rotation.y > spin, "the mission model turns on Y")

	_press_action(&"open_phone")
	await process_frame
	await process_frame
	_check(ui.get_node("Phone").visible, "the phone opens")
	_check(manager.get_task_current(&"open_phone") >= 1.0, "opening the phone advances M02")
	_check(not tracker.get_child(0).visible, "the tracker hides behind the phone")
	var phone: Control = ui.get_node("Phone")
	phone.open_app(&"linkedout")
	await process_frame
	phone.linkedout_profile_submitted.emit()
	await process_frame
	phone.open_app(&"chateo")
	await process_frame
	phone.contract_accept_requested.emit(&"intro_dashboard_chispazo")
	await process_frame
	await process_frame
	await create_timer(1.0).timeout
	phone.request_close()
	await process_frame
	await process_frame
	_check(tracker.get_child(0).visible, "the tracker returns with the world")
	_check(manager.get_current_mission().id == &"m04_dashboard_nobody_asked", "M02 advances to the first dashboard")
	_check(tracker.get_title_text() == "Un dashboard que nadie pidió", "the first dashboard appears after the phone tutorial")
	_check(tracker.get_task_rows().size() == 4, "the dashboard mission shows its four tasks")
	var laptop_model: Resource = tracker.get_model_preview().get_model()
	_check(laptop_model is PackedScene and laptop_model.resource_path.ends_with("laptop.glb"),
		"the dashboard mission spins the real laptop model")

	app.free()
	_remove_save()
	if _failures == 0:
		print("PASS test_mission_flow: M01, tracker, remap, 3D preview, phone transition")
	quit(0 if _failures == 0 else 1)


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _remove_save() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_flow: %s" % message)
