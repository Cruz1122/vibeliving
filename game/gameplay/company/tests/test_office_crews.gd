extends SceneTree

const OfficeCrewsScript = preload("res://game/gameplay/company/office_crews.gd")
var failures := 0

func _initialize() -> void:
	var crews = OfficeCrewsScript.new()
	var staff: Array[Dictionary] = [{"id": &"d1", "display_name": "Ana", "role": &"development", "status": &"working"}]
	_check(crews.publish(&"e1", &"progress", {}, staff, {"title": "Web", "progress": 40}).size() == 1, "one staff member monologues")
	_check(crews.publish(&"e1", &"progress", {}, staff, {}).is_empty(), "event ids deduplicate")
	var admin: Array[Dictionary] = [{"id": &"a1", "display_name": "Alex", "role": &"administrative", "admin_duty": &"crews"}]
	var routine: Array[Dictionary] = crews.publish(&"e2", &"progress", {"id": &"d1"}, admin, {"title": "Web"})
	_check(routine.size() == 2 and not routine[1]["unread"] and not routine[1]["notify"], "routine admin response is quiet")
	_check(crews.publish(&"e3", &"progress", {"id": &"a1"}, admin, {"title": "Web"}).size() == 1, "admin does not reply to own event")
	var covered: Array[Dictionary] = crews.publish(&"e7", &"progress", {"id": &"d1"}, admin, {"title": "Web"})
	_check(covered.size() == 2 and not covered[1]["unread"] and not covered[1]["notify"] and covered[1]["author"].ends_with("· por delegación"), "routine admin response is read, quiet and marked delegated")
	var team: Array[Dictionary] = [staff[0], {"id": &"d2", "display_name": "Luis", "role": &"development", "project_id": &"p1"}]
	var peer_event: Array[Dictionary] = crews.publish(&"e4", &"progress", {"id": &"d1", "project_id": &"p1"}, team, {"title": "Web", "progress": 60})
	_check(peer_event.size() == 2 and not peer_event[1]["unread"] and not peer_event[1]["notify"], "same-project developer reacts quietly")
	_check(crews.publish(&"e5", &"blocked", {"id": &"d1"}, staff, {"title": "Web"}).size() == 1, "one developer still monologues on escalation")
	_check(crews.to_save()["pending"].size() == 1, "escalation queued without admin")
	var escalated: Array[Dictionary] = crews.publish(&"e6", &"late", {"id": &"d1"}, admin, {"title": "Web"})
	_check(escalated.size() == 2 and escalated[1]["author"].ends_with("· por delegación"), "admin replies to escalation visibly")
	var save: Dictionary = crews.to_save()
	var restored = OfficeCrewsScript.new()
	_check(restored.from_save(save) and restored.get_messages().size() == 11, "save round trip preserves messages")
	_check(restored.publish(&"e6", &"late", {}, admin, {}).is_empty(), "dedup survives save")
	var followup: Array[Dictionary] = restored.advance(admin)
	_check(followup.size() == 1 and followup[0]["author"].ends_with("· por delegación") and followup[0]["reply_to"] == &"e5", "pending escalation receives delegated follow-up")
	var corrupt: Dictionary = save.duplicate(true)
	corrupt["serial"] = -1
	_check(not OfficeCrewsScript.new().from_save(corrupt), "invalid save counters rejected")
	var bounded = OfficeCrewsScript.new()
	bounded.publish(&"old_pending", &"late", {}, staff, {"title": "Viejo"})
	for i in 201:
		bounded.publish(StringName("event_%d" % i), &"idle", {}, [], {})
	var bounded_restore = OfficeCrewsScript.new()
	_check(bounded_restore.from_save(bounded.to_save()), "event eviction keeps pending save valid")
	_check(bounded.to_save()["pending"].is_empty(), "evicted events remove stale pending entries")
	_check(crews.publish(&"e3", &"idle", {}, [], {}).is_empty(), "no active staff means no message")
	# BAL-D7: routine updates are added without a notification; problems still notify.
	var quiet = OfficeCrewsScript.new()
	for kind: StringName in [&"start", &"progress", &"idle"]:
		var routine_update: Array[Dictionary] = quiet.publish(StringName("q_%s" % kind), kind, {"id": &"d1"}, staff, {"title": "Web"})
		_check(routine_update.size() == 1 and routine_update[0]["unread"] and not routine_update[0]["notify"], "a routine '%s' update is silent" % kind)
	for kind: StringName in [&"blocked", &"late", &"delivered"]:
		var loud: Array[Dictionary] = quiet.publish(StringName("l_%s" % kind), kind, {"id": &"d1"}, staff, {"title": "Web"})
		_check(loud.size() == 1 and loud[0]["notify"], "a '%s' update notifies" % kind)
	var pay_crews = OfficeCrewsScript.new()
	var unpaid: Array[Dictionary] = [
		{"id": &"employee_1", "display_name": "Ana", "salary": 150, "balance": 50, "deficit": 100, "day": 2, "missed_day": 0},
		{"id": &"employee_2", "display_name": "Luis", "salary": 300, "balance": 0, "deficit": 300, "day": 2, "missed_day": 0},
		{"id": &"employee_3", "display_name": "Eva", "salary": 150, "balance": 0, "deficit": 150, "day": 2, "missed_day": 1},
	]
	var warned: Array[Dictionary] = pay_crews.publish_payroll_warnings(2, unpaid)
	_check(warned.size() == 2, "pre-deadline unpaid employees warn; overdue (missed_day > 0) skipped")
	_check(warned[0]["id"] == &"payroll_warning_employee_1_2" and warned[0]["notify"], "first unpaid warning notifies")
	_check(warned[1]["id"] == &"payroll_warning_employee_2_2" and warned[1]["unread"] and not warned[1]["notify"],
		"second unpaid warning in same day is unread but quiet (one notification per day)")
	_check(warned[0]["body"].contains("Ana") and warned[0]["body"].contains("día 2"), "payroll warning names employee and deadline")
	_check(pay_crews.publish_payroll_warnings(2, unpaid).is_empty(), "payroll warning deduplicates on the same day")
	var pay_restore = OfficeCrewsScript.new()
	_check(pay_restore.from_save(pay_crews.to_save()) and pay_restore.get_messages().size() == 2, "payroll warnings survive save round trip")
	var resign_crews = OfficeCrewsScript.new()
	var r_stress: Array[Dictionary] = resign_crews.publish_resignation_notice({"id": &"employee_1", "display_name": "Ana", "reason": &"stress", "day": 2})
	var r_unpaid: Array[Dictionary] = resign_crews.publish_resignation_notice({"id": &"employee_2", "display_name": "Luis", "reason": &"unpaid", "day": 2})
	var r_disc: Array[Dictionary] = resign_crews.publish_resignation_notice({"id": &"employee_3", "display_name": "Eva", "reason": &"discipline", "day": 2})
	_check(r_stress.size() == 1 and r_stress[0]["body"].contains("Ana") and r_stress[0]["body"].contains("estrés"),
		"stress resignation notice names employee and reason")
	_check(r_unpaid.size() == 1 and r_unpaid[0]["body"].contains("Luis") and r_unpaid[0]["body"].contains("pago"),
		"unpaid resignation notice names employee and reason")
	_check(r_disc.size() == 1 and r_disc[0]["body"].contains("Eva") and r_disc[0]["body"].contains("disciplina"),
		"discipline resignation notice names employee and reason")
	_check(resign_crews.publish_resignation_notice({"id": &"employee_1", "display_name": "Ana", "reason": &"stress", "day": 2}).is_empty(),
		"resignation notice deduplicates per employee and day")
	var resign_restore = OfficeCrewsScript.new()
	_check(resign_restore.from_save(resign_crews.to_save()) and resign_restore.get_messages().size() == 3,
		"resignation notices survive save round trip")
	if failures == 0:
		print("test_office_crews: all checks passed")
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	if ok:
		return
	failures += 1
	printerr("FAIL: ", label)
