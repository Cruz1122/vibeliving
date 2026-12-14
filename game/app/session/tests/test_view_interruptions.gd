extends SceneTree
## View changes preserve pending actions, apply one clock policy, and defer an
## employee takeover until the current vibecoding attempt resolves (T-317).
## Run: godot --headless --path . -s res://game/app/session/tests/test_view_interruptions.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SessionContent := preload("res://game/app/session/session_content.gd")
const WorldInteractable := preload("res://game/core/interaction/world_interactable.gd")
const ClientVisitor := preload("res://game/world/characters/client_visitor.gd")
const SAVE_PATH := "user://view_interruptions_%d.save"

class ShiftCompany extends CompanyState:
	var staff: Array[Dictionary] = []

	func _init(economy: EconomyState, progression: CompanyProgression, contracts: ContractsState) -> void:
		super(economy, progression, contracts)

	func advance_hour(_hour: int) -> void:
		pass

	func get_employees() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		result.assign(staff)
		return result


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.save_path = SAVE_PATH % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node("SessionFlow")

	_check_clock_policy(flow)
	_check_focus_pause(flow)
	await _check_dialogue_pause(flow)
	await _check_briefing_guards(flow)
	_check_daily_gathering(flow)
	_check_daily_cancellation_reason(flow)
	await _check_employee_takeover(flow)

	app.free()
	await process_frame
	var save_path: String = SAVE_PATH % OS.get_process_id()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)
	if _failures == 0:
		print("PASS test_view_interruptions")
	quit(0 if _failures == 0 else 1)


func _check_clock_policy(flow: Node) -> void:
	var cases: Array[Dictionary] = [
		{"view": flow.View.TITLE, "runs": false},
		{"view": flow.View.CINEMATIC, "runs": false},
		{"view": flow.View.WORLD, "runs": true},
		{"view": flow.View.PHONE, "runs": true},
		{"view": flow.View.COMPUTER, "runs": true},
		{"view": flow.View.SHOP, "runs": true},
		{"view": flow.View.PAUSE, "runs": false},
		{"view": flow.View.CONSOLE_GESTURE, "runs": true},
		{"view": flow.View.WASTE_STATION, "runs": true},
		{"view": flow.View.MEETING, "runs": true},
		{"view": flow.View.INVENTORY, "runs": false},
		{"view": flow.View.OFFICE_ASSIGNMENT, "runs": false},
		{"view": flow.View.PAY_BOX, "runs": false},
		{"view": flow.View.MISSION_BRIEFING, "runs": false},
	]
	for case: Dictionary in cases:
		flow._set_view(case.view)
		_check(flow.session.clock.is_processing() == case.runs,
			"the clock %s in view %s" % ["runs" if case.runs else "stops", case.view])
	flow._set_view(flow.View.WORLD)


func _check_focus_pause(flow: Node) -> void:
	var running_views: Array[int] = [
		flow.View.WORLD,
		flow.View.PHONE,
		flow.View.COMPUTER,
		flow.View.SHOP,
		flow.View.CONSOLE_GESTURE,
		flow.View.WASTE_STATION,
		flow.View.MEETING,
	]
	for view: int in running_views:
		flow._set_view(view)
		flow._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		_check(flow._view == flow.View.PAUSE, "focus loss pauses view %s" % view)
		_check(paused, "focus loss freezes the scene tree in view %s" % view)
		flow._resume()
		_check(flow._view == view, "resume restores view %s" % view)
		_check(not paused, "resume unpauses view %s" % view)


func _check_dialogue_pause(flow: Node) -> void:
	flow._set_view(flow.View.WORLD)
	flow.session.clock.time_scale = 1.0
	var target := Node3D.new()
	target.set_meta(&"character_id", &"pedestrian_1")
	var face := Node3D.new()
	face.name = "Face"
	target.add_child(face)
	flow._world.add_child(target)
	flow._open_npc_talk(target)
	_check(flow._npc_talk.visible, "the dialogue opens")
	_check(flow.session.clock.time_scale > 0.0, "the clock continues during dialogue")
	flow._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	flow._resume()
	_check(not flow._player.input_enabled, "resume keeps movement disabled while dialogue is open")
	flow._npc_talk.dismiss()
	await process_frame
	_check(flow._player.input_enabled, "dismissing dialogue restores movement in the world")
	target.free()


func _check_briefing_guards(flow: Node) -> void:
	var task := MissionTaskData.new()
	task.id = &"test_view_interruptions_briefing"
	task.fact = &"event:test_view_interruptions_briefing"
	task.target = 1.0
	task.briefing_steps = [{
		"target": &"dopamine", "title": "Prueba", "body": "Prueba", "accent": Color.WHITE,
	}]
	var mission := MissionData.new()
	mission.id = &"test_view_interruptions"
	mission.title = "Test"
	mission.tasks = [task]
	var chain := MissionChainData.new()
	chain.missions = [mission]
	flow._mission_manager.configure_chain(chain)
	flow._mission_manager.start_new_run()

	flow._furniture_placement.item = 1
	_check_briefing_blocked(flow, "furnishing")
	flow._furniture_placement.item = 0

	flow._player._holding = true
	_check_briefing_blocked(flow, "holding an item")
	flow._player._holding = false

	flow._use_held = true
	_check_briefing_blocked(flow, "using a held item")
	flow._use_held = false

	var station_parent := Node3D.new()
	flow._world.add_child(station_parent)
	var station := WorldInteractable.new()
	station.interactable_id = &"station_slot"
	station.set_meta(&"slot_id", &"test_station")
	station_parent.add_child(station)
	flow._placing_station = station
	_check_briefing_blocked(flow, "placing a station")
	flow._placing_station = null
	station_parent.queue_free()
	await process_frame

	flow._wheel_slot = &"vaper"
	_check_briefing_blocked(flow, "using the item wheel")
	flow._wheel_slot = &""

	flow._daily_pending = DailyMeetings.DailyMeeting.new(&"briefing_guard", &"", &"", 1)
	flow._daily_table = flow._world
	_check_briefing_blocked(flow, "waiting for the daily gathering")
	flow._release_daily_staff()

	flow._meeting_contract = &"briefing_guard"
	_check_briefing_blocked(flow, "during a meeting")
	flow._meeting_contract = &""

	var visitor := ClientVisitor.new()
	visitor._seated = true
	flow._client_visits.visitor = visitor
	_check_briefing_blocked(flow, "while a client is seated")
	flow._client_visits.visitor = null
	visitor.free()

	flow._maybe_show_mission_briefing()
	_check(flow._view == flow.View.MISSION_BRIEFING, "an idle player can open a mission briefing")
	_discard_briefing(flow)


func _check_briefing_blocked(flow: Node, label: String) -> void:
	flow._set_view(flow.View.WORLD)
	flow._maybe_show_mission_briefing()
	_check(flow._view == flow.View.WORLD, "mission briefing waits while %s" % label)
	_discard_briefing(flow)


func _discard_briefing(flow: Node) -> void:
	var dialog: Node = flow.app.presentation_mount.get_node_or_null("MissionBriefing")
	if is_instance_valid(dialog):
		dialog.free()
	if flow._view != flow.View.WORLD:
		flow._set_view(flow.View.WORLD)


func _check_daily_gathering(flow: Node) -> void:
	var meeting := DailyMeetings.DailyMeeting.new(&"view_interruptions_daily", &"", &"", 1)
	flow._daily_pending = meeting
	flow._daily_table = flow._world
	flow._daily_wait = 12.0
	flow._set_view(flow.View.PHONE)
	flow._update_daily_gathering(5.0)
	_check(flow._daily_pending == meeting, "opening the phone preserves the daily gathering")
	_check(is_equal_approx(flow._daily_wait, 12.0), "the daily wait freezes while the phone is open")
	flow._set_view(flow.View.MISSION_BRIEFING)
	flow._update_daily_gathering(3.0)
	_check(flow._daily_pending == meeting, "a mission briefing preserves the daily gathering")
	_check(is_equal_approx(flow._daily_wait, 12.0), "the daily wait freezes during a mission briefing")
	flow._set_view(flow.View.WORLD)
	flow._maybe_show_mission_briefing()
	_check(flow._view == flow.View.WORLD, "a pending daily gathering delays a mission briefing")
	flow._release_daily_staff()


func _check_daily_cancellation_reason(flow: Node) -> void:
	flow._daily_pending = DailyMeetings.DailyMeeting.new(&"lost_table", &"", &"", 1)
	flow._daily_table = null
	flow._set_view(flow.View.WORLD)
	flow._update_daily_gathering(0.1)
	_check(flow._daily_pending == null, "a gathering cancels when its table is lost")
	_check(flow._prompt.text.contains("Reunión diaria cancelada"), "table loss explains why the gathering was cancelled")

	flow._daily_pending = DailyMeetings.DailyMeeting.new(&"furnishing", &"", &"", 1)
	flow._daily_table = flow._world
	flow._furniture_placement.item = 1
	flow._update_daily_gathering(0.1)
	_check(flow._daily_pending == null, "furnishing cancels the gathering")
	_check(flow._prompt.text.contains("Reunión diaria cancelada"), "furnishing explains why the gathering was cancelled")
	flow._furniture_placement.item = 0
	flow._daily_table = null


func _check_employee_takeover(flow: Node) -> void:
	flow._set_view(flow.View.WORLD)
	var project := StringName("%s:%s:%d:%d" % [
		SessionContent.INTRO.client_id, SessionContent.INTRO.id,
		flow.session.clock.get_day(), OS.get_process_id(),
	])
	var definition: Dictionary = flow._content.offer_definition(SessionContent.INTRO)
	definition.id = project
	flow.contracts.add_offer(definition)
	flow.contracts.accept(project, flow.session.clock.get_day())
	flow._physical_doors[&"startup"] = true
	var company := ShiftCompany.new(flow.economy, flow.progression, flow.contracts)
	flow.company = company
	flow._open_computer(0)
	_check(flow._view == flow.View.COMPUTER and flow._vibecoding.is_active(), "the player starts vibecoding")

	company.staff = [{
		"id": &"employee_t317", "display_name": "Equipo", "role": CompanyState.ROLE_DEVELOPMENT,
		"can_work": true, "departure_minute": 18 * 60, "station_id": &"computer",
		"project_id": project,
	}]
	flow._on_hour_changed(8)
	_check(flow._vibecoding.is_active(), "an employee shift does not interrupt the active attempt")
	_check(flow._prompt.text.contains("Termina"), "the employee shift warns before takeover")
	if flow._vibecoding.is_active():
		flow._vibecoding.attempt(0.0)
		await process_frame
		_check(flow._watching_employee and not flow._vibecoding.is_active(),
			"the employee takes over after the current attempt resolves")
	flow.company = CompanyState.new(flow.economy, flow.progression, flow.contracts)
	flow._set_view(flow.View.WORLD)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
