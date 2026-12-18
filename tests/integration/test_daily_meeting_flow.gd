extends SceneTree
## The office table daily through the real session (T-126): a gathering that never
## starts records nothing, and one meeting applies its result to every pending
## project (BUG-D5) and cannot be held twice in a day.
## Run: godot --headless --path . -s res://tests/integration/test_daily_meeting_flow.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const PROJECT_A := &"daily_flow_a"
const PROJECT_B := &"daily_flow_b"

var _failures := 0


## A teammate who is already seated at the table.
class SeatedWorker extends "res://game/app/session/office_worker.gd":
	func is_seated_at_daily() -> bool:
		return true

	func return_from_daily() -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _failed_gathering_records_nothing()
	await _one_meeting_covers_both_projects()
	await _crews_card_explains_gathering_cancellation()
	if _failures == 0:
		print("PASS test_daily_meeting_flow")
	quit(1 if _failures > 0 else 0)


func _failed_gathering_records_nothing() -> void:
	var app := await _startup_app([])
	var flow: Node = app.get_node(^"SessionFlow")
	var day: int = flow.session.clock.get_day()
	var before: Dictionary = flow.daily_meetings.to_save()
	var daily: DailyMeetings.DailyMeeting = flow.daily_meetings.team_meeting(day, flow.session.clock.get_hour())
	_check(daily != null, "a team with no project can still try its daily")
	flow._daily_table = Node3D.new()
	flow._daily_pending = daily
	flow._update_daily_gathering(0.1)
	_check(flow._daily_pending == null and not is_instance_valid(flow._daily_table), "an empty table releases the gathering")
	_check(flow.daily_meetings.to_save() == before, "the failed gathering leaves the meeting list unchanged")
	flow.daily_meetings.advance_hour(day, 13)
	_check(flow.daily_meetings.get_meetings().is_empty(), "nothing is left to expire at 13:00")
	app.queue_free()
	await process_frame


func _one_meeting_covers_both_projects() -> void:
	var app := await _startup_app([PROJECT_A, PROJECT_B])
	var flow: Node = app.get_node(^"SessionFlow")
	var day: int = flow.session.clock.get_day()
	var start_a: float = flow.contracts.get_quality(PROJECT_A)
	var start_b: float = flow.contracts.get_quality(PROJECT_B)
	var daily: DailyMeetings.DailyMeeting = flow.daily_meetings.team_meeting(day, flow.session.clock.get_hour())
	flow._daily_table = Node3D.new()
	flow._daily_pending = daily
	flow._daily_staff[&"seated_worker"] = SeatedWorker.new()
	flow._update_daily_gathering(0.1)
	_check(flow._view == flow.View.MEETING, "the seated team starts El Aserrador")
	flow._finish_negotiation(daily.get_id(), 0, 3)
	var delta_a: float = flow.contracts.get_quality(PROJECT_A) - start_a
	var delta_b: float = flow.contracts.get_quality(PROJECT_B) - start_b
	_check(not is_zero_approx(delta_a), "the first project took the meeting effects")
	_check(is_equal_approx(delta_a, delta_b), "the second project took the same effects (%.1f vs %.1f)" % [delta_a, delta_b])
	_check(flow.daily_meetings.get_pending_meetings().is_empty(), "both projects are attended")
	_check(flow.daily_meetings.team_meeting(day, flow.session.clock.get_hour()) == null, "the table daily cannot be held twice")
	app.queue_free()
	await process_frame


func _crews_card_explains_gathering_cancellation() -> void:
	var app := await _startup_app([PROJECT_A])
	var flow: Node = app.get_node(^"SessionFlow")
	var day: int = flow.session.clock.get_day()
	var gathering := DailyMeetings.DailyMeeting.new(&"interrupted_gathering", &"", &"", day)
	flow._daily_pending = gathering
	flow._daily_table = Node3D.new()
	flow._daily_staff[&"seated_worker"] = SeatedWorker.new()
	var meeting_id := _meeting_for(flow, PROJECT_A)
	flow._open_phone()
	flow._phone._on_meeting_requested(meeting_id, &"attend")
	await process_frame
	_check(flow._view == flow.View.MEETING, "the Crews card opens its meeting from the phone")
	_check(flow._daily_pending == null, "the Crews meeting ends the pending table gathering")
	_check(flow._prompt.is_visible_in_tree() and flow._prompt.text.contains("Reunión diaria cancelada")
		and flow._prompt.text.contains("Crews"), "the meeting UI explains why the table gathering ended")
	flow._finish_negotiation(meeting_id, 0, 0)
	app.queue_free()
	await process_frame


func _startup_app(projects: Array[StringName]) -> AppRoot:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = "user://daily_meeting_flow_%d.save" % OS.get_process_id()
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


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
