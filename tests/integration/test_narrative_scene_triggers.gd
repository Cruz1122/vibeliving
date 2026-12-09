extends SceneTree
## Headless integration test of the narrative scene triggers (#154) through the
## real main scene, the real save file and Continue. Spec:
## `game/content/narrative/scene_triggers.md`.
##
##   godot --headless --path . -s res://tests/integration/test_narrative_scene_triggers.gd

const MAIN := preload("res://game/app/app_root.tscn")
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
	await _test_office_and_ending()
	await _test_legacy_section()
	# Let queued frees and the deferred autosave of the last session finish.
	await create_timer(0.5).timeout
	_remove_save()
	if _failures == 0:
		print("PASS test_narrative_scene_triggers: S01-S05, S07, ending guard, save and legacy load")
	quit(0 if _failures == 0 else 1)


## S01-S03 on day 1, the gate that keeps S04 locked before any sleep, and the
## scene and help records surviving the sleep save and Continue.
func _test_new_run_and_reload() -> void:
	var app := _open_game()
	var flow := app.get_node("SessionFlow")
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
	_check(tracker.get_task_rows().size() == 5, "the first mission shows its five tasks")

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


## S04 and S05 in the same meeting, with duplicated and late events, a cancelled
## negotiation, the record after sleep and no replay afterwards.
func _test_first_meeting() -> void:
	var app := _continue_game()
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var hud: Control = ui.get_node("Hud")
	_check(flow.session.clock.get_day() == 2, "the meeting day follows a night's sleep")

	# The narrative test has no placed furniture, so it schedules the appointment
	# directly. Sleeping into the appointment day opens S04.
	var first := _add_offer(flow)
	var day: int = flow.session.clock.get_day()
	_check(flow.contracts.schedule_offer(first, day), "the fixture books the first offer")
	_check(flow.appointments.schedule(first, day, &"freelancer") == day + 1,
		"the first meeting is the next day")
	await _interact(app, &"bed")
	await process_frame
	var story: Control = ui.get_node_or_null("AserradorCinematic")
	_check(story != null and story.is_playing(), "sleeping before the first meeting plays S04")
	if story == null:
		app.free()
		return
	_check(not hud.visible, "S04 takes the screen from the HUD")
	var player: FpsController = app.world_mount.get_node("FpsController")
	_check(not player.input_enabled, "S04 blocks the player")
	flow.contracts.meeting_requested.emit(first)
	_check(_named(ui, "AserradorCinematic") == 1 and _named(ui, "SawingMinigame") == 0, "a repeated meeting request starts nothing")

	story.cinematic_finished.emit(&"aserrador_story")
	story.cinematic_finished.emit(&"aserrador_story")
	await process_frame
	_check(flow.is_scene_completed(&"S04"), "S04 is seen when its cinematic ends")
	_check(flow._milestones.is_aserrador_unlocked(), "S04 unlocks El Aserrador")
	_check(player.input_enabled and hud.visible, "S04 returns control in the meeting day")

	_check(flow.appointments.begin(first), "the first appointment starts")
	flow.contracts.meeting_requested.emit(first)
	var sawing: Control = ui.get_node_or_null("SawingMinigame")
	_check(sawing != null and sawing.is_running(), "the first meeting starts S05")
	if sawing == null:
		app.free()
		return
	_check(not player.input_enabled, "the negotiation keeps the player blocked")
	sawing.advance(2.5)
	var bank: AserradorPhraseBankData = load("res://game/content/aserrador/aserrador_phrases.tres")
	var subtitle: String = sawing.get_subtitle_text()
	var from_bank := false
	for phrase: AserradorPhraseData in bank.phrases:
		if phrase.meeting_subcontext == &"acquisition" and subtitle.begins_with(phrase.text):
			from_bank = true
	_check(from_bank, "the negotiation plays an acquisition phrase of the bank")
	flow.contracts.meeting_requested.emit(first)
	_check(_named(ui, "SawingMinigame") == 1 and _named(ui, "AserradorCinematic") == 0, "a repeated request during S05 changes nothing")

	sawing.set_player_can_leave(true)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame
	await process_frame
	_check(not paused and not ui.get_node("PauseMenu").visible, "Esc leaves the negotiation without pausing")
	_check(not flow.is_scene_completed(&"S05"), "a cancelled negotiation leaves S05 pending")
	_check(flow.get_last_meeting_result() == &"", "a cancelled negotiation has no result")
	_check(player.input_enabled and hud.visible, "control returns after a cancelled negotiation")

	flow.contracts.meeting_requested.emit(first)
	_check(not ui.has_node("AserradorCinematic"), "S04 does not replay after it was seen")
	sawing = ui.get_node_or_null("SawingMinigame")
	_check(sawing != null and sawing.is_running(), "the next meeting resumes the first negotiation")
	if sawing == null:
		app.free()
		return
	var price_before: int = flow.contracts.get_agreed_price(first)
	for index in flow.aserrador_meeting.get_phrase_count():
		flow.aserrador_meeting.resolve_phrase(index, true)
	sawing.advance(600.0)
	sawing.meeting_finished.emit(StringName("negotiation:%s" % first), 3, 0)
	await process_frame
	_check(flow.is_scene_completed(&"S05"), "the resolved negotiation completes S05")
	_check(flow.get_last_meeting_result() != &"", "the resolved negotiation records its result")
	_check(flow.contracts.get_agreed_price(first) == price_before, "the negotiation changes no contract term")
	_check(player.input_enabled and hud.visible, "control returns after S05")

	var third := _add_offer(flow)
	flow.contracts.meeting_requested.emit(third)
	_check(not ui.has_node("AserradorCinematic") and _named(ui, "SawingMinigame") == 0, "later meetings replay neither scene")

	await _interact(app, &"bed")
	await process_frame
	app.free()
	app = _continue_game()
	flow = app.get_node("SessionFlow")
	ui = app.presentation_mount
	_check(flow.is_scene_completed(&"S04") and flow.is_scene_completed(&"S05"), "Continue keeps S04 and S05")
	flow.contracts.meeting_requested.emit(_add_offer(flow))
	_check(not ui.has_node("AserradorCinematic") and _named(ui, "SawingMinigame") == 0, "no scene replays after Continue")
	app.free()


## S07 once per run while employees keep reacting, then the ending: one
## sequence for a repeated trigger, and an unfinished ending resumes on Continue.
func _test_office_and_ending() -> void:
	var app := _continue_game()
	var flow := app.get_node("SessionFlow")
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
	_check(ui.get_node("MissionTracker").get_title_text() == "El teléfono del desempleo",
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


func _open_game() -> AppRoot:
	_meeting_requests = 0
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	flow.contracts.meeting_requested.connect(func(_id: StringName) -> void: _meeting_requests += 1)
	return app


func _continue_game() -> AppRoot:
	var app := _open_game()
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


func _aim_and_interact(player: CharacterBody3D, point: Vector3, id: StringName) -> void:
	var head: Node3D = player.get_node("Head")
	var ray: RayCast3D = head.get_node("Camera3D/InteractionRay")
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
		push_error("FAIL test_narrative_scene_triggers: %s" % message)
