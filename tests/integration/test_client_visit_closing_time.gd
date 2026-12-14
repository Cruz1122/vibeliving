extends SceneTree
## An appointment visitor that walks out at 13:00 stays out: the appointment is
## still pending, but the session must not spawn the client again until the day
## changes (T-127).
## Run: godot --headless --path . -s res://tests/integration/test_client_visit_closing_time.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SessionContent := preload("res://game/app/session/session_content.gd")
const ClientVisits := preload("res://game/app/session/client_visits.gd")
const RunMilestones := preload("res://game/app/session/run_milestones.gd")
const FREELANCER_01 := preload("res://game/content/contracts/freelancer/freelancer_01.tres")

const HOUR := GameClock.REAL_SECONDS_PER_GAME_HOUR

var _failures := 0
var _save_path := "user://client_visit_closing_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _visitor_does_not_come_back_after_closing_time()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_client_visit_closing_time")
	quit(1 if _failures > 0 else 0)


func _visitor_does_not_come_back_after_closing_time() -> void:
	var app := await _new_game()
	var flow: Node = app.get_node(^"SessionFlow")
	var clock: GameClock = flow.session.clock
	flow._milestones.mark_scene(RunMilestones.SCENE_ASERRADOR)
	var definition: Dictionary = SessionContent.new().offer_definition(FREELANCER_01)
	definition["id"] = &"closing_time:%s:1:fixture" % FREELANCER_01.id
	_check(flow.contracts.add_offer(definition), "the fixture offer is added")
	var project: StringName = definition["id"]
	var day := clock.get_day() + 1
	_check(flow.appointments.schedule(project, day - 1, &"freelancer") == day, "the appointment is booked for tomorrow")
	clock.sleep()
	_check(clock.get_day() == day, "the appointment day starts")

	clock.advance(HOUR + 1.0)
	flow._advance_client_visit()
	_check(is_instance_valid(flow._client_visits.visitor), "the appointment spawns a visitor at 09:00")
	clock.advance(HOUR * 0.5)
	flow._advance_client_visit()
	clock.advance(HOUR * 4.0)
	_check(clock.get_hour_float() >= float(ClientVisits.LEAVE_HOUR), "it is past closing time")
	flow._advance_client_visit()
	var visitor: CharacterBody3D = flow._client_visits.visitor
	await _walk_out(visitor)
	_check(not is_instance_valid(visitor), "the visitor walked out at 13:00")
	_check(not flow._client_visits.is_scheduled(), "the visit is over once the visitor left")

	flow._advance_client_visit()
	_check(not is_instance_valid(flow._client_visits.visitor), "the appointment does not spawn the visitor again after 13:00")
	_check(flow.appointments.get_state(project) == Appointments.STATE_SCHEDULED, "the appointment is still pending")

	clock.sleep()
	flow._advance_client_visit()
	_check(not is_instance_valid(flow._client_visits.visitor), "no appointment is left to spawn on the next morning")
	app.free()
	await process_frame


func _walk_out(visitor: CharacterBody3D) -> void:
	visitor.set_physics_process(false)
	for index in 650:
		if not is_instance_valid(visitor) or visitor.is_queued_for_deletion():
			break
		visitor.call(&"advance", 0.12)
		if index % 4 == 0:
			await physics_frame
	await process_frame


func _new_game() -> AppRoot:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	return app


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
