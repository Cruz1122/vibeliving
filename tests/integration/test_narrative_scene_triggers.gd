extends SceneTree
## Headless integration test of the narrative scene triggers (#154) through the
## real main scene, the real save file and Continue. Spec:
## `game/content/narrative/scene_triggers.md`.
##
##   godot --headless --path . -s res://tests/integration/test_narrative_scene_triggers.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PHYSICAL_MAIN := preload("res://game/app/main.tscn")
const SessionContent := preload("res://game/app/session/session_content.gd")
const FREELANCER_01 := preload("res://game/content/contracts/freelancer/freelancer_01.tres")
const INTRO_ID := &"intro_dashboard_chispazo"
const LEGACY_HELP := &"step_01_movement_phone"


## A save provider that returns a fixed section, to write a file in the shape
## of an older build with the real SaveService.
class FixedSection:
	extends RefCounted
	var data: Dictionary

	func _init(section: Dictionary) -> void:
		data = section

	func to_save() -> Dictionary:
		return data

	func from_save(section: Dictionary) -> bool:
		data = section
		return true


var _failures := 0
var _save_path := "user://narrative_triggers_%d.save" % OS.get_process_id()
var _meeting_requests := 0
var _next_offer := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_remove_save()
	_test_meeting_lines()
	await _test_new_run_and_reload()
	await _test_first_meeting()
	await _test_office_negotiations()
	await _test_office_and_ending()
	await _test_legacy_section()
	# Let queued frees and the deferred autosave of the last session finish.
	await create_timer(0.5).timeout
	_remove_save()
	if _failures == 0:
		print("PASS test_narrative_scene_triggers: scenes, saves and negotiations in all venues")
	quit(0 if _failures == 0 else 1)


## S01-S03 on day 1, the gate that keeps S04 locked before any sleep, and the
## scene and help records surviving the sleep save and Continue.
func _test_new_run_and_reload() -> void:
	var app := _open_game()
	var flow := app.get_node("SessionFlow")
	flow.company.set_run_seed(1337)
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	var hud: Control = ui.get_node("Hud")
	var tracker: CanvasLayer = ui.get_node("MissionTracker")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	# New games show «Crea tu personaje» before the intro (default look).
	(ui.get_node("CharacterCreator") as Control).confirm()
	var intro: Control = ui.get_node("IntroCinematic")
	_check(intro.is_playing() and not flow.is_scene_completed(&"S01"), "a new game plays S01")
	_check(not hud.visible, "the HUD is hidden while S01 plays")
	intro.cinematic_finished.emit(&"intro_resignation")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame
	_check(flow.is_scene_completed(&"S01") and hud.visible, "S01 ends once and control returns in the house")
	_check(tracker.get_title_text() == "Primeros pasos (o eso dicen)", "the first mission follows S01")
	_check(tracker.get_task_rows().size() == 6, "the first mission shows its six tasks, the inventory step included")

	var phone: Control = ui.get_node("Phone")
	_press_action(&"open_phone")
	_check(phone.visible, "the phone opens after S01")
	_check(not flow.is_scene_completed(&"S02"), "S02 waits for the profile")
	phone.linkedout_profile_submitted.emit()
	_check(flow.is_scene_completed(&"S02"), "sending the profile with an offer in Mensajes completes S02")

	phone.contract_accept_requested.emit(INTRO_ID)
	_check(_meeting_requests == 0, "the intro contract opens without asking for a meeting")
	_check(flow.contracts.get_status(INTRO_ID) == &"active", "the intro contract opens directly")
	_check(not ui.has_node("AserradorCinematic") and phone.visible, "no S04 before the first sleep")
	_check(not flow.is_scene_completed(&"S04"), "El Aserrador stays locked on day 1")
	flow.contracts.add_work(INTRO_ID, 1000.0)
	_check(not flow.is_scene_completed(&"S03"), "S03 waits for the delivery")
	phone.delivery_requested.emit(INTRO_ID)
	_check(flow.is_scene_completed(&"S03"), "the paid first delivery records S03")
	phone.request_close()

	await _interact(app, &"bed")
	await process_frame
	_check(flow.session.clock.get_day() == 2, "sleep starts day 2")
	_check(FileAccess.file_exists(_save_path), "sleep writes the save")
	app.free()

	app = _continue_game()
	flow = app.get_node("SessionFlow")
	ui = app.presentation_mount
	tracker = ui.get_node("MissionTracker")
	for scene: StringName in [&"S01", &"S02", &"S03"]:
		_check(flow.is_scene_completed(scene), "Continue keeps %s completed" % scene)
	_check(not flow.is_scene_completed(&"S04"), "Continue keeps S04 pending")
	_check(not ui.has_node("IntroCinematic"), "Continue does not replay S01")
	_check(tracker.get_title_text() == "Primeros pasos (o eso dicen)", "Continue restores the active mission")
	app.free()


## S04 unlocks the first face-to-face negotiation. S05 persists after the player wins.
func _test_first_meeting() -> void:
	var app := _continue_game(PHYSICAL_MAIN)
	var flow := app.get_node("SessionFlow")
	flow.company.set_run_seed(1337)
	var ui := app.presentation_mount
	var hud: Control = ui.get_node("Hud")
	var player: FpsController = app.world_mount.get_node("FpsController")
	var house: Node3D = flow._world.get_node("House")
	var door: Node3D = house.find_child("EntranceDoor", true, false)
	_check(not door.is_open, "the front door starts closed")
	await physics_frame
	var table: Node3D = flow._place_meeting_piece(&"mesa_reuniones",
		house.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.30, 0.115, 0.0)))
	var chair: Node3D = flow._place_meeting_piece(&"silla",
		house.global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0.80, 0.115, 0.25)))
	flow._place_meeting_piece(&"silla",
		house.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.40, 0.115, 0.25)))
	_check(is_instance_valid(table) and is_instance_valid(chair), "the meeting uses placed furniture")

	var first := _add_offer(flow)
	flow._phone.contract_accept_requested.emit(first)
	_check(flow.appointments.get_day(first) == flow.session.clock.get_day() + 1, "accepting books the next day")
	flow._begin_sleep()
	var story: Control = ui.get_node_or_null("AserradorCinematic")
	_check(story != null and story.is_playing(), "sleeping before the first meeting plays S04")
	if story == null:
		app.free()
		return
	_check(not hud.visible and not player.input_enabled, "S04 blocks the player")
	story.cinematic_finished.emit(&"aserrador_story")
	story.cinematic_finished.emit(&"aserrador_story")
	await process_frame
	_check(flow.is_scene_completed(&"S04"), "S04 unlocks El Aserrador and returns control")

	var sit: WorldInteractable
	for target: WorldInteractable in chair.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == &"sit":
			sit = target
			break
	player.sit_at(sit.get_meta(&"seat_pose"), 1.15, null, chair)
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	flow._advance_client_visit()
	var visitor: CharacterBody3D = flow._client_visits.visitor
	_check(visitor != null and not visitor.call(&"has_reached"), "the appointment spawns a walking client")
	if visitor == null:
		app.free()
		return
	var street := visitor.global_position
	await _walk_visitor(visitor, true)
	_check(visitor.call(&"is_seated"), "the client walks inside and sits")
	_check(door.is_open and street.distance_to(visitor.global_position) > 5.0, "the client opens the closed door on the way in")
	_check(not visitor.call(&"reserves", chair), "the client leaves the player's chair free")
	_check(ui.get_node_or_null("SawingMinigame") == null, "only interacting starts the negotiation")

	player.look_at_world(visitor.global_position + Vector3.UP * 0.95)
	await physics_frame
	await physics_frame
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	e.pressed = true
	root.push_input(e)
	var sawing: Control = ui.get_node_or_null("SawingMinigame")
	_check(sawing != null and sawing.is_running(), "E while looking at the seated client starts S05")
	if sawing == null:
		app.free()
		return
	sawing.meeting_cancelled.emit(StringName("negotiation:%s" % first), &"test")
	await process_frame
	_check(flow.appointments.get_state(first) == Appointments.STATE_SCHEDULED, "cancelling leaves the negotiation available")
	_check(not flow.is_scene_completed(&"S05"), "cancelling leaves S05 pending")
	player.stand_up()
	await _aim_and_interact(player, visitor.global_position + Vector3.UP * 0.95, &"client_visit")
	sawing = ui.get_node_or_null("SawingMinigame")
	_check(sawing != null and sawing.is_running(), "a standing player can start the same negotiation by looking")
	if sawing == null:
		app.free()
		return
	for index in flow.aserrador_meeting.get_phrase_count():
		flow.aserrador_meeting.resolve_phrase(index, true)
	door._set_open(false)
	sawing.meeting_finished.emit(StringName("negotiation:%s" % first), 3, 0)
	_check(flow.is_scene_completed(&"S05") and player.input_enabled and hud.visible, "winning S05 returns control")
	_check(flow.appointments.get_state(first) == Appointments.STATE_RESOLVED, "the appointment closes")
	_check(flow.contracts.get_status(first) == ContractsState.STATUS_ACTIVE, "winning opens the project")
	# Two chairs facing the table (X-D3) now seat the client at the table, not at the
	# desk chair, so the way out is longer and the player stands on it. This walk runs
	# without the physics step that reroutes around a blocked exit, so the player
	# stops colliding with the visitor for its duration.
	var player_layer := player.collision_layer
	player.collision_layer = 0
	await _walk_visitor(visitor, false)
	player.collision_layer = player_layer
	_check(not is_instance_valid(flow._client_visits.visitor), "the client stands and returns to the street")
	_check(door.is_open, "the client opens the door again on the way out")
	flow._begin_sleep()
	await process_frame
	app.free()
	app = _continue_game()
	flow = app.get_node("SessionFlow")
	_check(flow.is_scene_completed(&"S04") and flow.is_scene_completed(&"S05"), "Continue keeps S04 and S05")
	app.free()


func _walk_visitor(visitor: CharacterBody3D, arriving: bool) -> void:
	visitor.set_physics_process(false)
	for index in 650:
		if not is_instance_valid(visitor) or visitor.is_queued_for_deletion():
			break
		if arriving and (visitor.call(&"is_seated") or visitor.call(&"gave_up_seat")):
			break
		var before := visitor.global_position
		visitor.call(&"advance", 0.12)
		_check(before.distance_to(visitor.global_position) <= 0.30, "each client step is continuous")
		if index % 4 == 0:
			await physics_frame
	await process_frame
	if is_instance_valid(visitor):
		visitor.set_physics_process(true)


func _test_office_negotiations() -> void:
	var app := _continue_game(PHYSICAL_MAIN)
	var flow := app.get_node("SessionFlow")
	flow.company.set_run_seed(1337)
	var ui := app.presentation_mount
	var player: FpsController = app.world_mount.get_node("FpsController")
	var day: int = flow.session.clock.get_day()
	flow.economy.credit(150000, &"meeting_fixture")
	var project := _add_offer(flow)
	var scope_request: ScopeChanges.ScopeChangeRequest
	for stage: StringName in [&"startup", &"enterprise"]:
		_check(flow.progression.try_promote(stage, day), "promote to %s" % stage)
		flow._sync_doors()
		var door: Node3D = flow._world.office_entrance(stage)
		_check(not door.is_open, "%s starts with its door closed" % stage)
		if stage == &"startup":
			var places: Array[StringName] = [stage]
			_check(flow.furnish_meetings(places)["ok"], "Startup has meeting furniture")
		else:
			var office: Node3D = flow._world.get_node("EnterpriseOffice")
			var center := office.to_global(Vector3(0.8, 3.50, 2.45))
			flow._place_meeting_piece(&"mesa_reuniones", Transform3D(Basis.IDENTITY, center))
			for side: float in [-1.0, 1.0]:
				var facing := Basis(Vector3.UP, -side * PI * 0.5)
				flow._place_meeting_piece(&"silla", Transform3D(facing, center + Vector3.RIGHT * side * 2.25))
		await physics_frame
		if stage == &"startup":
			_check(flow.contracts.schedule_offer(project, day - 1), "Startup has an acquisition to negotiate")
			flow.appointments.schedule(project, day - 1, stage)
			flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
			flow._advance_client_visit()
		else:
			project = _add_offer(flow)
			_check(flow.contracts.accept(project, day), "Enterprise has an active project")
			var work: float = flow.contracts.get_work_required(project)
			flow.contracts.add_work(project, work * 0.45)
			flow.scope_changes._roll = func(_chance: float) -> bool: return true
			var requests: Array[ScopeChanges.ScopeChangeRequest] = flow.scope_changes.roll_day(day + 1, true)
			_check(not requests.is_empty(), "Enterprise has a scope change to negotiate")
			if requests.is_empty():
				break
			scope_request = requests[0]
			flow._phone.change_request_negotiate_requested.emit(scope_request.get_id())
		_check(ui.get_node_or_null("SawingMinigame") == null, "%s waits for the client interaction" % stage)
		var visitor: CharacterBody3D = flow._client_visits.visitor
		_check(is_instance_valid(visitor), "%s visitor starts walking from the street" % stage)
		if not is_instance_valid(visitor):
			break
		await _walk_visitor(visitor, true)
		_check(visitor.call(&"is_seated") and door.is_open, "%s client opens the door and sits (at %s)" % [
			stage, visitor.global_position,
		])
		if not visitor.call(&"is_seated"):
			print(stage, " route ", visitor.get("_route"), ", cursor ", visitor.get("_cursor"),
				", tried ", flow._failed_seat_approaches)
			break
		await _aim_and_interact(player, visitor.global_position + Vector3.UP * 0.95, &"client_visit",
			visitor.global_position.y)
		var sawing: Control = ui.get_node_or_null("SawingMinigame")
		_check(sawing != null and sawing.is_running(), "%s starts El Aserrador on interaction" % stage)
		if sawing == null:
			break
		for index in flow.aserrador_meeting.get_phrase_count():
			flow.aserrador_meeting.resolve_phrase(index, true)
		sawing.meeting_finished.emit(&"test_meeting", 3, 0)
		if stage == &"enterprise":
			_check(flow.get_last_meeting_context() == AserradorRules.CONTEXT_SCOPE_CHANGE, "Enterprise runs the scope negotiation")
			_check(scope_request.get_state() == ScopeChanges.STATE_ACCEPTED, "winning accepts the scope change")
			_check(visitor.global_position.y > 3.0, "Enterprise walks upstairs to the meeting")
		await _walk_visitor(visitor, false)
		_check(not is_instance_valid(flow._client_visits.visitor), "%s client walks back to the street" % stage)
		if is_instance_valid(flow._client_visits.visitor):
			print(stage, " exit at ", visitor.global_position, ", route ", visitor.get("_route"),
				", cursor ", visitor.get("_cursor"), ", player ", player.global_position)
			break
	app.free()


## S07 once per run while employees keep reacting, then the ending: one
## sequence for a repeated trigger, and an unfinished ending resumes on Continue.
func _test_office_and_ending() -> void:
	var app := _continue_game()
	var flow := app.get_node("SessionFlow")
	flow.company.set_run_seed(1337)
	var ui := app.presentation_mount
	flow.economy.credit(20000, &"narrative_fixture")
	_check(flow.progression.try_promote(&"startup", flow.session.clock.get_day()), "the fixture buys Startup")
	var room: Node = _office_room(app)
	_check(room != null, "the world has an office room")
	if room == null:
		app.free()
		return
	var room_id: StringName = room.room_id
	_check(flow.company.add_station(&"narrative_station", room_id), "the fixture places a station")
	_check(flow.company.change_tool(&"narrative_station", 1), "the fixture activates its tool")
	var candidates: Array[Dictionary] = flow.company.get_candidates()
	var employee: StringName = flow.company.hire(candidates[0]["id"], &"narrative_station")
	var project := _add_offer(flow)
	flow.contracts.accept(project, flow.session.clock.get_day())
	_check(flow.company.assign(employee, project), "the employee works on an active project")
	# The company rolls distraction at random; the test makes it certain.
	flow.company._distraction_roll = func(_chance: float) -> bool: return true

	flow.session.clock.advance(60.0)
	_check(_status(flow, employee) == CompanyState.STATUS_DISTRACTED, "an unobserved employee gets distracted")
	room.player_entered_room.emit(room_id)
	_check(_status(flow, employee) == CompanyState.STATUS_DISTRACTED, "entering the room alone does not startle the employee")
	_check(flow.company.startle_employee(employee), "walking up startles the employee")
	if not flow.company.employee_startled.is_connected(flow._on_employee_startled):
		flow._on_employee_startled(employee)
	_check(_status(flow, employee) == CompanyState.STATUS_WORKING, "the startle returns the employee to work")
	_check(flow.is_scene_completed(&"S07"), "the first startle records S07")
	room.player_left_room.emit(room_id)
	flow.session.clock.advance(60.0)
	_check(_status(flow, employee) == CompanyState.STATUS_DISTRACTED, "the employee gets distracted again")
	_check(flow.company.startle_employee(employee), "ordinary startles still happen after S07")
	_check(_status(flow, employee) == CompanyState.STATUS_WORKING, "the second startle returns the employee to work")
	room.player_left_room.emit(room_id)

	flow.economy.credit(100000, &"enterprise_fixture")
	_check(flow.progression.try_promote(&"enterprise", flow.session.clock.get_day()), "the fixture buys Enterprise")
	var day: int = flow.session.clock.get_day()
	flow.session.clock.from_save({"day": day + 13, "elapsed": 0.0})
	_check(not flow.is_scene_completed(&"S09"), "S09 is the quiet interval before the ending")
	await _interact(app, &"bed")
	await process_frame
	_check(_named(ui, "EndingSequence") == 1, "the end of the interval plays the ending")
	flow.progression.ending_triggered.emit()
	_check(_named(ui, "EndingSequence") == 1, "a repeated ending trigger mounts no second ending")
	_check(flow.is_scene_completed(&"S09") and not flow.is_scene_completed(&"S11"), "the ending is running, not finished")
	app.free()

	app = _continue_game()
	flow = app.get_node("SessionFlow")
	_check(_named(app.presentation_mount, "EndingSequence") == 1, "Continue resumes an unfinished ending")
	_check(not flow.is_scene_completed(&"S11"), "the resumed ending can still complete")
	app.free()


## A milestones section saved before #154 (profile flag and helps only) loads
## through the real save file, and the next save writes the new shape.
func _test_legacy_section() -> void:
	_remove_save()
	var app := _open_game()
	var flow := app.get_node("SessionFlow")
	flow.company.set_run_seed(1337)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	ui.get_node("IntroCinematic").cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var legacy := SaveService.new()
	legacy.save_path = _save_path
	var providers: Dictionary = flow.session.save_service._providers
	for id: StringName in providers:
		var section: Dictionary = providers[id].to_save()
		if id == &"milestones":
			var helps: Array[StringName] = [LEGACY_HELP]
			section = {"profile_submitted": true, "completed_help": helps}
		legacy.register_provider(id, FixedSection.new(section))
	_check(legacy.save_now() == OK, "the real writer saves the legacy section")
	legacy.free()
	app.free()

	app = _continue_game()
	flow = app.get_node("SessionFlow")
	ui = app.presentation_mount
	_check(flow.session.clock.get_day() == 1, "the legacy save continues")
	_check(flow.is_scene_completed(&"S01"), "a legacy run has seen S01")
	_check(flow.is_scene_completed(&"S02"), "a legacy profile with an offer completes S02")
	_check(not flow.is_scene_completed(&"S04"), "a legacy run has not seen S04")
	_check(ui.get_node("MissionTracker").get_title_text() == "El celular del desempleo",
		"a legacy save bootstraps the mission chain")
	await _interact(app, &"bed")
	await process_frame
	var saved: Dictionary = flow.session.save_service._providers[&"milestones"].to_save()
	_check(saved.get("completed_scenes", []).has(&"S01"), "the next save records the scenes")
	app.free()

	app = _continue_game()
	_check(app.get_node("SessionFlow").is_scene_completed(&"S02"), "the upgraded save loads")
	app.free()


## Every contract difficulty in the catalog gets negotiation lines, so S05 can
## always follow S04.
func _test_meeting_lines() -> void:
	var content := SessionContent.new()
	for difficulty: int in range(1, 6):
		_check(not content.acquisition_lines(difficulty).is_empty(), "difficulty %d has negotiation lines" % difficulty)


func _add_offer(flow: Node) -> StringName:
	_next_offer += 1
	var definition: Dictionary = SessionContent.new().offer_definition(FREELANCER_01)
	# OfferBoard ids embed the catalog id in their second field.
	definition["id"] = StringName("narrative:%s:%d:fixture" % [FREELANCER_01.id, _next_offer])
	_check(flow.contracts.add_offer(definition), "fixture offer %d is added" % _next_offer)
	return definition["id"]


func _status(flow: Node, employee: StringName) -> StringName:
	for entry: Dictionary in flow.company.get_employees():
		if entry["id"] == employee:
			return entry["status"]
	return &""


func _office_room(app: AppRoot) -> Node:
	for room: Node in get_nodes_in_group(&"world_room"):
		if app.world_mount.is_ancestor_of(room):
			return room
	return null


func _named(parent: Node, prefix: String) -> int:
	var count := 0
	for child: Node in parent.get_children():
		if String(child.name).begins_with(prefix) and not child.is_queued_for_deletion():
			count += 1
	return count


func _open_game(scene: PackedScene = MAIN) -> AppRoot:
	_meeting_requests = 0
	var app := scene.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	flow.contracts.meeting_requested.connect(func(_id: StringName) -> void: _meeting_requests += 1)
	return app


func _continue_game(scene: PackedScene = MAIN) -> AppRoot:
	var app := _open_game(scene)
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	_check(title.get_save_status() == &"READY", "the save offers Continue")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	return app


func _remove_save() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)


func _press_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _interact(app: AppRoot, id: StringName) -> void:
	var player: CharacterBody3D = app.world_mount.get_node("FpsController")
	for target: Node3D in get_nodes_in_group(&"world_interaction_target"):
		if target.get_meta(&"interactable_id") != id or not app.world_mount.is_ancestor_of(target):
			continue
		var point := target.global_position
		for child: Node in target.get_children():
			if child is CollisionShape3D:
				point = child.global_position
				break
		await _aim_and_interact(player, point, id)
		return
	_check(false, "world exposes interaction %s" % id)


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName, floor_y := 0.05) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
	for direction: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]:
		player.global_position = Vector3(point.x, floor_y, point.z) + direction * 1.45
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
		push_error("FAIL test_narrative_scene_triggers: %s" % message)
