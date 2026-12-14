extends SceneTree
## In a physical office the Crews card Atender starts the Aserrador daily meeting
## without the table (OQ-25, X-D8): the card never stays in "Enviando…", the
## meeting counts as attended only once it started, and the table daily still
## covers the projects left pending (T-126).
## Run: godot --headless --path . -s res://tests/integration/test_daily_meeting_crews.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const PROJECT_A := &"daily_crews_a"
const PROJECT_B := &"daily_crews_b"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _atender_starts_the_meeting()
	await _failed_start_keeps_the_card_pending()
	await _crews_attend_leaves_the_table_daily_open()
	await _crews_result_is_filed_under_its_project()
	await _hud_clock_follows_the_game_clock()
	if _failures == 0:
		print("PASS test_daily_meeting_crews")
	quit(1 if _failures > 0 else 0)


func _atender_starts_the_meeting() -> void:
	var app := await _startup_app([PROJECT_A])
	var flow: Node = app.get_node(^"SessionFlow")
	var phone: Control = flow._phone
	var meeting_id := _meeting_for(flow, PROJECT_A)
	_check(not flow._physical_doors.is_empty(), "the run has physical offices")
	_check(meeting_id != &"" and _card(phone, meeting_id).get("state") == &"pending", "Crews lists the pending daily")

	phone._on_meeting_requested(meeting_id, &"attend")
	await process_frame
	_check(flow._view == flow.View.MEETING, "Atender starts El Aserrador without the table")
	_check(is_instance_valid(flow._sawing), "the meeting scene is mounted")
	_check(flow.daily_meetings.get_meeting(meeting_id).get_state() == &"attended", "the daily is attended once it started")
	var card := _card(phone, meeting_id)
	_check(card.get("state") == &"attended" and card.get("pending") == &"", "the card leaves Enviando…: %s" % [card])
	app.queue_free()
	await process_frame


func _failed_start_keeps_the_card_pending() -> void:
	var app := await _startup_app([PROJECT_A])
	var flow: Node = app.get_node(^"SessionFlow")
	var phone: Control = flow._phone
	var meeting_id := _meeting_for(flow, PROJECT_A)
	# A contract with no daily phrases cannot start the minigame.
	flow.aserrador_meeting._phrase_bank = AserradorPhraseBankData.new()

	phone._on_meeting_requested(meeting_id, &"attend")
	await process_frame
	_check(flow._view != flow.View.MEETING, "no meeting runs without phrases")
	_check(flow.daily_meetings.get_meeting(meeting_id).get_state() == &"pending", "an unstarted meeting is not attended")
	var card := _card(phone, meeting_id)
	_check(card.get("state") == &"pending" and card.get("pending") == &"", "the card can be answered again: %s" % [card])
	app.queue_free()
	await process_frame


func _crews_attend_leaves_the_table_daily_open() -> void:
	var app := await _startup_app([PROJECT_A, PROJECT_B])
	var flow: Node = app.get_node(^"SessionFlow")
	var meeting_id := _meeting_for(flow, PROJECT_A)
	flow._phone._on_meeting_requested(meeting_id, &"attend")
	await process_frame
	flow._cancel_negotiation(meeting_id, &"test")
	_check(flow.daily_meetings.get_meeting(meeting_id).get_state() == &"attended", "the Crews card stays attended")
	_check(flow._team_meeting_pending(), "the table daily is still open for the other project")
	_check(flow.daily_meetings.get_team_project_ids(flow.session.clock.get_day()) == ([PROJECT_B] as Array[StringName]),
		"the table daily covers only the pending project")
	app.queue_free()
	await process_frame


## The result message of a Crews daily carries its project, so two projects on
## the same day never overwrite each other's message in Mensajes.
func _crews_result_is_filed_under_its_project() -> void:
	var app := await _startup_app([PROJECT_A, PROJECT_B])
	var flow: Node = app.get_node(^"SessionFlow")
	var day: int = flow.session.clock.get_day()
	for project: StringName in [PROJECT_A, PROJECT_B]:
		var meeting_id := _meeting_for(flow, project)
		flow._phone._on_meeting_requested(meeting_id, &"attend")
		await process_frame
		_check(flow._meeting_contract == project, "the running Crews daily knows its project (%s)" % project)
		flow._finish_negotiation(meeting_id, 0, 0)
		await process_frame
		_check(flow._meeting_contract == &"", "the project is released when the meeting ends")
	var ids: Array[StringName] = []
	for message: Dictionary in flow._phone.get_chat_messages():
		ids.append(message["id"])
	for project: StringName in [PROJECT_A, PROJECT_B]:
		var expected := StringName("meeting_result:%s:%d" % [project, day])
		_check(ids.has(expected), "Mensajes keeps one result per project: %s in %s" % [expected, ids])
	app.queue_free()
	await process_frame


func _hud_clock_follows_the_game_clock() -> void:
	var app := await _startup_app([PROJECT_A])
	var flow: Node = app.get_node(^"SessionFlow")
	var clock: GameClock = flow.session.clock
	flow._daily_table = Node3D.new()
	clock.advance(60.0)
	await process_frame
	await process_frame
	var minute := clock.get_day() * 1440 + clock.get_hour() * 60 + clock.get_minute()
	_check(absi(int(flow._last_clock_minute) - minute) <= 1,
		"the HUD clock keeps up while the table daily runs (%d vs %d)" % [flow._last_clock_minute, minute])
	flow._daily_table.free()
	app.queue_free()
	await process_frame


## A new run that bought Startup, with [param projects] active and their dailies listed at 10:00.
func _startup_app(projects: Array[StringName]) -> AppRoot:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = "user://daily_meeting_crews_%d.save" % OS.get_process_id()
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow.economy.credit(120000, &"daily_meeting_test")
	flow._open_office(&"startup")
	for project: StringName in projects:
		flow.contracts.add_offer({
			"id": project, "client_id": &"client_%s" % project, "work_required": 100.0,
			"agreed_price": 1000, "deadline_days": 5, "quality_expected": 80.0,
		})
		flow.contracts.accept(project, flow.session.clock.get_day())
	flow.session.clock.advance(60.0)
	flow.daily_meetings.schedule_for_day(flow.session.clock.get_day())
	await process_frame
	return app


func _meeting_for(flow: Node, project: StringName) -> StringName:
	for meeting: DailyMeetings.DailyMeeting in flow.daily_meetings.get_meetings():
		if meeting.get_project_id() == project:
			return meeting.get_id()
	return &""


func _card(phone: Control, meeting_id: StringName) -> Dictionary:
	for entry: Dictionary in phone.get_daily_meetings():
		if entry["id"] == meeting_id:
			return entry
	return {}


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
