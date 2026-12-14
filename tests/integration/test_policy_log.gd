extends SceneTree
## Enterprise policy decisions are visible (AUT-003, T-514): every decision of the hired
## staff adds one line to the policy screen's log naming the decision, the policy and
## the responsible employee; a wrong one is tagged with its cause and raises at most one
## banner per in-game hour. Routine decisions are silent and nothing enters Crews.
## Run: godot --headless --path . -s res://tests/integration/test_policy_log.gd

const APP := preload("res://game/app/app_root.tscn")
const PolicyLog := preload("res://game/app/session/policy_log.gd")
const INTRO_ID := &"intro_dashboard_chispazo"
const EVENTS_CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_error_cause_names_the_debuff()
	var app := APP.instantiate() as AppRoot
	app.save_path = "user://policy_log_%d.save" % OS.get_process_id()
	root.add_child(app)
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	(app.presentation_mount.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow.events.from_save({"last_day": 999, "active": []})
	var phone: Control = flow._phone
	var vitals: VitalsState = app.get_player_vitals()
	var day: int = flow.session.clock.get_day()

	# A real Enterprise staff: the policies run through the hired acquisition and
	# coordination employees, with the error roll forced.
	flow.economy.credit(150000, &"policy_log_fixture")
	_check(flow.progression.try_promote(&"startup", day) and flow.progression.try_promote(&"enterprise", day), "setup: Enterprise is bought")
	flow._configure_stage()
	_check(flow.company.add_station(&"desk_policy_1", &"enterprise_f0_front") and flow.company.add_station(&"desk_policy_2", &"enterprise_f0_front"),
		"setup: two staff stations are placed")
	var acquisition := _hire_admin(flow, "experto_parecer_productivo", &"")
	var coordination := _hire_admin(flow, "coordinador_reuniones", &"crews")
	_check(acquisition != &"" and coordination != &"", "setup: an acquisition and a coordination employee are hired")
	_check(flow.policies.get_acquisition_employee() == acquisition, "setup: the hired employee runs acquisition")
	var acquisition_name := _employee_name(flow, acquisition)
	_check(flow.policies.set_policy(&"min_profit", 0, true), "setup: min_profit is on")
	flow.policies._error_roll = func(_chance: float) -> bool: return true
	_decline_open_offers(flow)

	# Only team-app banners: the offers' pitches arrive in Mensajes with their own.
	var posted: Array[StringName] = []
	phone.notification_posted.connect(func(app_id: StringName) -> void:
		if app_id == phone.team_app:
			posted.append(app_id))
	var crews_before: int = phone.get_crews_messages().size()
	var stress: float = vitals.get_bar_value(&"stress")

	var wrong: Dictionary = flow.policies.evaluate_offer(_offer(flow, 1), day)
	_check(wrong.get("reason") == &"wrong_discard" and wrong.get("acquisition_employee") == acquisition, "setup: the forced roll makes a wrong discard by the hired employee: %s" % [wrong])
	var log: Array = phone.get_team().get("policy_log", [])
	_check(log.size() == 1, "a decision adds one line to the policy log: %s" % [log])
	if log.size() == 1:
		var line: String = log[0]
		_check(line.contains(acquisition_name), "the line names the responsible employee '%s': '%s'" % [acquisition_name, line])
		_check(line.contains("Descartó") and line.contains("Rentabilidad mínima"), "the line names the decision and the policy: '%s'" % line)
		_check(line.contains("Error"), "a wrong decision is tagged as an error: '%s'" % line)
	_check(posted == [phone.team_app], "a wrong decision raises one banner: %s" % [posted])

	flow.policies.evaluate_offer(_offer(flow, 2), day)
	_check(phone.get_team()["policy_log"].size() == 2, "the second wrong decision is logged too")
	_check(posted.size() == 1, "a second wrong decision in the same hour raises no new banner: %s" % [posted])

	flow.policies._error_roll = func(_chance: float) -> bool: return false
	_check(flow.policies.set_policy(&"min_profit", 20000, true), "setup: min_profit rejects the next offer")
	var routine: Dictionary = flow.policies.evaluate_offer(_offer(flow, 3), day)
	_check(routine.get("reason") == &"policy_rejected" and routine.get("failed_policy") == &"min_profit", "setup: a routine rejection under min_profit: %s" % [routine])
	log = phone.get_team()["policy_log"]
	_check(log.size() == 3 and String(log[0]).contains("no cumple la política «Rentabilidad mínima»"), "a routine decision is logged with its policy, newest first: %s" % [log])
	_check(posted.size() == 1, "a routine decision raises no banner: %s" % [posted])
	_check(phone.get_crews_messages().size() == crews_before, "policy decisions never enter the staff Crews history")

	_check(is_equal_approx(vitals.get_bar_value(&"stress"), stress + EVENTS_CONFIG.crews_banner_stress_delta / 100.0),
		"stress moves only by the one banner: %.1f -> %.1f" % [stress, vitals.get_bar_value(&"stress")])

	# The next in-game hour lets the next error through again.
	flow.session.clock.advance(GameClock.REAL_SECONDS_PER_GAME_HOUR)
	await process_frame
	_decline_open_offers(flow)
	posted.clear()
	flow.policies._error_roll = func(_chance: float) -> bool: return true
	_check(flow.policies.set_policy(&"min_profit", 0, true), "setup: min_profit is back to 0")
	flow.policies.evaluate_offer(_offer(flow, 4), day)
	_check(posted == [phone.team_app], "a wrong decision in the next hour raises a banner again: %s" % [posted])

	app.free()
	if _failures == 0:
		print("PASS test_policy_log")
	quit(0 if _failures == 0 else 1)


func _hire_admin(flow: Node, archetype: String, duty: StringName) -> StringName:
	for candidate: Dictionary in flow.company.get_candidates():
		if String(candidate["id"]).contains(archetype):
			var employee_id: StringName = flow.company.hire(candidate["id"])
			if employee_id != &"" and flow.company.assign_admin_duty(employee_id, duty):
				return employee_id
	return &""


func _employee_name(flow: Node, employee_id: StringName) -> String:
	for employee: Dictionary in flow.company.get_employees():
		if employee["id"] == employee_id:
			return employee["display_name"]
	return ""


func _decline_open_offers(flow: Node) -> void:
	for offer_id: StringName in flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER):
		flow.contracts.decline_offer(offer_id)


## A real catalog offer of the board with its own id, so the log can name its title.
func _offer(flow: Node, index: int) -> Dictionary:
	var client: Dictionary = flow._offers.get_clients()[0]
	var offer: Dictionary = (client["catalog"][0] as Dictionary).duplicate(true)
	offer["id"] = StringName("%s:%s:%d:%d" % [client["id"], offer["id"], flow.session.clock.get_day(), 800 + index])
	offer["client_id"] = client["id"]
	return offer


func _error_cause_names_the_debuff() -> void:
	var stressed := _Staff.new(80.0, false)
	var distracted := _Staff.new(10.0, true)
	var calm := _Staff.new(20.0, false)
	_check(PolicyLog.error_cause(stressed, &"e1") == "estrés", "stress above 50 is the cause")
	_check(PolicyLog.error_cause(distracted, &"e1") == "distracción", "a distracted employee errs by distraction")
	_check(PolicyLog.error_cause(calm, &"e1") == "", "a calm employee has no debuff to blame")
	var decision := _decision(&"wrong_discard", true, false)
	var line := PolicyLog.line(decision, "App", "Ana", "estrés", PolicyLog.policy_text(decision, [&"min_profit", &"max_difficulty"]))
	_check(line.ends_with("Error por estrés.") and line.contains("tus políticas (Rentabilidad mínima, Dificultad máxima)"), "the line names the policies and tags the cause: '%s'" % line)
	decision["failed_policy"] = &"max_difficulty"
	_check(PolicyLog.policy_text(decision, [&"min_profit"]) == "la política «Dificultad máxima»", "a broken policy is named alone")
	_check(PolicyLog.should_alert(decision, 10, 9) and not PolicyLog.should_alert(decision, 10, 10), "one alert per hour tick")
	_check(not PolicyLog.should_alert(_decision(&"policy_rejected", false, false), 10, 9), "a routine decision never alerts")


func _decision(reason: StringName, acquisition_error: bool, coordination_error: bool) -> Dictionary:
	return {
		"offer_id": INTRO_ID, "accepted": reason == &"assigned", "assigned_to": &"",
		"matches_policies": reason != &"policy_rejected", "acquisition_employee": &"employee_test",
		"acquisition_error": acquisition_error, "coordination_employee": &"employee_test",
		"coordination_error": coordination_error, "acquisition_error_chance": 0.5,
		"wrong": acquisition_error or coordination_error, "reason": reason,
	}


class _Staff:
	extends RefCounted
	var _stress: float
	var _distracted: bool

	func _init(stress: float, distracted: bool) -> void:
		_stress = stress
		_distracted = distracted

	func get_employee_stress_points(_id: StringName) -> float:
		return _stress

	func is_employee_distracted(_id: StringName) -> bool:
		return _distracted


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
