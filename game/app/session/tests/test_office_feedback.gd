extends SceneTree
## Office and meeting actions say why they were refused, and the office banner
## only shows while a team meeting is pending and the company has staff.
## Uses the real session with physical offices (Startup bought, one employee).
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_feedback.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SessionContent := preload("res://game/app/session/session_content.gd")
const FREELANCER_01 := preload("res://game/content/contracts/freelancer/freelancer_01.tres")
const ROOM := &"startup_f0_front"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = "user://office_feedback_%d.save" % OS.get_process_id()
	root.add_child(app)
	var flow := app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	app.presentation_mount.get_node(^"IntroCinematic").cinematic_finished.emit(&"intro_resignation")
	await process_frame

	_check_banner_gates(flow)
	await _check_banner_with_furniture(flow)
	_check_start_daily_reason(flow)
	await _check_visit_reasons(flow)
	_check_crews_refusals(flow)

	app.free()
	await create_timer(0.5).timeout
	if _failures == 0:
		print("PASS test_office_feedback")
	else:
		printerr("FAIL test_office_feedback: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _startup(flow: Node) -> Node3D:
	return flow._world.get_node(^"StartupOffice") as Node3D


## Bought Startup, a ready desk and one hired employee.
func _prepare_startup(flow: Node) -> void:
	flow.company.set_run_seed(1337)
	flow.economy.credit(120000, &"office_feedback_test")
	var door: Node3D = flow._world.office_entrance(&"startup")
	door._toggle(&"playtest_door", flow._player)
	flow._open_office(&"startup")
	var desk_at := _startup(flow).to_global(Vector3(-1.0, 0.12, 1.55))
	var desk := _place(flow, &"escritorio", Transform3D(Basis.IDENTITY, desk_at))
	var desk_model: Node3D = flow._placed_furniture[desk]
	var bounds: AABB = flow._world._bounds(desk_model)
	_place(flow, &"computer_desktop",
		Transform3D(Basis.IDENTITY, desk_model.to_global(Vector3(0.0, bounds.end.y + 0.025, 0.0))))
	_place(flow, &"silla_gaming", Transform3D(Basis.IDENTITY, desk_at + Vector3(0, 0, 0.75)))
	var developers: Array = flow.company.get_candidates().filter(func(entry: Dictionary) -> bool:
		return entry.role == CompanyState.ROLE_DEVELOPMENT)
	flow._phone.hire_requested.emit(developers[0].id)


func _place(flow: Node, product: StringName, pose: Transform3D) -> int:
	flow._inventory.grant(product)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, pose)
	return unit


func _banner(flow: Node) -> String:
	flow._sync_office_banner()
	return String(flow._office_banner.get(&"startup", ""))


## Freelancer and an empty company never show the banner.
func _check_banner_gates(flow: Node) -> void:
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	_check(flow.session.clock.get_hour() >= 9, "the test clock is inside the meeting window")
	_check(_banner(flow).is_empty(), "no banner as Freelancer, with no team meeting")
	_prepare_startup(flow)
	_check(flow.progression.get_stage() == &"startup" or flow.progression.has_reached(&"startup"),
		"Startup is reached")
	_check(not flow.company.get_employees().is_empty(), "the fixture hired an employee")


func _check_banner_with_furniture(flow: Node) -> void:
	flow.progression.try_promote(&"startup", flow.session.clock.get_day())
	_check(_banner(flow) == "Reunión diaria · Sillas junto a la mesa: 0/2",
		"the banner counts the chairs beside the table: '%s'" % _banner(flow))
	flow._room = ROOM
	flow._update_office_hold(0.0)
	_check(flow._office_status.visible and flow._office_status.text == _banner(flow),
		"the office label shows the banner while the player is in the office")
	var places: Array[StringName] = [&"startup"]
	_check(flow.furnish_meetings(places)["ok"], "Startup gets a meeting table and two chairs")
	await process_frame
	_check(_banner(flow).is_empty(), "two chairs facing the table hide the banner")
	var chair := _meeting_chair(flow)
	_check(chair != 0 and flow._store_furniture(chair), "a meeting chair goes back to the inventory")
	_check(_banner(flow) == "Reunión diaria · Sillas junto a la mesa: 1/2",
		"one chair reads 1/2: '%s'" % _banner(flow))
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR * 5.0)
	_check(flow.session.clock.get_hour() >= DailyMeetings.DUE_HOUR, "the meeting window closed")
	_check(_banner(flow).is_empty(), "no banner once the day's meeting window is over")
	flow.session.clock.begin_day(flow.session.clock.get_day() + 1)
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	_check(not _banner(flow).is_empty(), "the next morning the banner is back")


func _first_unit(flow: Node, product: StringName) -> int:
	for unit: int in flow._placed_furniture:
		if flow._inventory.item_product(unit) == product:
			return unit
	return 0


## A chair put down by furnish_meetings (the house keeps its own chairs).
func _meeting_chair(flow: Node) -> int:
	for unit: int in flow._placed_furniture:
		var model: Node3D = flow._placed_furniture[unit]
		if flow._inventory.item_product(unit) == &"silla" and model.has_meta(&"meeting_unit"):
			return unit
	return 0


func _check_start_daily_reason(flow: Node) -> void:
	var table := _first_unit(flow, &"mesa_reuniones")
	var model: Node3D = flow._placed_furniture[table]
	flow._room = ROOM
	flow._player.global_position = model.global_position + Vector3(0, 0.2, 1.4)
	flow._start_office_daily(table)
	_check(flow._prompt.text.begins_with("Faltan sillas junto a la mesa") or flow._prompt.text.contains("miran"),
		"starting the daily without two chairs says what is missing: '%s'" % flow._prompt.text)


## Visits: a client still walking, then one seated while Crews is down.
func _check_visit_reasons(flow: Node) -> void:
	var places: Array[StringName] = [&"startup"]
	flow.furnish_meetings(places)
	var definition: Dictionary = SessionContent.new().offer_definition(FREELANCER_01)
	definition["id"] = &"office_feedback:freelancer_01:1"
	_check(flow.contracts.add_offer(definition), "the visit fixture offer is added")
	flow._spawn_negotiation_visitor(definition["id"], &"")
	var visitor: Node3D = flow._client_visits.visitor
	_check(is_instance_valid(visitor), "a client visitor walks in")
	if not is_instance_valid(visitor):
		return
	_check(flow._visit_block_reason().ends_with("todavía va a su silla."),
		"a walking client reads as not seated: '%s'" % flow._visit_block_reason())
	var talk := WorldInteractable.find_for_collider(visitor)
	flow._open_client_visit(talk)
	_check(flow._prompt.text == flow._visit_block_reason(), "opening the visit shows the same reason")
	# The walk to the chair needs physics and the door tween, which headless
	# frames do not provide. Only the seated state matters for the prompts.
	visitor._seated = true
	_check(visitor.is_seated(), "the client is seated")
	flow._client_visits.scope_request_id = &"scope_fixture"
	_check(flow._visit_block_reason().is_empty(), "a seated client with Crews up has no block")
	flow.events.trigger_event(UnexpectedEvents.EVENT_CONNECTIVITY)
	_check(not flow._crews_available(), "the connectivity event takes Crews down")
	flow._sync_visit_prompt()
	_check(talk.prompt_text == flow.CREWS_DOWN_TEXT, "the visit prompt gives the reason: '%s'" % talk.prompt_text)
	flow._open_client_visit(talk)
	_check(flow._prompt.text == flow.CREWS_DOWN_TEXT, "a refused scope meeting flashes the reason")
	flow._client_visits.scope_request_id = &""


func _check_crews_refusals(flow: Node) -> void:
	_check(not flow._crews_available(), "Crews is still down")
	flow._prompt.text = ""
	flow._on_meeting_skip_requested(&"daily_missing")
	_check(flow._prompt.text == flow.CREWS_DOWN_TEXT, "skipping a daily says why it is refused")
	flow._prompt.text = ""
	flow._on_meeting_delegate_requested(&"daily_missing")
	_check(flow._prompt.text == flow.CREWS_DOWN_TEXT, "delegating a daily says why it is refused")
	flow._prompt.text = ""
	flow._on_meeting_attend_requested(&"daily_missing")
	_check(flow._prompt.text != "", "attending a daily answers with a prompt: '%s'" % flow._prompt.text)
	for handler: Callable in [
		flow._on_change_accept_requested, flow._on_change_negotiate_requested, flow._on_change_reject_requested,
	]:
		flow._prompt.text = ""
		handler.call(&"change_missing")
		_check(flow._prompt.text == flow.CREWS_DOWN_TEXT, "a refused scope-change action says why")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
