extends SceneTree

const MAIN := preload("res://game/app/app_root.tscn")
const Milestones := preload("res://game/app/session/run_milestones.gd")
const INTRO_ID := &"intro_dashboard_chispazo"
const SLEEP_FADE_WAIT_SECONDS := 12.0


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
	var creator: Control = ui.get_node("CharacterCreator")
	_check(creator.is_visible_in_tree() and not ui.has_node("IntroCinematic") and not title.visible,
		"a new game shows «Crea tu personaje» before the intro")
	creator.select_sex("female")
	creator.select_hair(1)
	creator.confirm()
	_check(creator.is_queued_for_deletion(), "confirming the look closes the creator")
	var intro: Control = ui.get_node("IntroCinematic")
	_check(intro.is_playing(), "new game plays the intro")
	var outfit: Dictionary = intro.get_node("%StageWorld").get_protagonist_outfit()
	_check(outfit["sex"] == "female" and outfit["hair"] == 1 and outfit["glasses"] == 1, "the chosen look reaches the intro")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.events.from_save({"last_day": 999, "active": []})
	_check(hud.visible and hud.get_balance() == -80, "new game shows the world and starts at -80")

	var phone: Control = ui.get_node("Phone")
	_press_action(&"open_phone")
	_check(phone.visible, "open_phone opens the real phone")
	_check(phone.get_contract_offers()[0]["id"] == INTRO_ID, "the intro offer appears on the phone")
	phone.linkedout_profile_submitted.emit()
	phone.contract_accept_requested.emit(INTRO_ID)
	_check(not ui.has_node("SawingMinigame"), "the intro contract does not start a meeting")
	_check(not ui.has_node("AserradorCinematic"), "the intro contract does not start S04")
	_check(flow.contracts.get_status(INTRO_ID) == &"active", "the intro contract opens directly, without a meeting")
	_check(flow.appointments.get_day(INTRO_ID) == -1, "the intro contract schedules no meeting")
	_check(phone.get_contracts()[0]["state"] == &"active", "the phone shows the intro project active")
	phone.request_close()

	await _interact(app, &"computer")
	var computer: Control = ui.get_node("ComputerScreen")
	_check(computer.visible and computer.is_session_running(), "the laptop opens the timing screen")
	for hit: int in range(20):
		computer.attempt_requested.emit(_zone_middle(computer), VibecodingSession.NO_CROSSING)
	_check(is_equal_approx(computer.get_progress(), 1.0), "twenty hits finish the intro project")
	_check(not computer.is_session_running(), "the final hit stops the session")
	computer.computer_close_requested.emit()
	_press_action(&"open_phone")
	phone.delivery_requested.emit(INTRO_ID)
	phone.delivery_requested.emit(INTRO_ID)
	_check(hud.get_balance() == 120, "delivery pays once and leaves 120 lucas")
	_check(hud.get_node("BalancePill/Row/Value").text == "120 lucas", "HUD formats 120 as '120 lucas'")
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
	_check(not ui.has_node("CharacterCreator"), "Continue does not show «Crea tu personaje»")
	_check(flow._milestones.protagonist_look.get("sex") == "female" and flow._milestones.protagonist_look.get("hair") == 1,
		"Continue restores the chosen protagonist look")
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
	var tracker: CanvasLayer = ui.get_node("MissionTracker")
	_check(not tracker.get_title_text().is_empty(), "Continue restores the active mission")
	var startup_snapshot: Dictionary = await _test_company(app)
	app.free()

	app = _open_game()
	title = app.presentation_mount.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await _test_startup_reload_and_ending(app, startup_snapshot)
	app.free()

	var broken := FileAccess.open(_save_path, FileAccess.WRITE)
	broken.store_string("corrupt save")
	broken.close()
	app = _open_game()
	flow = app.get_node("SessionFlow")
	title = app.presentation_mount.get_node("TitleMenu")
	_check(title.get_save_status() == &"READY", "the title offers Continue from the backup")
	_check(flow.session.save_service.get_checkpoint_source() == &"backup", "the title can identify the backup")
	app.free()
	broken = FileAccess.open(_save_path + SaveService.BACKUP_SUFFIX, FileAccess.WRITE)
	broken.store_string("corrupt backup")
	broken.close()
	app = _open_game()
	flow = app.get_node("SessionFlow")
	title = app.presentation_mount.get_node("TitleMenu")
	_check(title.get_save_status() == &"CORRUPT", "the title identifies a corrupt save")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(app.presentation_mount.get_node("CharacterCreator") as Control).confirm()
	intro = app.presentation_mount.get_node("IntroCinematic")
	_check(intro.is_playing(), "a new run after the previous one still opens with S01")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.events.from_save({"last_day": 999, "active": []})
	await _interact(app, &"bed")
	await process_frame
	_check(flow.session.save_service.get_status() == SaveService.Status.READY, "sleep replaces the corrupt save")
	# Take the promotion path without delivering a contract or building a team.
	flow.economy.credit(105000 - flow.economy.get_balance(), &"alternate_promotion_fixture")
	await _interact(app, &"door_startup")
	await _test_ending(app)
	app.free()
	await create_timer(0.5).timeout

	for suffix: String in ["", ".bak", ".tmp", ".corrupt"]:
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
	_check(milestones.completed_help.has(&"step_02_linkedout_crews"), "a version 1 milestone section keeps its legacy help ids")
	_check(milestones.get_mission_state().is_empty(), "a version 1 section has no mission snapshot")
	_check(not milestones.has_scene(Milestones.SCENE_RESIGNATION), "a version 1 section records no scene by itself; Continue marks S01")
	_check(not milestones.is_aserrador_unlocked(), "a version 1 save leaves S04 available")
	_check(milestones.protagonist_look.is_empty(), "a save without a chosen look keeps the default protagonist")


func _test_first_meeting(app: AppRoot) -> void:
	var ui := app.presentation_mount
	var flow := app.get_node("SessionFlow")
	_check(not ui.has_node("AserradorCinematic"), "sleep and Continue alone do not start S04")
	_press_action(&"open_phone")
	var phone: Control = ui.get_node("Phone")
	var offers: Array[Dictionary] = phone.get_contract_offers()
	_check(not offers.is_empty(), "day two supplies an offer for the first meeting")
	if offers.is_empty():
		return
	var project: StringName = offers[0]["id"]
	phone.contract_accept_requested.emit(project)
	_check(ui.get_node_or_null("AserradorCinematic") == null, "accepting schedules the meeting and does not play S04")
	_check(ui.get_node_or_null("SawingMinigame") == null, "accepting does not start the minigame")
	_check(flow.contracts.get_status(project) == &"offer", "without the meeting set the accept stays an offer")
	flow.session.save_service.save_now()
	phone.request_close()


func _finish_first_negotiation(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	_check(not flow.is_scene_completed(&"S05"), "Continue keeps an unfinished negotiation eligible")
	await _interact(app, &"bed")
	await process_frame


func _test_company(app: AppRoot) -> Dictionary:
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var hud: Control = ui.get_node("Hud")
	var hud_balance: Label = hud.get_node("BalancePill/Row/Value")
	var startup_door: Node3D = app.world_mount.find_child("StartupDoor", true, false)
	var enterprise_door: Node3D = app.world_mount.find_child("EnterpriseDoor", true, false)
	var startup_office: Node3D = app.world_mount.find_child("StartupOffice", true, false)

	_check(startup_door != null and not startup_door.open, "Startup door starts closed")
	_check(enterprise_door != null and not enterprise_door.open, "Enterprise door starts closed")
	_check(startup_office != null, "Startup office building exists in the world")
	if startup_office != null:
		_check(startup_office.find_children("OfficeStation*", "", true, false).is_empty(), "Startup building starts empty with no stations")
		_check(startup_office.find_child("Stairs", true, false) != null, "Startup building has stairs connecting both floors")
		var startup_rooms: Array[StringName] = []
		for room_node: Node in get_nodes_in_group(&"world_room"):
			var rid: StringName = room_node.room_id
			if String(rid).begins_with("startup_"):
				startup_rooms.append(rid)
		_check(startup_rooms.any(func(r: StringName) -> bool: return String(r).begins_with("startup_f0_")), "Startup building has floor 0 rooms")
		_check(startup_rooms.any(func(r: StringName) -> bool: return String(r).begins_with("startup_f1_")), "Startup building has floor 1 rooms")

	# 1. Door gate 4.999 vs 5.000 + S06 milestone once + currency presentation.
	flow.economy.credit(4879, &"startup_fixture")
	_check(flow.economy.get_balance() == 4999, "fixture leaves exactly 4999 lucas before Startup gate")
	_check(hud_balance.text == "4,999 palos", "4999 never rounds to 5 palos in HUD (got '%s')" % hud_balance.text)
	await _interact(app, &"door_startup")
	_check(flow.progression.get_stage() == &"freelancer", "4999 does not open Startup")
	_check(flow.economy.get_balance() == 4999, "rejected Startup gate charges nothing")
	_check(startup_door != null and not startup_door.open, "Startup door stays closed at 4999")
	_check(flow._prompt.visible and flow._prompt.text == "Necesitas 5 palos", "Startup gate prompt shows 'Necesitas 5 palos' (got '%s')" % flow._prompt.text)
	_check(not flow._milestones.has_scene(Milestones.SCENE_STARTUP), "S06 does not trigger when Startup gate fails")

	flow.economy.credit(1, &"startup_threshold")
	_check(hud_balance.text == "5 palos", "5000 formats as '5 palos' in HUD (got '%s')" % hud_balance.text)
	await _interact(app, &"door_startup")
	_check(flow.progression.get_stage() == &"startup", "5000 buys Startup")
	_check(flow.economy.get_balance() == 0, "Startup charges exactly 5000 and leaves 0")
	_check(hud_balance.text == "0 lucas", "0 formats as '0 lucas' in HUD (got '%s')" % hud_balance.text)
	_check(startup_door != null and startup_door.open, "Startup door opens after promotion")
	_check(enterprise_door != null and not enterprise_door.open, "Enterprise door stays closed in Startup")
	_check(flow._milestones.has_scene(Milestones.SCENE_STARTUP), "Startup promotion records narrative milestone S06")

	# Repeat door interaction must not charge again or duplicate S06.
	flow.economy.credit(1000, &"equipment_fixture")
	var player_ref: FpsController = app.world_mount.get_node("FpsController")
	player_ref.interaction_triggered.emit(&"door_startup", &"door", startup_door)
	_check(flow.economy.get_balance() == 1000, "re-interacting with Startup door charges nothing")
	_check(flow._milestones.completed_scenes.count(Milestones.SCENE_STARTUP) == 1, "S06 is persisted only once")

	# Enterprise stays closed during Startup.
	await _interact(app, &"door_enterprise")
	_check(flow.progression.get_stage() == &"startup", "Enterprise door cannot be opened in Startup without 100 palos")
	_check(enterprise_door != null and not enterprise_door.open, "Enterprise door remains closed")
	_check(flow._prompt.visible and flow._prompt.text == "Necesitas 100 palos", "Enterprise prompt shows 'Necesitas 100 palos' (got '%s')" % flow._prompt.text)

	# 2. Hiring is blocked until a station is bought in Ntronix and placed in Startup.
	_press_action(&"open_phone")
	var phone: Control = ui.get_node("Phone")
	var team_before_station: Dictionary = phone.get_team()
	_check(int(team_before_station["hire_slots"]) == 0 and int(team_before_station["free_stations"]) == 0, "Crews has no hire slots before placing a station")
	var initial_candidates: Array = team_before_station["candidates"]
	_check(not initial_candidates.is_empty(), "Startup shows candidates in Crews")
	if not initial_candidates.is_empty():
		phone.hire_requested.emit(initial_candidates[0]["id"])
		_check(phone.get_team()["employees"].is_empty(), "hiring is refused while Startup has no placed station")
	phone.request_close()

	# Ntronix stays locked until m03 (Consumismo básico) ends, and this run never plays the
	# tutorial missions. Resume the way a save without mission state does: at the mission
	# that matches the Startup stage, with the earlier ones completed.
	flow._milestones.set_mission_state({})
	flow._mission_manager.restore_or_bootstrap()
	_check(flow._mission_manager.get_completed_missions().has(&"m03_basic_consumerism"), "the shop tutorial is behind a Startup run")
	# This run drives the shop and the stations, not the m09 briefings (T-512):
	# read them so no briefing takes the view from the FPS interactions.
	for task: MissionTaskData in flow._mission_manager.get_current_mission().tasks:
		if not task.briefing_steps.is_empty():
			flow._mission_manager.acknowledge_briefing(task)
	await _interact(app, &"shop_ntronix")
	var shop: Control = ui.get_node("SellPanel")
	_check(shop.visible, "the Ntronix counter opens the sell panel")
	flow._purchase_item(&"ntronix", &"computer_basic_laptop")
	_check(flow.economy.get_balance() == 700, "Ntronix sells the real catalog computer")
	shop.close_requested.emit()

	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	var station_marker: Marker3D = null
	var station_room: StringName = &""
	for marker: Marker3D in get_nodes_in_group(&"world_station_slot"):
		var room_id: StringName = marker.get_meta(&"room_id")
		if not String(room_id).begins_with("startup_"):
			continue
		station_marker = marker
		station_room = room_id
		var point := marker.global_position + Vector3.UP * 0.45
		await _aim_and_interact(player, point, &"station_slot")
		break
	var stations: Array[Dictionary] = flow.company.get_stations()
	_check(stations.size() == 2, "a purchased computer can be placed in Startup")
	if stations.size() != 2:
		return {}
	var station: StringName = stations[1]["id"]
	var tool_purchase_day: int = flow.session.clock.get_day()
	_press_action(&"open_phone")
	_check(station_marker != null and not station_marker.find_children("OfficeStation*", "", false, false).is_empty(), "placing a computer spawns OfficeStation in Startup")
	_check(int(phone.get_team()["hire_slots"]) == 1 and int(phone.get_team()["free_stations"]) == 1, "placing a station enables 1 hire slot in Crews")
	phone.tool_change_requested.emit(station, 0)
	_check(flow.company.get_tool_tier(station) == 1, "phone level 0 activates tier I subscription")
	phone.tool_change_requested.emit(station, 2)
	_check(flow.company.get_tool_tier(station) == 3, "Startup unlocks tier III subscription (Vibex)")
	phone.tool_change_requested.emit(station, 3)
	_check(flow.company.get_tool_tier(station) == 3, "tier IV remains locked until Enterprise")
	var candidates: Array[Dictionary] = phone.get_team()["candidates"]
	if candidates.is_empty():
		return {}
	phone.hire_requested.emit(candidates[0]["id"])
	var employees: Array[Dictionary] = phone.get_team()["employees"]
	_check(employees.size() == 1, "Crews hires an employee for the placed station")
	if employees.is_empty():
		return {}
	var employee_id: StringName = employees[0]["id"]
	var employee_salary: int = int(employees[0]["salary"])
	var offers: Array[Dictionary] = phone.get_contract_offers()
	_check(not offers.is_empty(), "day supplies real contract offers")
	if offers.is_empty():
		return {}
	var chosen_offer: Dictionary = offers[0]
	for candidate_offer: Dictionary in offers:
		if int(candidate_offer.get("work_units", 9999)) < int(chosen_offer.get("work_units", 9999)):
			chosen_offer = candidate_offer
	var project: StringName = chosen_offer["id"]
	phone.contract_accept_requested.emit(project)
	_check(not ui.has_node("AserradorCinematic"), "a new meeting after Continue does not replay S04")
	_check(not ui.has_node("SawingMinigame"), "a new meeting after Continue does not replay S05")
	_check(flow.contracts.get_status(project) == &"offer", "the street scene still refuses without the meeting set")
	flow.contracts.schedule_offer(project, flow.session.clock.get_day())
	flow.appointments.schedule(project, flow.session.clock.get_day(), &"startup")
	flow.contracts.open_project(project, flow.session.clock.get_day())
	flow.appointments.finish(project)
	flow._refresh_contract(project, flow.contracts.get_status(project))
	phone.assign_requested.emit(employee_id, project)
	var assigned := false
	for entry: Dictionary in flow.company.get_employees():
		if entry["id"] == employee_id and entry["project_id"] == project:
			assigned = true
	_check(assigned, "assigning the hired employee gives it the project")
	phone.request_close()

	# 3. Distraction controlled by the player's current 3D room (Area3D -> SessionFlow -> CompanyState).
	flow.company.set_distraction_roll(func(_chance: float) -> bool: return true)
	await _move_player_outside_rooms(player)
	_check(flow.company.get_player_room() == &"", "player outside Startup reports empty room to CompanyState")
	flow.session.clock.advance(60.0)   # 08:00 -> 10:00 (processes 09:00-10:00 unobserved hour)
	var work_after_distracted: float = flow.contracts.get_work_done(project)
	_check(work_after_distracted > 0.0, "distracted employee still produces at reduced rate")
	_check(flow.company.get_employees()[0]["status"] == CompanyState.STATUS_DISTRACTED, "unobserved employee becomes distracted when roll triggers")

	await _move_player_to_room(player, station_room)
	_check(flow.company.get_player_room() == station_room, "entering Startup room Area3D passes room id to CompanyState")
	_check(flow.company.get_employees()[0]["status"] == CompanyState.STATUS_DISTRACTED, "entering the room alone does not startle the employee")
	_check(flow.company.startle_employee(employee_id), "walking up startles the employee")
	if not flow.company.employee_startled.is_connected(flow._on_employee_startled):
		flow._on_employee_startled(employee_id)
	_check(flow.company.get_employees()[0]["status"] == CompanyState.STATUS_WORKING, "the startle clears distraction")
	_check(flow._milestones.has_scene(Milestones.SCENE_OFFICE_PRETENDS), "catching a distracted employee records milestone S07")
	flow.session.clock.advance(30.0)   # 10:00 -> 11:00 (observed hour, even with forced roll = true)
	var observed_delta: float = flow.contracts.get_work_done(project) - work_after_distracted
	_check(flow.company.get_employees()[0]["status"] == CompanyState.STATUS_WORKING, "observed employee cannot get distracted")
	_check(observed_delta > work_after_distracted * 5.0, "observed output (%.2f) greatly exceeds distracted output (%.2f)" % [observed_delta, work_after_distracted])

	await _move_player_outside_rooms(player)
	_check(flow.company.get_player_room() == &"", "leaving Startup room clears player room in CompanyState")
	flow.company.set_distraction_roll(func(_chance: float) -> bool: return false)

	# 4 & 5. Employee completes the ENTIRE contract autonomously (without touching laptop)
	# and day transitions charge payroll + 5-day tool renewals exactly once per day.
	flow.economy.credit(5000, &"payroll_buffer")
	var delivered_autonomous := false
	var target_day: int = tool_purchase_day + CompanyState.RENEWAL_DAYS
	while flow.session.clock.get_day() < target_day:
		flow.session.clock.advance(GameClock.REAL_SECONDS_PER_DAY)
		if not delivered_autonomous and flow.contracts.get_status(project) == ContractsState.STATUS_READY:
			_check(flow.contracts.get_work_done(project) >= flow.contracts.get_work_required(project), "assigned employee completed 100%% of the contract autonomously")
			_check(not ui.get_node("ComputerScreen").visible, "autonomous completion required no laptop interaction")
			var before_delivery: int = flow.economy.get_balance()
			var agreed_price: int = flow.contracts.get_agreed_price(project)
			_press_action(&"open_phone")
			phone.delivery_requested.emit(project)
			phone.delivery_requested.emit(project)
			_check(flow.economy.get_balance() == before_delivery + agreed_price, "delivering autonomously finished contract pays once")
			var expected_reply := "Pago recibido: %s." % CurrencyFormat.format(agreed_price)
			var saw_reply := false
			for msg: Dictionary in phone.get_chat_messages():
				if String(msg.get("body", "")).contains(expected_reply):
					saw_reply = true
					break
			_check(saw_reply, "delivery chat reply uses normalized currency ('%s')" % expected_reply)
			phone.request_close()
			delivered_autonomous = true

		var before_sleep: int = flow.economy.get_balance()
		var next_day: int = flow.session.clock.get_day() + 1
		var expected_charge: int = employee_salary
		if next_day == 6:
			expected_charge += 80   # Home laptop Tier I 5-day renewal (day 1 + 5 = day 6)
		if next_day == target_day:
			expected_charge += 300  # Startup station Tier III 5-day renewal (day 4 + 5 = day 9)
		await _interact(app, &"bed")
		await process_frame
		_check(flow.session.clock.get_day() == next_day, "sleep advances to day %d" % next_day)
		_check(flow.economy.get_balance() == before_sleep - expected_charge, "day %d charges payroll + due renewals exactly once (expected delta -%d, got %d)" % [next_day, expected_charge, flow.economy.get_balance() - before_sleep])
		# Replaying advance_day on the same day must never double-charge.
		flow.company.advance_day(next_day)
		_check(flow.economy.get_balance() == before_sleep - expected_charge, "replaying day %d settlement charges nothing" % next_day)

	_check(delivered_autonomous, "employee completed an entire contract autonomously before day %d" % target_day)
	flow.company.set_distraction_roll(Callable())
	return {
		"day": flow.session.clock.get_day(),
		"balance": flow.economy.get_balance(),
		"station_room": station_room,
	}


func _test_startup_reload_and_ending(app: AppRoot, snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	var flow := app.get_node("SessionFlow")
	var startup_door: Node3D = app.world_mount.find_child("StartupDoor", true, false)
	var enterprise_door: Node3D = app.world_mount.find_child("EnterpriseDoor", true, false)
	var startup_office: Node3D = app.world_mount.find_child("StartupOffice", true, false)

	_check(flow.session.clock.get_day() == int(snapshot["day"]), "Continue restores Startup day")
	_check(flow.economy.get_balance() == int(snapshot["balance"]), "Continue does not double-charge payroll or tool renewals")
	flow.company.advance_day(flow.session.clock.get_day())
	_check(flow.economy.get_balance() == int(snapshot["balance"]), "re-settling day after Continue charges nothing")
	_check(flow.progression.get_stage() == &"startup", "Continue preserves Startup stage")
	_check(startup_door != null and startup_door.open, "Continue keeps Startup door open")
	_check(enterprise_door != null and not enterprise_door.open, "Continue keeps Enterprise door closed in Startup")
	_check(flow._milestones.has_scene(Milestones.SCENE_STARTUP), "Continue preserves S06 milestone")
	_check(flow._milestones.has_scene(Milestones.SCENE_OFFICE_PRETENDS), "Continue preserves S07 milestone")
	_check(startup_office != null and not startup_office.find_children("OfficeStation*", "", true, false).is_empty(), "Continue restores placed OfficeStation in Startup")

	# Enterprise stays closed even at 99.999 lucas.
	var balance_now: int = flow.economy.get_balance()
	if balance_now < 99999:
		flow.economy.credit(99999 - balance_now, &"enterprise_gate_fixture")
	await _interact(app, &"door_enterprise")
	_check(flow.progression.get_stage() == &"startup", "99999 does not open Enterprise")
	_check(enterprise_door != null and not enterprise_door.open, "Enterprise door stays closed at 99999")
	_check(flow._prompt.visible and flow._prompt.text == "Necesitas 100 palos", "Enterprise gate shows 'Necesitas 100 palos' at 99999")

	await _test_ending(app)


func _move_player_to_room(player: CharacterBody3D, room_id: StringName) -> void:
	for room_node: Node in get_nodes_in_group(&"world_room"):
		if room_node.room_id != room_id:
			continue
		var volume := room_node.get_node_or_null("Volume") as CollisionShape3D
		var center: Vector3 = volume.global_position if volume != null else (room_node as Node3D).global_position
		player.global_position = Vector3(center.x, center.y - 0.5, center.z)
		player.velocity = Vector3.ZERO
		await physics_frame
		await physics_frame
		return
	_check(false, "world exposes room %s" % room_id)


func _move_player_outside_rooms(player: CharacterBody3D) -> void:
	player.global_position = Vector3(0.0, 0.05, 8.0)
	player.velocity = Vector3.ZERO
	await physics_frame
	await physics_frame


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
	# T-130 (A01-011): the bed ignores a new sleep while the previous fade runs, so a
	# scripted night waits for the fade like a player would.
	if id == &"bed":
		await _wait_for_sleep_fade(app)
	# The lying animation freezes look and interaction until the fade wakes the player.
	# The domain transition is already done, so the test wakes the player early.
	if player.is_lying():
		player.wake_up()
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


func _wait_for_sleep_fade(app: AppRoot) -> void:
	var flow := app.get_node("SessionFlow")
	var waited := 0.0
	while flow._fade_running and waited < SLEEP_FADE_WAIT_SECONDS:
		await create_timer(0.1).timeout
		waited += 0.1
	_check(not flow._fade_running, "the previous sleep fade ends before the bed is used again")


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


## Middle of the zone the laptop shows now. The zone moves after every hit
## (19_state_modifiers.md, section 4), so a fixed position stops hitting.
func _zone_middle(computer: Control) -> float:
	var zone: Vector2 = computer.get_zone()
	return (zone.x + zone.y) * 0.5


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_freelancer_run: %s" % message)
