extends SceneTree

const MAIN := preload("res://game/app/main.tscn")
const Milestones := preload("res://game/app/session/run_milestones.gd")
const INTRO_ID := &"intro_dashboard_chispazo"
const MEETING_HELP := &"step_07_first_meeting"

var _failures := 0
var _save_path := "user://freelancer_integration_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_legacy_milestones()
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
	phone.linkedout_profile_submitted.emit()
	var day_one_meetings: Array[StringName] = []
	flow.contracts.meeting_requested.connect(day_one_meetings.append)
	phone.contract_accept_requested.emit(INTRO_ID)
	_check(day_one_meetings.is_empty(), "accepting on day one does not request a client meeting")
	_check(not ui.has_node("AserradorCinematic"), "accepting on day one does not start S04")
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
	await _test_first_meeting(app)
	app.free()

	app = _open_game()
	title = app.presentation_mount.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await _finish_first_negotiation(app)
	app.free()

	app = _open_game()
	flow = app.get_node("SessionFlow")
	ui = app.presentation_mount
	title = ui.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	var tutorial: Control = ui.get_node("TutorialHelp")
	_check(tutorial.is_help_done(MEETING_HELP), "Continue remembers the first meeting help")
	_check(tutorial.is_help_done(&"step_02_linkedout_crews"), "Continue remembers the profile tutorial")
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
	_check(intro.is_playing(), "a new run after the previous one still opens with S01")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	await _interact(app, &"bed")
	await process_frame
	_check(flow.session.save_service.get_status() == SaveService.Status.READY, "sleep replaces the corrupt save")
	# Take the promotion path without delivering a contract or building a team.
	flow.economy.credit(105000 - flow.economy.get_balance(), &"alternate_promotion_fixture")
	await _interact(app, &"door_startup")
	await _test_ending(app)
	app.free()
	await create_timer(0.5).timeout

	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_freelancer_run: freelancer, sleep and Continue, first meeting, Startup, Enterprise ending")
	quit(0 if _failures == 0 else 1)


func _test_legacy_milestones() -> void:
	var milestones := Milestones.new()
	var restored := milestones.from_save({
		"profile_submitted": true,
		"completed_help": [&"step_02_linkedout_crews"],
	})
	_check(restored and milestones.profile_submitted, "a version 1 milestone section loads its profile")
	_check(milestones.completed_help.has(&"step_02_linkedout_crews"), "a version 1 milestone section loads tutorial progress")
	_check(milestones.has_scene(Milestones.SCENE_RESIGNATION), "a version 1 save infers the introduction was seen")
	_check(not milestones.is_aserrador_unlocked(), "a version 1 save leaves S04 available")


func _test_first_meeting(app: AppRoot) -> void:
	var ui := app.presentation_mount
	_check(not ui.has_node("AserradorCinematic"), "sleep and Continue alone do not start S04")
	_press_action(&"open_phone")
	var phone: Control = ui.get_node("Phone")
	var offers: Array[Dictionary] = phone.get_contract_offers()
	_check(not offers.is_empty(), "day two supplies an offer for the first meeting")
	if offers.is_empty():
		return
	var project: StringName = offers[0]["id"]
	phone.contract_accept_requested.emit(project)
	var story := ui.get_node_or_null("AserradorCinematic")
	_check(story != null, "the first meeting after sleep starts S04")
	if story == null:
		return
	var player := app.world_mount.get_node("FpsController") as FpsController
	_check(story.is_playing() and not player.input_enabled, "S04 runs with player input disabled")
	phone.request_close()
	phone.contract_accept_requested.emit(project)
	_check(not player.input_enabled, "a duplicate acceptance and phone close leave S04 in control")
	for beat: int in range(story.get_beat_count() + 1):
		story.skip_beat()

	var negotiation := ui.get_node_or_null("SawingMinigame")
	_check(negotiation != null, "finishing S04 starts S05 in the same meeting")
	if negotiation == null:
		return
	_check(negotiation.is_running() and not player.input_enabled, "S05 runs with player input disabled")
	var tutorial: Control = ui.get_node("TutorialHelp")
	_check(tutorial.get_current_help() == MEETING_HELP, "the negotiation shows its contextual help")
	negotiation.cancel_meeting()
	_check(player.input_enabled and not tutorial.is_help_done(MEETING_HELP), "cancelling leaves S05 unfinished")
	await _interact(app, &"bed")
	await process_frame


func _finish_first_negotiation(app: AppRoot) -> void:
	var ui := app.presentation_mount
	var tutorial: Control = ui.get_node("TutorialHelp")
	_check(not tutorial.is_help_done(MEETING_HELP), "Continue keeps an unfinished negotiation eligible")
	_press_action(&"open_phone")
	var phone: Control = ui.get_node("Phone")
	var offers: Array[Dictionary] = phone.get_contract_offers()
	_check(not offers.is_empty(), "the next day supplies an offer to retry S05")
	if offers.is_empty():
		return
	phone.contract_accept_requested.emit(offers[0]["id"])
	_check(not ui.has_node("AserradorCinematic"), "Continue remembers S04 even when S05 was cancelled")
	var negotiation := ui.get_node_or_null("SawingMinigame")
	_check(negotiation != null and negotiation.is_running(), "the next meeting retries S05")
	if negotiation == null:
		return
	negotiation.advance(60.0)
	var player := app.world_mount.get_node("FpsController") as FpsController
	_check(player.input_enabled and tutorial.is_help_done(MEETING_HELP), "S05 returns control and completes its help")
	await _interact(app, &"bed")
	await process_frame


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
	_check(not app.presentation_mount.has_node("AserradorCinematic"), "a new meeting after Continue does not replay S04")
	_check(not app.presentation_mount.has_node("SawingMinigame"), "a new meeting after Continue does not replay S05")
	phone.assign_requested.emit(employees[0]["id"], project)
	phone.request_close()

	flow.session.clock.advance(90.0)
	_check(flow.contracts.get_work_done(project) > 0.0, "the employee produces as the world clock advances")
	var before_payroll: int = flow.economy.get_balance()
	await _interact(app, &"bed")
	await process_frame
	_check(flow.economy.get_balance() == before_payroll - int(employees[0]["salary"]), "sleep processes payroll once")

	await _test_ending(app)


func _test_ending(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	flow.economy.credit(100000 - flow.economy.get_balance(), &"enterprise_fixture")
	await _interact(app, &"door_enterprise")
	_check(flow.progression.get_stage() == &"enterprise", "100000 buys Enterprise")
	var promotion_day: int = flow.session.clock.get_day()
	flow.session.clock.from_save({"day": promotion_day + 13, "elapsed": 0.0})
	_check(not app.presentation_mount.has_node("EndingSequence"), "the ending is hidden on Enterprise day 13")
	await _interact(app, &"bed")
	var ending := app.presentation_mount.get_node_or_null("EndingSequence")
	_check(ending != null and ending.get_current_screen() == &"news", "Enterprise day 14 opens with the Admiria news")
	var player := app.world_mount.get_node("FpsController") as FpsController
	_check(not player.input_enabled, "the ending locks player input")
	_check(flow.progression.is_ending_triggered(), "the ending milestone was recorded")
	await process_frame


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
	var player := app.world_mount.get_node("FpsController") as FpsController
	# The clock advances at bedtime. Wait for the visual wake-up before aiming again.
	while player.is_lying():
		await process_frame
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
