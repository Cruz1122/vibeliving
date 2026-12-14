extends SceneTree
## UX-D1 B: Crews hosts the player's team (Equipo, Candidatos, Políticas, Reuniones and
## staff notices) and Mensajes hosts the clients (offers, deliveries, change requests).
## Prompts that point to an app name it from Phone.APP_NAMES (T-301).
## Run: godot --headless --path . -s res://game/app/session/tests/test_phone_app_ownership.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const DESK := &"desk_unit_10000"
const DESK_UNIT := 10000

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _team_and_meetings_share_one_app()
	await _missed_pay_lands_in_crews()
	await _empty_desk_prompt_names_the_team_app()
	await _change_requests_arrive_with_the_client()
	_session_copy_has_no_app_literals()
	if _failures == 0:
		print("PASS test_phone_app_ownership")
	quit(1 if _failures > 0 else 0)


func _team_and_meetings_share_one_app() -> void:
	var app := await _startup_app()
	var flow: Node = app.get_node(^"SessionFlow")
	var phone: Control = flow._phone
	_check(phone.team_app == &"crews", "the team view lives in Crews (UX-D1 B): %s" % phone.team_app)
	phone.open_team()
	var team_host: StringName = phone.get_current_app()
	phone.open_meetings()
	_check(team_host == &"crews" and phone.get_current_app() == team_host,
		"Equipo and Reuniones open in the same app: %s / %s" % [team_host, phone.get_current_app()])
	await _free(app)


func _missed_pay_lands_in_crews() -> void:
	var app := await _startup_app()
	var flow: Node = app.get_node(^"SessionFlow")
	var phone: Control = flow._phone
	var employee := _seated_employee(flow)
	_check(employee != &"", "an employee sits at the ready desk")
	var day: int = flow.session.clock.get_day()
	flow.company.advance_day(day + 1)
	flow._sync_office_team()
	_check(flow.company.get_pay_box(employee).missed > 0, "the empty pay box misses a day")
	var notices: Array = phone.get_crews_messages().filter(func(message: Dictionary) -> bool:
		return String(message["id"]).begins_with("pay_notice_"))
	_check(notices.size() == 1, "the missed pay notice is a Crews message: %s" % [notices])
	_check(not phone.get_chat_messages().any(func(message: Dictionary) -> bool:
		return String(message["id"]).begins_with("pay_notice_")), "Mensajes holds no employee notice")
	var posted: Array[StringName] = []
	phone.notification_posted.connect(func(app_id: StringName) -> void: posted.append(app_id))
	# Crews keeps a bounded staff history: newer messages can push the notice out.
	for index in phone.STAFF_CREWS_HISTORY_LIMIT:
		phone.add_staff_crews_message({"id": StringName("filler_%d" % index), "author": "Ana", "body": "…", "unread": false})
	_check(not phone.has_crews_message(notices[0]["id"]) if notices.size() == 1 else false, "a full Crews history pushes the notice out")
	flow._sync_office_team()
	_check(notices.size() == 1 and phone.has_crews_message(notices[0]["id"]), "the next sync posts the evicted notice again")
	_check(posted.is_empty(), "the re-posted notice does not notify again: %s" % [posted])
	# A loaded run rebuilds the notice from the pay box; it must not notify (and charge
	# Crews stress) again on every Continue.
	var flow_after_load: Node = flow
	flow_after_load._pay_messages.clear()
	flow_after_load._pay_synced.clear()
	flow_after_load._sync_office_team()
	_check(posted.is_empty(), "rebuilding the notice after a load does not notify: %s" % [posted])
	phone.show()
	phone.open_app(&"crews")
	await process_frame
	var crews_app: Control = phone.get_node("%Content").get_child(1) as Control
	crews_app.open_conversation(notices[0]["sender"] if notices.size() == 1 else "Equipo")
	await process_frame
	var buttons: Array[Button] = crews_app.get_reply_buttons()
	_check(buttons.size() == 1, "the Crews thread offers the reply to the notice")
	if buttons.size() == 1:
		buttons[0].pressed.emit()
		await process_frame
		_check(flow.company.get_pay_box(employee).missed < 0, "pressing the reply in Crews acknowledges the pay box")
	await _free(app)


func _empty_desk_prompt_names_the_team_app() -> void:
	var app := await _startup_app()
	var flow: Node = app.get_node(^"SessionFlow")
	flow._office_ready = {DESK: &"startup_f0_front"}
	flow._office_layout.desks[DESK_UNIT] = {"missing": [], "chair": 0}
	flow._open_office_assignment(DESK_UNIT)
	var expected := "Contrata primero en %s → Equipo" % flow._phone.APP_NAMES[flow._phone.team_app]
	_check(flow._prompt.text == expected, "the empty desk points to the team app: '%s'" % flow._prompt.text)
	await _free(app)


func _change_requests_arrive_with_the_client() -> void:
	var app := await _startup_app()
	var flow: Node = app.get_node(^"SessionFlow")
	var phone: Control = flow._phone
	_check(phone.change_request_app == phone.contracts_app,
		"change requests arrive in the client app: %s" % phone.change_request_app)
	await _free(app)


## A new run that bought Startup, with one ready desk.
func _startup_app() -> AppRoot:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = "user://phone_app_ownership_%d.save" % OS.get_process_id()
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow.economy.credit(120000, &"phone_app_ownership_test")
	flow._open_office(&"startup")
	await process_frame
	return app


func _seated_employee(flow: Node) -> StringName:
	flow._office_ready = {DESK: &"startup_f0_front"}
	flow._sync_office_team()
	var candidates: Array[Dictionary] = flow.company.get_candidates()
	if candidates.is_empty():
		return &""
	flow._phone.hire_requested.emit(candidates[0].id)
	var employees: Array[Dictionary] = flow.company.get_employees()
	if employees.is_empty() or not flow.company.assign_workstation(employees[0].id, DESK):
		return &""
	return employees[0].id


func _free(app: Node) -> void:
	app.queue_free()
	await process_frame


## T-301 requirement 3: session copy names apps from Phone.APP_NAMES, never a literal.
func _session_copy_has_no_app_literals() -> void:
	var source := FileAccess.get_file_as_string("res://game/app/session/session_flow.gd")
	for literal: String in ["Revisa Mensajes", "en Mensajes →", "Revisa el encargo en Mensajes"]:
		_check(not source.contains(literal), "session_flow has no '%s' literal" % literal)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
