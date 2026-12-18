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

	# T-322: the inventory and the computer view dock the tracker like the phone does.
	tracker.set_overlay_open(true)
	await create_timer(0.4).timeout
	rect = tracker.get_layout_rect()
	_check(tracker.is_overlay_open() and tracker.get_child(0).visible and rect.position.x < 48.0,
		"an overlay view docks the tracker on the left, still visible (%s)" % rect)
	# A view with a panel in the middle (the inventory) leaves a strip: the tracker narrows
	# to it and drops its model, so the two never overlap.
	tracker.set_overlay_open(true, 300.0)
	await create_timer(0.4).timeout
	rect = tracker.get_layout_rect()
	_check(rect.end.x <= 300.0 + 24.0 + 1.0 and rect.position.x >= 0.0, "the docked tracker fits the free strip (%s)" % rect)
	_check(not tracker.get_model_preview().visible, "the docked tracker drops its model to fit")
	tracker.layout_for_size(Vector2(1280, 720))
	_check(tracker.get_layout_rect().end.x <= 324.0 + 1.0, "the strip also holds at 1280x720 (%s)" % tracker.get_layout_rect())
	tracker.layout_for_size(Vector2(1920, 1080))
	tracker.set_overlay_open(false)
	await create_timer(0.4).timeout
	_check(is_equal_approx(tracker.get_layout_rect().end.x, 1920.0 - 24.0), "closing the overlay returns the tracker")
	_check(tracker.get_model_preview().visible and is_zero_approx(tracker.get_free_width()), "closing the overlay brings the model back")

	var row: MissionTaskRow = tracker.get_task_row(&"walk")
	_check(row != null, "the task row can be found by id")
	_check(row.get_key_glyphs().size() == 1 and not row.get_key_glyphs()[0].is_empty(),
		"the keycap comes from the real InputMap (%s)" % [row.get_key_glyphs()])
	_check(_keycaps_follow_text(row), "the keycap follows the phrase instead of preceding it")
	tracker.set_ui_scale(1.1)
	row = tracker.get_task_row(&"walk")
	_check(row != null and _keycaps_follow_text(row), "a rebuilt row keeps the keycap after the phrase")
	# T-322: key caps follow the device in use through an injected provider.
	var pad_mode := [false]
	tracker.set_glyph_provider(func(action: StringName) -> String:
		return "A" if pad_mode[0] else "W")
	row = tracker.get_task_row(&"walk")
	_check(row.get_key_glyphs() == PackedStringArray(["W"]), "the provider supplies the key cap text (%s)" % [row.get_key_glyphs()])
	pad_mode[0] = true
	tracker.refresh_glyphs()
	_check(row.get_key_glyphs() == PackedStringArray(["A"]), "refresh_glyphs redraws the caps with the pad glyph (%s)" % [row.get_key_glyphs()])
	tracker.set_glyph_provider(func(_action: StringName) -> String: return "")
	_check(row.get_key_glyphs().is_empty(), "an empty glyph hides the cap")
	tracker.set_glyph_provider(Callable())
	_check(row.get_key_glyphs().size() == 1 and row.get_key_glyphs()[0] != "A", "without a provider the InputMap keycap returns")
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

	await _test_enterprise_goal_after_chain()
	await _test_enterprise_goal_after_finished_v1_0_restore()
	await _test_enterprise_goal_with_motion()
	_finish()


## A30-015: once m13 is done the tracker keeps the Enterprise goal instead of
## vanishing, and the goal names no ending (TUT-010, TUT-012).
func _test_enterprise_goal_after_chain() -> void:
	var context := _enterprise_context(3, 5)
	var manager := MissionManager.new()
	root.add_child(manager)
	manager.configure_chain(_chain())
	manager.bind(context)
	var tracker: MissionTracker = TrackerScene.instantiate()
	root.add_child(tracker)
	tracker.set_reduce_motion(true)
	tracker.set_blocked(false)
	tracker.bind(manager)
	manager.start_new_run()
	await process_frame
	manager.report(&"event:test_walk", 2.0)
	await create_timer(MissionState.MIN_VISIBLE_SECONDS + 0.4).timeout
	_check(manager.is_chain_finished(), "the test chain finishes")
	_check(manager.get_current_mission() == null, "the goal is not a chain mission")
	_check_goal_shown(tracker, "Día 3 en Enterprise", "after the chain")

	(context["clock"] as GameClock).sleep()
	await process_frame
	_check_goal_shown(tracker, "Día 4 en Enterprise", "after a day change")

	(context["progression"] as CompanyProgression).advance_day(3 + CompanyProgression.ENDING_DELAY_DAYS)
	await process_frame
	_check(not tracker.get_child(0).visible, "the goal leaves once the ending fires")
	tracker.queue_free()
	manager.queue_free()
	(context["clock"] as GameClock).queue_free()


## A v1.0.0 save with every mission done restores with no new mission id and
## shows the same goal.
func _test_enterprise_goal_after_finished_v1_0_restore() -> void:
	var context := _enterprise_context(2, 9)
	# The shipped chain, with every v1.0.0 mission id completed and v1.0 task keys.
	var all_done: Array[StringName] = []
	for mission: MissionData in MissionManager.CHAIN.missions:
		all_done.append(mission.id)
	var milestones := SavedMissions.new()
	milestones.saved = {
		MissionState.KEY_ACTIVE: &"",
		MissionState.KEY_COMPLETED: all_done,
		MissionState.KEY_PROGRESS: {
			MissionState.task_key(&"m13_enterprise_top_floor", &"delegate"): 1.0,
		},
		MissionState.KEY_COUNTERS: {&"event:policy": 1.0},
	}
	context["milestones"] = milestones
	var manager := MissionManager.new()
	root.add_child(manager)
	var tracker: MissionTracker = TrackerScene.instantiate()
	root.add_child(tracker)
	tracker.set_reduce_motion(true)
	tracker.set_blocked(false)
	tracker.bind(manager)
	await process_frame
	manager.bind(context)
	manager.restore_or_bootstrap()
	await process_frame
	_check(manager.is_chain_finished(), "the finished v1.0.0 chain restores finished")
	_check(manager.get_completed_missions() == all_done, "the restore adds no mission id")
	_check(milestones.saved[MissionState.KEY_COMPLETED] == all_done, "the saved state gains no mission id")
	_check_goal_shown(tracker, "Día 8 en Enterprise", "after a finished v1.0.0 restore")
	tracker.queue_free()
	manager.queue_free()
	(context["clock"] as GameClock).queue_free()


## Default motion: the mission fades out and the goal takes its place through
## the tracker's pending handoff.
func _test_enterprise_goal_with_motion() -> void:
	var context := _enterprise_context(4, 4)
	var manager := MissionManager.new()
	root.add_child(manager)
	manager.configure_chain(_chain())
	manager.bind(context)
	var tracker: MissionTracker = TrackerScene.instantiate()
	root.add_child(tracker)
	tracker.set_blocked(false)
	tracker.bind(manager)
	manager.start_new_run()
	await process_frame
	manager.report(&"event:test_walk", 2.0)
	await create_timer(MissionState.MIN_VISIBLE_SECONDS + 0.4).timeout
	await create_timer(0.6).timeout
	_check_goal_shown(tracker, "Día 1 en Enterprise", "after the fade")
	tracker.queue_free()
	manager.queue_free()
	(context["clock"] as GameClock).queue_free()


func _check_goal_shown(tracker: MissionTracker, day_text: String, when: String) -> void:
	_check(tracker.get_child(0).visible, "the tracker stays visible %s" % when)
	var rows := tracker.get_task_rows()
	_check(rows.size() == 1, "the goal has one row %s (%d)" % [when, rows.size()])
	if rows.size() != 1:
		return
	var text := rows[0].get_text_label().text
	_check(text.begins_with(day_text), "the goal counts the Enterprise days %s (%s)" % [when, text])
	_check(rows[0].get_counter_text().is_empty(), "the goal shows no countdown %s" % when)
	_check(tracker.get_count_text().is_empty(), "the goal shows no task count %s" % when)
	var copy := (tracker.get_title_text() + " " + text).to_lower()
	for spoiler: String in ["14 días", "catorce", "cuenta regresiva", "créditos", "epílogo", "final"]:
		_check(not copy.contains(spoiler), "the goal hints at no ending (%s) %s" % [spoiler, when])


## Enterprise bought on [param enterprise_day], clock on [param day].
func _enterprise_context(enterprise_day: int, day: int) -> Dictionary:
	var progression := CompanyProgression.new(EconomyState.new())
	_check(progression.from_save({
		CompanyProgression.KEY_STAGE: CompanyProgression.STAGE_ENTERPRISE,
		CompanyProgression.KEY_ENTERPRISE_DAY: enterprise_day,
		CompanyProgression.KEY_ENDING_TRIGGERED: false,
	}), "the test progression is in Enterprise")
	var clock := GameClock.new()
	root.add_child(clock)
	clock.set_process(false)
	_check(clock.from_save({"day": day, "elapsed": 0.0}), "the test clock starts on day %d" % day)
	return {"progression": progression, "clock": clock}


class SavedMissions:
	extends RefCounted
	var saved: Dictionary = {}

	func get_mission_state() -> Dictionary:
		return saved

	func set_mission_state(state: Dictionary) -> void:
		saved = state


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
