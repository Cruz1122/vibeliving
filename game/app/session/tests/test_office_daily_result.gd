extends SceneTree
## The office table daily boosts its attendees only when the meeting was won
## (T-414, X-D8, BAL-D8 A): perfect and partial give the x1.25 boost, a failed
## meeting still counts as attended but gives none, and says so.
## Run: godot --headless --path . -s res://game/app/session/tests/test_office_daily_result.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const PROJECT := &"office_daily_result_project"

var _failures := 0


## A teammate who is already seated at the table.
class SeatedWorker extends "res://game/app/session/office_worker.gd":
	func is_seated_at_daily() -> bool:
		return true

	func return_from_daily() -> void:
		pass


## Records who gets the boost instead of needing a hired team.
class SpyCompany extends CompanyState:
	var boosted: Array[StringName] = []

	func _init(economy: EconomyState, progression: CompanyProgression, contracts: ContractsState) -> void:
		super(economy, progression, contracts)

	func boost_daily_attendees(employees: Array[StringName]) -> void:
		boosted.append_array(employees)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _meeting_with(0, false, "a failed meeting")
	await _meeting_with(2, true, "a partial meeting")
	await _meeting_with(3, true, "a perfect meeting")
	if _failures == 0:
		print("PASS test_office_daily_result")
	quit(1 if _failures > 0 else 0)


func _meeting_with(hits: int, boosted: bool, label: String) -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = "user://office_daily_result_%d.save" % OS.get_process_id()
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow.economy.credit(120000, &"office_daily_result_test")
	flow._open_office(&"startup")
	flow.contracts.add_offer({
		"id": PROJECT, "client_id": &"client_daily_result", "work_required": 100.0,
		"agreed_price": 1000, "deadline_days": 5, "quality_expected": 80.0,
	})
	flow.contracts.accept(PROJECT, flow.session.clock.get_day())
	flow.session.clock.advance(60.0)
	var day: int = flow.session.clock.get_day()
	flow.daily_meetings.schedule_for_day(day)
	await process_frame

	var spy := SpyCompany.new(flow.economy, flow.progression, flow.contracts)
	var real_company: CompanyState = flow.company
	flow.company = spy
	var daily: DailyMeetings.DailyMeeting = flow.daily_meetings.team_meeting(day, flow.session.clock.get_hour())
	flow._daily_table = Node3D.new()
	flow._daily_pending = daily
	flow._daily_staff[&"seated_worker"] = SeatedWorker.new()
	flow._update_daily_gathering(0.1)
	_check(flow._view == flow.View.MEETING, "%s: the seated team starts El Aserrador" % label)
	for index: int in aserrador_phrase_count(flow):
		flow._on_sawing_word_resolved(daily.get_id(), index, index < hits)
	flow._finish_negotiation(daily.get_id(), hits, aserrador_phrase_count(flow) - hits)
	flow.company = real_company

	_check(flow.daily_meetings.get_meeting(daily.get_id()).get_state() == &"attended", "%s: the team still counts as attended" % label)
	if boosted:
		_check(spy.boosted == [&"seated_worker"], "%s: the attendees get the boost" % label)
		_check(flow._prompt.text.contains("+25"), "%s: the prompt announces the boost: '%s'" % [label, flow._prompt.text])
	else:
		_check(spy.boosted.is_empty(), "%s: nobody gets the boost" % label)
		_check(flow._prompt.text.contains("sin") and not flow._prompt.text.contains("+25"),
			"%s: the prompt says there is no boost: '%s'" % [label, flow._prompt.text])
	app.queue_free()
	await process_frame


func aserrador_phrase_count(flow: Node) -> int:
	return flow.aserrador_meeting.get_phrase_count()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
