extends SceneTree
## Integration test of the objective chain through the real AppRoot/SessionFlow:
## the first mission, its tracker, the phone transition and the 3D model.
##   godot --headless --path . -s res://tests/integration/test_mission_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYGROUND_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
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
	app.world_scene = PLAYGROUND_MAP
	app.physical_displays = false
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
	_check(tracker.get_task_rows().size() == 6, "M01 shows six tasks, the last one the inventory")
	_check(tracker.get_child(0).visible, "the tracker is visible in the world")
	_check(manager.get_current_mission().id == &"m01_first_steps", "the manager starts at M01")
	_check(tracker.find_children("*", "PanelContainer", true, false).is_empty(), "the tracker has no panel")
	var house := flow._world.get_node(^"House") as Node3D
	flow._inventory.grant(&"mesa_reuniones")
	flow._inventory.grant(&"silla", 2)
	var table_units: Array[int] = flow._inventory.available_units(&"mesa_reuniones")
	var chair_units: Array[int] = flow._inventory.available_units(&"silla")
	if table_units.size() == 1 and chair_units.size() >= 2:
		flow._confirm_furniture(table_units[0], Transform3D(Basis.IDENTITY,
			house.to_global(Vector3(0.0, 0.115, 1.35))))
		# Chairs count only when they look at the table (X-D3). The model front is +Z,
		# and the house is turned half a circle, so they sit at larger house-local Z.
		flow._confirm_furniture(chair_units[0], Transform3D(Basis.IDENTITY,
			house.to_global(Vector3(-0.7, 0.115, 2.4))))
		flow._confirm_furniture(chair_units[1], Transform3D(Basis.IDENTITY,
			house.to_global(Vector3(0.7, 0.115, 2.4))))
	_check(flow._meeting_pair_ready(), "the test fixture provides the meeting table and seats")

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
	tracker.layout_for_size(Vector2.ZERO)

	manager.report(&"event:walk_m", 8.0)
	manager.report(&"event:look_deg", 120.0)
	manager.report(&"event:run_m", 4.0)
	manager.report(&"event:jump", 1.0)
	manager.report(&"event:interact", 1.0)
	await create_timer(1.4).timeout
	var inventory_row: MissionTaskRow = tracker.get_task_row(&"inventory")
	_check(inventory_row != null and inventory_row.get_key_glyphs() == PackedStringArray(["Tab"]),
		"the inventory step shows the inventory keycap")
	_check(manager.get_current_mission().id == &"m01_first_steps" and manager.get_task_current(&"inventory") == 0.0,
		"M01 waits for the inventory; time alone never completes it")
	var inventory_briefing := tracker.get_parent().get_node_or_null(^"MissionBriefing") as Control
	_check(inventory_briefing != null and flow._view == flow.View.MISSION_BRIEFING,
		"the inventory step opens its briefing")
	if inventory_briefing != null:
		await process_frame
		_check(inventory_briefing._heading.text == "Tu inventario", "the briefing starts with the inventory")
		inventory_briefing._next.pressed.emit()
		await process_frame
		var quick := flow.hud.get_node(^"QuickAccess") as Control
		_check(inventory_briefing._heading.text == "Acceso rápido" and inventory_briefing._spot.has_point(
			(quick.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, quick.size)).get_center()),
			"the second step highlights the quick access bar")
		inventory_briefing._next.pressed.emit()
	await create_timer(0.45).timeout
	_check(flow._view == flow.View.WORLD and manager.get_task_current(&"inventory") == 0.0,
		"reading the briefing does not complete the inventory step")
	_press_action(&"inventory")
	await process_frame
	await process_frame
	_check(flow._view == flow.View.INVENTORY
		and manager.get_task_progress(&"m01_first_steps", &"inventory") >= 1.0,
		"opening the inventory with its key completes the M01 inventory step")
	_press_action(&"inventory")
	await process_frame
	await process_frame
	await create_timer(1.4).timeout
	_check(manager.get_current_mission().id == &"m02_phone_unemployment", "M01 advances to M02 after its hold")
	_check(tracker.get_title_text() == "El celular del desempleo", "M02 appears in the tracker")
	_check(tracker.get_model_preview().visible, "M02 shows its phone model")
	var preview: MissionModelPreview = tracker.get_model_preview()
	_check(preview.get_viewport_node() != null and preview.get_viewport_node().transparent_bg,
		"the mission model has a transparent background")
	var spin: float = preview.get_spin().rotation.y
	await create_timer(0.2).timeout
	_check(is_equal_approx(preview.get_spin().rotation.y, spin), "the mission model stays still (rendered once, A22-008)")
	tracker.layout_for_size(Vector2.ZERO)

	_press_action(&"open_phone")
	await process_frame
	await process_frame
	_check(ui.get_node("Phone").visible, "the phone opens")
	_check(manager.get_task_current(&"open_phone") >= 1.0, "opening the phone advances M02")
	await create_timer(0.4).timeout
	_check(tracker.get_child(0).visible and tracker.is_phone_open()
			and tracker.get_layout_rect().position.x < 48.0,
		"the tracker stays visible at the left while the phone is open")
	_check(tracker.get_child(0).modulate.a < 1.0, "the phone layout fades the tracker")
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
	_check(flow.contracts.get_status(&"intro_dashboard_chispazo") == ContractsState.STATUS_ACTIVE,
		"the intro commission opens directly from the phone")
	await create_timer(1.0).timeout
	phone.request_close()
	await process_frame
	await process_frame
	var hit_briefing := tracker.get_parent().get_node_or_null(^"MissionBriefing") as Control
	_check(hit_briefing != null and flow._view == flow.View.MISSION_BRIEFING and hit_briefing._heading.text == "Vibecodear",
		"back in the world, the minigame briefing comes before sitting at the computer")
	if hit_briefing != null:
		hit_briefing._next.pressed.emit()
		await process_frame
		hit_briefing._next.pressed.emit()
	await create_timer(0.45).timeout
	_check(manager.get_task_current(&"hit") == 0.0, "reading the minigame briefing adds no hit")
	var tracker_root := tracker.get_child(0) as Control
	var rect_after_phone: Rect2 = tracker.get_layout_rect()
	var viewport_width_after_phone := tracker_root.size.x
	_check(tracker_root.visible and not tracker.is_phone_open()
			and absf(rect_after_phone.end.x - (viewport_width_after_phone - 24.0)) < 1.0,
		"the tracker fades back to the right with the world (view %s, phone %s, rect %s, root %s, alpha %.2f)" % [
			flow._view, tracker.is_phone_open(), rect_after_phone, tracker_root.size, tracker_root.modulate.a,
		])
	var mission_after_phone := manager.get_current_mission()
	var mission_id_after_phone := mission_after_phone.id if mission_after_phone != null else &""
	_check(mission_id_after_phone == &"m04_dashboard_nobody_asked",
		"M02 advances to the first dashboard (current %s; M03 tasks %s/%s/%s/%s; M02 tasks %s/%s/%s/%s/%s)" % [
			mission_id_after_phone,
			manager.get_task_progress(&"m03_basic_consumerism", &"focus"),
			manager.get_task_progress(&"m03_basic_consumerism", &"buy"),
			manager.get_task_progress(&"m03_basic_consumerism", &"select"),
			manager.get_task_progress(&"m03_basic_consumerism", &"consume"),
			manager.get_task_current(&"open_phone"), manager.get_task_current(&"linkedout"),
			manager.get_task_current(&"profile"), manager.get_task_current(&"crews"),
			manager.get_task_current(&"contract"),
		])
	_check(tracker.get_title_text() == "Un dashboard que nadie pidió", "the first dashboard appears after the phone tutorial")
	_check(tracker.get_task_rows().size() == 4, "the dashboard mission shows its four tasks")
	var objective: ObjectiveMarkerDriver = flow.get_objective_driver()
	_check(objective.get_anchor_id() == &"computer", "the first dashboard points the marker at the home computer")
	_check(manager.pending_briefing() == null, "a read briefing does not come back")
	if flow._view != flow.View.WORLD:
		flow._set_view(flow.View.WORLD)
	await process_frame
	await process_frame
	var objective_marker: Control = app.presentation_mount.get_node("ObjectiveMarker")
	_check(objective_marker.is_showing(), "the world view shows the objective marker")
	flow._set_view(flow.View.INVENTORY)
	await process_frame
	_check(not objective_marker.is_showing(), "another view hides the objective marker")
	flow._set_view(flow.View.WORLD)
	await process_frame
	var laptop_model: Resource = tracker.get_model_preview().get_model()
	_check(laptop_model is PackedScene and laptop_model.resource_path.ends_with("laptop.glb"),
		"the dashboard mission spins the real laptop model")
	var intro_id := ContractsState.INTRO_CONTRACT_ID
	flow.contracts.apply_quality_delta(intro_id, -100.0)
	flow.contracts.add_work(intro_id, flow.contracts.get_work_required(intro_id))
	flow._deliver_contract(intro_id)
	_check(flow.contracts.get_status(intro_id) == ContractsState.STATUS_DELIVERED
		and flow.economy.get_balance() == EconomyState.STARTING_BALANCE + ContractsState.INTRO_MIN_PAYOUT
		and flow.economy.get_balance() == flow.consumables.get_price(&"speedmin"),
		"the first low-quality project pays the floor, exactly one Speedmin after the initial debt")
	_check(flow._purchase_item(&"d2", &"papas") == &"tutorial_locked"
		and flow.economy.get_balance() == flow.consumables.get_price(&"speedmin"),
		"the tutorial protects the Speedmin budget even when papas are affordable")
	flow.economy.charge_obligation(20, &"simulate_legacy_intro_payout")
	flow._restore_tutorial_speedmin_budget()
	_check(flow.economy.get_balance() == flow.consumables.get_price(&"speedmin"), "a loaded run paid the old amount can still afford a Speedmin")

	await _check_speedmin_in_any_slot(flow, manager, tracker)

	app.free()
	_remove_save()
	if _failures == 0:
		print("PASS test_mission_flow: tracker, phone, bar tutorial and Speedmin quick slots")
	quit(0 if _failures == 0 else 1)


## M03 reads the product in the selected slot, never the slot id: the HUD slot
## named "speedmin" holds papas here, and Speedmin goes to the first slot.
func _check_speedmin_in_any_slot(flow: Node, manager: MissionManager, tracker: CanvasLayer) -> void:
	var completed: Array[StringName] = [&"m01_first_steps", &"m02_phone_unemployment",
		&"m04_dashboard_nobody_asked", &"m05_sleep_for_the_weak"]
	flow._milestones.set_mission_state({&"active_mission": &"m03_basic_consumerism",
		&"completed_missions": completed, &"task_progress": {}, &"counters": {}})
	manager.restore_or_bootstrap()
	await process_frame
	await process_frame
	var tracker_root := tracker.get_child(0) as Control
	var briefing := tracker.get_parent().get_node_or_null(^"MissionBriefing") as Control
	_check(briefing != null and briefing.visible and flow.hud.visible and not tracker_root.visible,
		"the briefing shows the HUD bars and hides the D2 objectives until acknowledged")
	if briefing != null:
		var steps := [
			[&"dopamine", "Dopamina"], [&"rumination", "Elucubración"], [&"sleep", "Sueño"], [&"stress", "Estrés"]]
		for step in steps:
			await process_frame
			_check(briefing._heading.text == step[1] and briefing._spot.has_point(
				flow.hud.get_bar_tour_rect(step[0]).get_center()), "the tour points to " + step[1])
			_check(not tracker_root.visible, "the D2 objectives stay hidden during the tour")
			briefing._next.pressed.emit()
	await create_timer(0.45).timeout
	_check(manager.get_task_current(&"read_bars") >= 1.0 and tracker_root.visible
		and tracker.get_task_rows().size() == 7, "finishing the tutorial reveals the Speedmin tasks")
	var slots: Array[StringName] = flow.hud.get_quick_slot_ids()
	_check(slots.size() == 4 and slots[3] == &"speedmin", "the fourth HUD slot id is speedmin (%s)" % [slots])
	_check(flow._purchase_item(&"d2", &"speedmin") == &"" and flow.economy.get_balance() == 0,
		"the tutorial allows buying one Speedmin with the minimum introductory payout")
	flow._inventory.grant(&"papas")
	flow._assign_quick_item(3, &"papas")
	flow._on_quick_slot(slots[3])
	await process_frame
	_check(manager.get_task_current(&"assign") == 0.0 and manager.get_task_current(&"select") == 0.0,
		"the slot named speedmin holding papas is neither assigned nor selected Speedmin")
	flow._on_quick_slot(slots[1])
	await process_frame
	_check(manager.get_task_current(&"select") == 0.0, "an empty selected slot is not Speedmin")
	_press_action(&"inventory")
	await process_frame
	await process_frame
	_check(flow._view == flow.View.INVENTORY and manager.get_task_current(&"open_inventory") >= 1.0,
		"the inventory key opens the inventory and completes its task")
	flow._assign_quick_item(0, &"speedmin")
	await process_frame
	_check(manager.get_task_current(&"assign") >= 1.0 and manager.get_task_current(&"select") == 0.0,
		"assigning Speedmin to the first slot completes the assignment, not the selection")
	_press_action(&"inventory")
	await process_frame
	await process_frame
	flow._on_quick_slot(slots[0])
	await process_frame
	_check(flow._selected_quick_product() == &"speedmin" and manager.get_task_current(&"select") >= 1.0,
		"selecting the first slot, which holds Speedmin, completes the selection")
	manager.report(&"state:focus_product:speedmin")
	_check(flow._consume_portion(&"speedmin") >= 0, "the player can take a sip of the purchased Speedmin")
	await process_frame
	await process_frame
	_check(manager.get_completed_missions().has(&"m03_basic_consumerism") and not flow._tutorial_shops_locked(),
		"finishing the Speedmin mission lifts the real shop restriction")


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
