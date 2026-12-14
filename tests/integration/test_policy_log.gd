extends SceneTree
## Enterprise policy decisions are visible (AUT-003, T-514): every decision the policies
## make posts one Crews entry naming the decision, the reason and the responsible
## employee; a wrong one is tagged with its cause, and the policy screen keeps a log.
## Run: godot --headless --path . -s res://tests/integration/test_policy_log.gd

const APP := preload("res://game/app/app_root.tscn")
const PolicyLog := preload("res://game/app/session/policy_log.gd")
const INTRO_ID := &"intro_dashboard_chispazo"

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
	var posted: Array[StringName] = []
	phone.notification_posted.connect(func(app_id: StringName) -> void: posted.append(app_id))

	# The domain's decision_made contract, with a forced acquisition error roll.
	flow.policies.decision_made.emit(_decision(&"wrong_discard", true, false))
	var wrong := _policy_entries(phone)
	_check(wrong.size() == 1, "a decision posts one Crews entry: %s" % [wrong])
	if wrong.size() == 1:
		var body: String = wrong[0]["body"]
		_check(body.contains("Descartó") and body.contains("cumple tus políticas"), "the entry names the decision and the reason: '%s'" % body)
		_check(body.contains("Error"), "a wrong decision is tagged as an error: '%s'" % body)
		_check(wrong[0]["author"] != "Equipo" and not String(wrong[0]["author"]).is_empty(), "the entry names the responsible employee: '%s'" % wrong[0]["author"])
	_check(posted == [&"crews"], "a wrong decision notifies: %s" % [posted])

	flow.policies.decision_made.emit(_decision(&"policy_rejected", false, false))
	_check(_policy_entries(phone).size() == 2, "the next decision posts its own entry")
	_check(posted.size() == 1, "a routine decision is logged without a notification: %s" % [posted])
	var log: Array = phone.get_team().get("policy_log", [])
	_check(log.size() == 2 and String(log[0]).contains("no cumple"), "the policy screen lists the decisions, newest first: %s" % [log])

	app.free()
	if _failures == 0:
		print("PASS test_policy_log")
	quit(0 if _failures == 0 else 1)


func _error_cause_names_the_debuff() -> void:
	var stressed := _Staff.new(80.0, false)
	var distracted := _Staff.new(10.0, true)
	var calm := _Staff.new(20.0, false)
	_check(PolicyLog.error_cause(stressed, &"e1") == "estrés", "stress above 50 is the cause")
	_check(PolicyLog.error_cause(distracted, &"e1") == "distracción", "a distracted employee errs by distraction")
	_check(PolicyLog.error_cause(calm, &"e1") == "", "a calm employee has no debuff to blame")
	var decision := _decision(&"wrong_discard", true, false)
	_check(PolicyLog.line(decision, "App", "Ana", "estrés").ends_with("Error por estrés."), "the line tags the cause: '%s'" % PolicyLog.line(decision, "App", "Ana", "estrés"))


func _decision(reason: StringName, acquisition_error: bool, coordination_error: bool) -> Dictionary:
	return {
		"offer_id": INTRO_ID, "accepted": reason == &"assigned", "assigned_to": &"",
		"matches_policies": reason != &"policy_rejected", "acquisition_employee": &"employee_test",
		"acquisition_error": acquisition_error, "coordination_employee": &"employee_test",
		"coordination_error": coordination_error, "acquisition_error_chance": 0.5,
		"wrong": acquisition_error or coordination_error, "reason": reason,
	}


func _policy_entries(phone: Control) -> Array:
	return phone.get_crews_messages().filter(func(message: Dictionary) -> bool:
		return String(message["id"]).begins_with("policy:"))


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
