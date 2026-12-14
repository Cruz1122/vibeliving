extends SceneTree
## Integration test for the 09:00 pre-deadline pay-box Crews warning (T-506, GDD-D1):
## - Pre-deadline unpaid boxes (`missed == 0`) warn at 09:00 naming employee & deadline.
## - One day produces exactly one notification cue and one stress charge, even with
##   multiple unpaid employees and across later hour ticks.
## - When Crews is offline at 09:00 (`EVENT_CONNECTIVITY`), the warning queues and
##   delivers once Crews becomes available again.
## - Overdue boxes (`missed > 0`) do not post a second 09:00 warning (covered by pay notice).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_payroll_warning.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	root.add_child(app)
	var flow: Node = app.get_node(^"SessionFlow")
	var title: Control = app.presentation_mount.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(app.presentation_mount.get_node(^"CharacterCreator") as Control).confirm()
	var intro: Control = app.presentation_mount.get_node(^"IntroCinematic")
	intro.cinematic_finished.emit(&"intro_resignation")
	await process_frame

	# Unlock Startup and build two ready workstations.
	flow.company.set_run_seed(1337)
	flow.economy.credit(40000, &"payroll_warning_test")
	var door: Node3D = flow._world.office_entrance(&"startup")
	door._toggle(&"playtest_door", flow._player)
	var startup: Node3D = flow._world.get_node(^"StartupOffice")
	var desk1_at := startup.to_global(Vector3(-1.0, 0.12, 1.55))
	var desk1: int = _place_workstation(flow, desk1_at)
	var desk2_at := startup.to_global(Vector3(1.2, 0.12, 1.55))
	var desk2: int = _place_workstation(flow, desk2_at)

	# 1. Two pre-deadline unpaid employees at 09:00 -> both named in Crews,
	#    and the whole day produces exactly 1 notification cue and 1 stress charge.
	var candidates: Array[Dictionary] = flow.company.get_candidates()
	flow._phone.hire_requested.emit(candidates[0]["id"])
	flow._phone.hire_requested.emit(candidates[1]["id"])
	flow._open_office_assignment(desk1)
	flow._assign_office_employee(0)
	flow._office_assignment.hide()
	flow._open_office_assignment(desk2)
	flow._assign_office_employee(1)
	flow._office_assignment.hide()
	var employees: Array[Dictionary] = flow.company.get_employees()
	var emp1: Dictionary = employees[0]
	var emp2: Dictionary = employees[1]
	_check(emp1["station_id"] != &"" and emp2["station_id"] != &"" and emp1["station_id"] != emp2["station_id"],
		"setup: both employees seated at distinct ready desks")

	var vitals: VitalsState = flow.app.get_player_vitals()
	vitals.set_bar_value(&"stress", 0.20)
	var crews_notifies: Array[int] = [0]
	flow._phone.notification_posted.connect(func(app_id: StringName) -> void:
		if app_id == &"crews":
			crews_notifies[0] += 1)
	var cues_before: int = flow._audio.get_play_count(&"notification")
	var stress_before: float = vitals.get_bar_value(&"stress")
	var banner_stress: float = flow.EVENTS_CONFIG.crews_banner_stress_delta / 100.0

	flow._on_hour_changed(9)
	var msg1 := _find_crews_message(flow._phone, StringName("payroll_warning_%s_1" % emp1["id"]))
	var msg2 := _find_crews_message(flow._phone, StringName("payroll_warning_%s_1" % emp2["id"]))
	_check(not msg1.is_empty() and not msg2.is_empty(),
		"09:00 posts Crews warnings for both pre-deadline unpaid employees")
	_check(str(msg1.get("body", "")).contains(emp1["display_name"]) and str(msg1.get("body", "")).contains("día 1"),
		"first warning names employee and day-1 deadline, got '%s'" % msg1.get("body", ""))
	_check(str(msg2.get("body", "")).contains(emp2["display_name"]) and str(msg2.get("body", "")).contains("día 1"),
		"second warning names employee and day-1 deadline, got '%s'" % msg2.get("body", ""))

	var cues_after_9: int = flow._audio.get_play_count(&"notification")
	var stress_after_9: float = vitals.get_bar_value(&"stress")
	var day1_stress_delta: float = stress_after_9 - stress_before
	_check(crews_notifies[0] == 1,
		"2 unpaid employees at 09:00 post exactly 1 Crews notification (got %d)" % crews_notifies[0])
	_check(cues_after_9 - cues_before == 1,
		"2 unpaid employees at 09:00 produce exactly 1 notification cue (got %d)" % (cues_after_9 - cues_before))
	_check(day1_stress_delta >= banner_stress - 0.001 and day1_stress_delta < banner_stress * 2.0,
		"2 unpaid employees at 09:00 produce exactly 1 stress charge (got %.4f)" % day1_stress_delta)

	# Later hours on the same day add no duplicate warnings, notifications or stress charges.
	var count_after_9: int = _count_payroll_warnings(flow._phone)
	for hour: int in [12, 15, 17]:
		flow._on_hour_changed(hour)
	_check(_count_payroll_warnings(flow._phone) == count_after_9,
		"later hours on day 1 do not duplicate payroll warnings")
	_check(crews_notifies[0] == 1,
		"one day produces exactly 1 Crews notification across 09:00-17:00 (got %d)" % crews_notifies[0])
	_check(flow._audio.get_play_count(&"notification") == cues_after_9,
		"one day produces exactly 1 notification cue across 09:00-17:00")
	_check(is_equal_approx(vitals.get_bar_value(&"stress"), stress_after_9),
		"one day produces exactly 1 stress charge across 09:00-17:00")

	# 2. Overdue box (`missed > 0`) on day 2 must NOT post a second 09:00 warning
	#    (covered by the existing missed-pay notice).
	flow.session.clock.sleep()
	_check(flow.company.get_pay_box(emp1["id"])["missed"] == 2, "emp1 box records missed day 2")
	var cues_day2_before: int = flow._audio.get_play_count(&"notification")
	var stress_day2_before: float = vitals.get_bar_value(&"stress")
	flow._on_hour_changed(9)
	_check(_find_crews_message(flow._phone, StringName("payroll_warning_%s_2" % emp1["id"])).is_empty(),
		"overdue employee (missed > 0) gets no second 09:00 Crews payroll warning")
	_check(flow._audio.get_play_count(&"notification") == cues_day2_before,
		"overdue 09:00 adds 0 payroll warning notification cues")
	_check(is_equal_approx(vitals.get_bar_value(&"stress"), stress_day2_before),
		"overdue 09:00 adds 0 payroll warning stress charges")

	# 3. Crews outage (`EVENT_CONNECTIVITY`) active at 09:00 queues the pre-deadline
	#    warning and delivers it once Crews becomes available again.
	_check(flow.company.fire(emp1["id"]) and flow.company.fire(emp2["id"]), "desks freed for fresh hire")
	flow.session.clock.sleep()
	var day3_candidates: Array[Dictionary] = flow.company.get_candidates()
	flow._phone.hire_requested.emit(day3_candidates[0]["id"])
	flow._open_office_assignment(desk1)
	flow._assign_office_employee(0)
	flow._office_assignment.hide()
	var fresh_emp: Dictionary = flow.company.get_employees()[0]
	_check(not fresh_emp.is_empty(), "setup: fresh day-3 employee seated")
	_check(flow.company.get_pay_box(fresh_emp["id"])["missed"] == 0, "setup: fresh employee is pre-deadline (missed == 0)")

	_check(flow.events.trigger_event(UnexpectedEvents.EVENT_CONNECTIVITY), "setup: Crews connectivity outage active")
	_check(not flow._crews_available(), "setup: Crews is unavailable during outage")
	vitals.set_bar_value(&"stress", 0.20)
	var outage_notifies_before: int = crews_notifies[0]
	var outage_cues_before: int = flow._audio.get_play_count(&"notification")
	var outage_stress_before: float = vitals.get_bar_value(&"stress")
	var day3_warn_id := StringName("payroll_warning_%s_3" % fresh_emp["id"])

	# At 09:00 while Crews is offline, the warning stays queued (0 messages/notifications).
	flow._payroll_warning_pending_day = flow.session.clock.get_day()
	flow._flush_payroll_warnings()
	_check(flow._payroll_warning_pending_day == 3, "warning stays queued while Crews is offline")
	_check(_find_crews_message(flow._phone, day3_warn_id).is_empty(),
		"during Crews outage at 09:00, warning is queued rather than posted immediately")
	_check(crews_notifies[0] == outage_notifies_before and flow._audio.get_play_count(&"notification") == outage_cues_before,
		"during Crews outage at 09:00, 0 notifications fire")

	# When the 1-hour connectivity outage ends on hour tick, event_ended flushes the queue.
	flow._on_hour_changed(9)
	_check(flow._crews_available(), "setup: Crews recovered after connectivity outage ended")
	var queued_msg := _find_crews_message(flow._phone, day3_warn_id)
	_check(not queued_msg.is_empty(), "queued 09:00 warning is delivered once Crews recovers")
	_check(str(queued_msg.get("body", "")).contains(fresh_emp["display_name"]) and str(queued_msg.get("body", "")).contains("día 3"),
		"delivered queued warning names employee and day-3 deadline, got '%s'" % queued_msg.get("body", ""))
	_check(crews_notifies[0] - outage_notifies_before == 1,
		"queued warning posts exactly 1 Crews notification on recovery (got %d)" % (crews_notifies[0] - outage_notifies_before))
	_check(flow._audio.get_play_count(&"notification") - outage_cues_before == 1,
		"queued warning fires exactly 1 notification cue on recovery (got %d)" % (flow._audio.get_play_count(&"notification") - outage_cues_before))
	var recovery_stress_delta: float = vitals.get_bar_value(&"stress") - outage_stress_before
	_check(is_equal_approx(recovery_stress_delta, day1_stress_delta),
		"queued warning charges stress exactly once on recovery (got %.4f vs %.4f)" % [recovery_stress_delta, day1_stress_delta])
	flow._on_hour_changed(12)
	_check(crews_notifies[0] - outage_notifies_before == 1,
		"later hour ticks do not re-notify after queued warning recovery")

	app.queue_free()
	await process_frame
	if _failures == 0:
		print("PASS test_payroll_warning")
	else:
		printerr("FAIL test_payroll_warning: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _place_workstation(flow: Node, desk_at: Vector3) -> int:
	var desk: int = _place(flow, &"escritorio", desk_at)
	var desk_model: Node3D = flow._placed_furniture[desk]
	var bounds: AABB = flow._world._bounds(desk_model)
	_place(flow, &"computer_desktop", desk_model.to_global(Vector3(0.0, bounds.end.y + 0.025, 0.0)))
	_place(flow, &"silla_gaming", desk_at + Vector3(0, 0, 0.75))
	return desk


func _place(flow: Node, product: StringName, origin: Vector3, yaw := 0.0) -> int:
	assert(flow._inventory.grant(product) == 1)
	var unit: int = flow._inventory.available_units(product).back()
	flow._confirm_furniture(unit, Transform3D(Basis(Vector3.UP, yaw), origin))
	assert(flow._placed_furniture.has(unit))
	return unit


func _find_crews_message(phone: Control, target_id: StringName) -> Dictionary:
	for message: Dictionary in phone.get_crews_messages():
		if message.get("id", &"") == target_id:
			return message
	return {}


func _count_payroll_warnings(phone: Control) -> int:
	var count := 0
	for message: Dictionary in phone.get_crews_messages():
		if String(message.get("id", &"")).begins_with("payroll_warning_"):
			count += 1
	return count


func _check(ok: bool, message: String) -> void:
	if ok:
		return
	_failures += 1
	printerr("  failed: %s" % message)
