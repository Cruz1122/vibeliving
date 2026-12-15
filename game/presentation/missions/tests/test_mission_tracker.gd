extends SceneTree
## Headless test of the non-invasive tracker: no panel, top-right under the
## balance, real InputMap keycaps, progress fill, transparent 3D preview and
## reduce-motion. Run:
##   godot --headless --path . -s res://game/presentation/missions/tests/test_mission_tracker.gd

const TrackerScene: PackedScene = preload("res://game/presentation/missions/mission_tracker.tscn")

var _failures := 0


func _initialize() -> void:
	var manager := MissionManager.new()
	root.add_child(manager)
	var chain := _chain()
	_check(manager.configure_chain(chain), "the manager accepts a test chain")
	var tracker: MissionTracker = TrackerScene.instantiate()
	root.add_child(tracker)
	await process_frame
	tracker.set_model_library({&"speedmin": BoxMesh.new()})
	tracker.bind(manager)
	manager.start_new_run()
	await process_frame
	await process_frame
	_check(tracker.get_title_text() == "Prueba de misiones", "the title comes from the mission data")
	_check(tracker.get_task_rows().size() == 1, "one task row is built")
	_check(tracker.find_children("*", "PanelContainer", true, false).is_empty(), "the tracker has no panel")
	_check(tracker.get_child(0).mouse_filter == Control.MOUSE_FILTER_IGNORE, "the tracker root ignores the mouse")

	tracker.layout_for_size(Vector2(1920, 1080))
	var rect := tracker.get_layout_rect()
	_check(is_equal_approx(rect.end.x, 1920.0 - 24.0), "the list is anchored to the right (%s)" % rect)
	_check(is_equal_approx(rect.position.y, 104.0), "the list starts under the balance (%s)" % rect)
	tracker.layout_for_size(Vector2(1280, 720))
	rect = tracker.get_layout_rect()
	_check(is_equal_approx(rect.end.x, 1280.0 - 24.0), "the list follows a narrower screen (%s)" % rect)
	tracker.set_ui_scale(1.25)
	tracker.layout_for_size(Vector2(1920, 1080))
	rect = tracker.get_layout_rect()
	_check(rect.position.y > 104.0 and rect.end.x < 1920.0, "UI scale moves the list with the balance (%s)" % rect)
	tracker.set_ui_scale(1.0)
	tracker.layout_for_size(Vector2(1920, 1080))
	tracker.set_blocked(false)
	tracker.set_phone_open(true)
	await process_frame
	_check(tracker.is_phone_open() and tracker.get_child(0).modulate.a < 1.0,
		"opening the phone starts a tracker fade")
	await create_timer(0.4).timeout
	rect = tracker.get_layout_rect()
	_check(tracker.get_child(0).visible and rect.position.x < 48.0
			and tracker.get_child(0).modulate.a < 1.0,
		"the tracker stays visible on the left while the phone is open (%s)" % rect)
	tracker.set_phone_open(false)
	await create_timer(0.4).timeout
	rect = tracker.get_layout_rect()
	_check(not tracker.is_phone_open() and is_equal_approx(rect.end.x, 1920.0 - 24.0)
			and is_equal_approx(tracker.get_child(0).modulate.a, 1.0),
		"closing the phone fades the tracker back under the balance")

	var row: MissionTaskRow = tracker.get_task_row(&"walk")
	_check(row != null, "the task row can be found by id")
	_check(row.get_key_glyphs().size() == 1 and not row.get_key_glyphs()[0].is_empty(),
		"the keycap comes from the real InputMap (%s)" % [row.get_key_glyphs()])
	_check(_keycaps_follow_text(row), "the keycap follows the phrase instead of preceding it")
	tracker.set_ui_scale(1.1)
	row = tracker.get_task_row(&"walk")
	_check(row != null and _keycaps_follow_text(row), "a rebuilt row keeps the keycap after the phrase")
	tracker.set_ui_scale(1.0)
	tracker.layout_for_size(Vector2(1920, 1080))
	row = tracker.get_task_row(&"walk")
	tracker.set_blocked(true)
	_check(tracker.get_child(0).visible == false, "blocked hides the tracker")
	tracker.set_blocked(false)
	_check(tracker.get_child(0).visible == true, "unblocked shows it again")
	manager.report(&"event:test_walk", 1.0)
	await create_timer(0.2).timeout
	_check(row.get_fill() > 0.2 and row.get_fill() < 0.8, "half progress fills the text (%s)" % row.get_fill())
	_check(row.get_counter_text() == "(1/2)", "the counter shows the progress (%s)" % row.get_counter_text())
	manager.report(&"event:test_walk", 1.0)
	await create_timer(0.2).timeout
	_check(row.get_fill() > 0.99, "completed text is fully green (%s)" % row.get_fill())
	_check(not row.get_counter_text().contains("✓"), "only the left check remains (%s)" % row.get_counter_text())

	var preview := tracker.get_model_preview()
	_check(preview.visible, "the mission model is visible")
	var viewport := preview.get_viewport_node()
	_check(viewport != null and viewport.transparent_bg, "the preview viewport is transparent")
	_check(viewport.own_world_3d, "the preview has its own world")
	_check(not preview.find_children("*", "Camera3D", true, false).is_empty(), "the preview has a camera")
	_check(not preview.find_children("*", "Light3D", true, false).is_empty(), "the preview has its own light")
	_check(viewport.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED], "the model is drawn once, not every frame (A22-008)")
	var start_spin := preview.get_spin().rotation.y
	await create_timer(0.25).timeout
	_check(is_equal_approx(preview.get_spin().rotation.y, start_spin), "the mission model stays still")
	_check(viewport.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED], "the mission model is still not re-rendered every frame")

	_finish()


## The text and its keycaps share one line: every keycap must sit after the text.
func _keycaps_follow_text(row: MissionTaskRow) -> bool:
	var text := row.get_text_label()
	var line := text.get_parent()
	var caps := 0
	for child in line.get_children():
		if child.has_method(&"get_glyph"):
			caps += 1
			if child.get_index() < text.get_index():
				return false
	return caps > 0


func _chain() -> MissionChainData:
	var task := MissionTaskData.new()
	task.id = &"walk"
	task.text = "Camina con"
	task.key_actions.append(&"move_forward")
	task.fact = &"event:test_walk"
	task.target = 2.0
	var mission := MissionData.new()
	mission.id = &"test_mission"
	mission.title = "Prueba de misiones"
	mission.model_id = &"speedmin"
	mission.tasks.append(task)
	var chain := MissionChainData.new()
	chain.missions.append(mission)
	return chain


func _finish() -> void:
	if _failures == 0:
		print("PASS test_mission_tracker")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_mission_tracker: %s" % message)
