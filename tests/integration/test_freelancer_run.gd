extends SceneTree

const MAIN := preload("res://game/app/main.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"

var _failures := 0
var _save_path := "user://freelancer_integration_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := _open_game()
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	var hud: Control = ui.get_node("Hud")
	_check(title.get_save_status() == &"NO_SAVE", "fresh title shows no Continue")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	var intro: Control = ui.get_node("IntroCinematic")
	_check(intro.is_playing(), "new game plays the intro")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_check(hud.visible and hud.get_balance() == -80, "new game shows the world and starts at -80")

	var phone: Control = ui.get_node("Phone")
	_press_action(&"open_phone")
	_check(phone.visible, "open_phone opens the real phone")
	_check(phone.get_contract_offers()[0]["id"] == INTRO_ID, "the intro offer appears on the phone")
	phone.contract_accept_requested.emit(INTRO_ID)
	_check(phone.get_contracts()[0]["state"] == &"active", "accepting makes the intro project active")
	phone.request_close()

	await _interact(app, &"computer")
	var computer: Control = ui.get_node("ComputerScreen")
	_check(computer.visible and computer.is_session_running(), "the laptop opens the timing screen")
	for hit: int in range(20):
		computer.attempt_requested.emit(0.5)
	_check(is_equal_approx(computer.get_progress(), 1.0), "twenty hits finish the intro project")
	_check(not computer.is_session_running(), "the final hit stops the session")
	computer.computer_close_requested.emit()
	_press_action(&"open_phone")
	phone.delivery_requested.emit(INTRO_ID)
	phone.delivery_requested.emit(INTRO_ID)
	_check(hud.get_balance() == 120, "delivery pays once and leaves 120 lucas")
	phone.request_close()

	await _interact(app, &"bed")
	await process_frame
	_check(flow.session.clock.get_day() == 2 and flow.session.clock.get_hour() == 8, "sleep wakes at 08:00 on day 2")
	_check(FileAccess.file_exists(_save_path), "sleep writes the save")
	var saved_bars: Dictionary = {}
	for id: StringName in VitalsState.BAR_IDS:
		saved_bars[id] = app.get_player_vitals().get_bar_value(id)
	app.free()

	app = _open_game()
	flow = app.get_node("SessionFlow")
	ui = app.presentation_mount
	title = ui.get_node("TitleMenu")
	hud = ui.get_node("Hud")
	_check(title.get_save_status() == &"READY", "reopening the game offers Continue")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	_check(flow.session.clock.get_day() == 2 and flow.session.clock.get_hour() == 8, "Continue restores the clock")
	_check(hud.get_day() == 2 and hud.get_balance() == 120, "Continue refreshes the HUD")
	for id: StringName in VitalsState.BAR_IDS:
		_check(is_equal_approx(hud.get_bar_value(id), saved_bars[id]), "Continue restores HUD bar %s" % id)
	_check(not ui.has_node("IntroCinematic"), "Continue does not replay the intro")
	_check(flow.contracts.get_status(INTRO_ID) == &"delivered", "Continue preserves delivery")
	_check(not flow.contracts.deliver(INTRO_ID, flow.economy), "Continue cannot pay for an old delivery")
	await _test_company(app)
	app.free()

	var broken := FileAccess.open(_save_path, FileAccess.WRITE)
	broken.store_string("corrupt save")
	broken.close()
	app = _open_game()
	flow = app.get_node("SessionFlow")
	title = app.presentation_mount.get_node("TitleMenu")
	_check(title.get_save_status() == &"CORRUPT", "the title identifies a corrupt save")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	intro = app.presentation_mount.get_node("IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	await _interact(app, &"bed")
	await process_frame
	_check(flow.session.save_service.get_status() == SaveService.Status.READY, "sleep replaces the corrupt save")
	app.free()
	await create_timer(0.5).timeout

	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_freelancer_run: Freelancer, sleep and Continue, Startup, Enterprise ending trigger")
	quit(0 if _failures == 0 else 1)


func _test_company(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	flow.economy.credit(4879, &"startup_fixture")
	await _interact(app, &"door_startup")
	_check(flow.progression.get_stage() == &"freelancer", "4999 does not open Startup")
	flow.economy.credit(1, &"startup_threshold")
	await _interact(app, &"door_startup")
	_check(flow.progression.get_stage() == &"startup", "5000 buys Startup")
	_check(flow.economy.get_balance() == 0, "Startup charges exactly 5000")

	flow.economy.credit(1000, &"equipment_fixture")
	await _interact(app, &"shop_ntronix")
	var shop: Control = app.presentation_mount.get_node("ShopCatalog")
	_check(shop.visible, "Ntronix opens the real shop")
	shop.purchase_requested.emit(&"computer_basic_laptop")
	_check(flow.economy.get_balance() == 700, "Ntronix sells the real catalog computer")
	shop.close_requested.emit()

	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	for marker: Marker3D in get_nodes_in_group(&"world_station_slot"):
		if not String(marker.get_meta(&"room_id")).begins_with("startup_"):
			continue
		var point := marker.global_position + Vector3.UP * 0.45
		await _aim_and_interact(player, point, &"station_slot")
		break
	var stations: Array[Dictionary] = flow.company.get_stations()
	_check(stations.size() == 2, "a purchased computer can be placed in Startup")
	if stations.size() != 2:
		return
	var station: StringName = stations[1]["id"]
	_press_action(&"open_phone")
	var phone: Control = app.presentation_mount.get_node("Phone")
	phone.tool_change_requested.emit(station, 0)
	_check(flow.company.get_tool_tier(station) == 1, "phone level 0 activates the tier I subscription")
	var candidates: Array[Dictionary] = phone.get_team()["candidates"]
	_check(not candidates.is_empty(), "Startup shows candidates in Crews")
	if candidates.is_empty():
		return
	phone.hire_requested.emit(candidates[0]["id"])
	var employees: Array[Dictionary] = phone.get_team()["employees"]
	_check(employees.size() == 1, "Crews hires an employee for the placed station")
	if employees.is_empty():
		return
	var offers: Array[Dictionary] = phone.get_contract_offers()
	_check(not offers.is_empty(), "the next day supplies real offers")
	if offers.is_empty():
		return
	var project: StringName = offers[0]["id"]
	phone.contract_accept_requested.emit(project)
	# The first acceptance after a night's sleep is the first client meeting (#154).
	await _play_first_meeting(app)
	phone.assign_requested.emit(employees[0]["id"], project)

	flow.session.clock.advance(90.0)
	_check(flow.contracts.get_work_done(project) > 0.0, "the employee produces as the world clock advances")
	var before_payroll: int = flow.economy.get_balance()
	await _interact(app, &"bed")
	await process_frame
	_check(flow.economy.get_balance() == before_payroll - int(employees[0]["salary"]), "sleep processes payroll once")

	flow.economy.credit(100000 - flow.economy.get_balance(), &"enterprise_fixture")
	await _interact(app, &"door_enterprise")
	_check(flow.progression.get_stage() == &"enterprise", "100000 buys Enterprise")
	var promotion_day: int = flow.session.clock.get_day()
	flow.session.clock.from_save({"day": promotion_day + 13, "elapsed": 0.0})
	_check(not app.presentation_mount.has_node("EndingSequence"), "the ending is hidden on Enterprise day 13")
	await _interact(app, &"bed")
	_check(app.presentation_mount.has_node("EndingSequence"), "sleep after Enterprise day 13 launches the ending")
	_check(flow.progression.is_ending_triggered(), "the ending milestone was recorded")
	await process_frame


func _play_first_meeting(app: AppRoot) -> void:
	var ui := app.presentation_mount
	var story: Control = ui.get_node_or_null("AserradorCinematic")
	_check(story != null and story.is_playing(), "the first meeting after sleeping plays S04")
	if story == null:
		return
	story.cinematic_finished.emit(&"aserrador_story")
	var sawing: Control = ui.get_node_or_null("SawingMinigame")
	_check(sawing != null and sawing.is_running(), "S05 follows S04 in the same meeting")
	if sawing != null:
		sawing.advance(600.0)
	await process_frame
	_check(ui.get_node("Hud").visible, "control returns after the first negotiation")


func _open_game() -> AppRoot:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	return app


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _interact(app: AppRoot, id: StringName) -> void:
	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	for target: Node3D in get_nodes_in_group(&"world_interaction_target"):
		if target.get_meta(&"interactable_id") != id:
			continue
		var point := target.global_position
		for child: Node in target.get_children():
			if child is CollisionShape3D:
				point = child.global_position
				break
		await _aim_and_interact(player, point, id)
		return
	_check(false, "world exposes interaction %s" % id)


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	# Try each side because some objects sit against a wall.
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		player.global_position = Vector3(point.x, 0.05, point.z) + direction * 1.45
		player.velocity = Vector3.ZERO
		player.rotation.y = 0.0
		head.look_at(point)
		await physics_frame
		await physics_frame
		var hit := WorldInteractable.find_for_collider(ray.get_collider())
		if hit != null and hit.interactable_id == id and player.try_interact():
			return
	_check(false, "FPS ray activates %s" % id)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_freelancer_run: %s" % message)
