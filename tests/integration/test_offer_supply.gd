extends SceneTree
## Integration test for offer supply cadence (T-402, X-D5, BAL-D3).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_offer_supply.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYGROUND_MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"

const COMPLETED_BEFORE_M06: Array[StringName] = [
	&"m01_first_steps",
	&"m02_phone_unemployment",
	&"m04_dashboard_nobody_asked",
	&"m05_sleep_for_the_weak",
	&"m03_basic_consumerism",
	&"m07_home_showroom",
]
const COMPLETED_WITH_M06: Array[StringName] = [
	&"m01_first_steps",
	&"m02_phone_unemployment",
	&"m04_dashboard_nobody_asked",
	&"m05_sleep_for_the_weak",
	&"m03_basic_consumerism",
	&"m07_home_showroom",
	&"m06_boss_does_not_love_you",
]

var _failures := 0
var _save_path := "user://offer_supply_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_remove_save()
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	app.world_scene = PLAYGROUND_MAP
	app.physical_displays = false
	root.add_child(app)

	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	ui.get_node("IntroCinematic").cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.events.from_save({"last_day": 999, "active": []})

	# Finish intro contract on day 1.
	flow.contracts.accept(INTRO_ID, 1)
	flow.contracts.add_work(INTRO_ID, flow.contracts.get_work_required(INTRO_ID))
	flow._deliver_contract(INTRO_ID)
	_check(flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER).is_empty(),
		"day 1 intro delivery publishes no board offers")

	# Before m06: tutorial 1-contract cap applies.
	_set_missions(flow, &"m06_boss_does_not_love_you", COMPLETED_BEFORE_M06)
	_advance_to_day(flow, 2)
	var day2_offers: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	_check(day2_offers.size() == 1,
		"before m06, Freelancer day 2 publishes 1 offer (got %d)" % day2_offers.size())

	# With 1 active project before m06, day 3 publishes no new offers.
	var first_id: StringName = day2_offers[0] if not day2_offers.is_empty() else &""
	if first_id != &"":
		flow.contracts.accept(first_id, 2)
	_advance_to_day(flow, 3)
	_check(flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER).is_empty(),
		"before m06, Freelancer with one active project receives no offers")

	# X-D5: a LATE contract never counts toward the tutorial 1-contract cap.
	if first_id != &"":
		var deadline_day: int = flow.contracts.get_deadline_day(first_id)
		_advance_to_day(flow, deadline_day + 1)
		_check(flow.contracts.get_status(first_id) == ContractsState.STATUS_LATE,
			"first project becomes late past deadline")
		var offers_while_late: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
		_check(offers_while_late.size() == 1,
			"before m06, a LATE contract does not block the tutorial offer (got %d)" % offers_while_late.size())
		# Cancel the late contract and decline the tutorial offer for a clean post-m06 setup.
		flow.contracts.cancel(first_id)
		for oid: StringName in offers_while_late:
			flow.contracts.decline_offer(oid)

	# After m06: Freelancer keeps up to 3 open contracts (including LATE).
	_set_missions(flow, &"m08_dopamine_express", COMPLETED_WITH_M06)
	var day_after_m06: int = flow.session.clock.get_day() + 1
	_advance_to_day(flow, day_after_m06)
	var post_m06_offers: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	_check(post_m06_offers.size() == 3,
		"after m06, Freelancer day start tops up to 3 open offers (got %d)" % post_m06_offers.size())

	# Keep 1 active project and decline the other 2 offers; next day tops up by 2 -> 3 open.
	var active_id: StringName = post_m06_offers[0] if post_m06_offers.size() >= 1 else &""
	if active_id != &"":
		flow.contracts.accept(active_id, day_after_m06)
	for i: int in range(1, post_m06_offers.size()):
		flow.contracts.decline_offer(post_m06_offers[i])
	var next_day: int = day_after_m06 + 1
	_advance_to_day(flow, next_day)
	var topped_offers: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	_check(topped_offers.size() == 2,
		"after m06, Freelancer with one active project still receives 2 offers to reach 3 open (got %d)" % topped_offers.size())

	# Delivering a Freelancer contract immediately publishes a replacement offer the same day.
	if active_id != &"":
		flow.contracts.add_work(active_id, flow.contracts.get_work_required(active_id))
		flow._deliver_contract(active_id)
		var offers_after_delivery: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
		_check(offers_after_delivery.size() == 3,
			"delivering a Freelancer contract tops up offers back to 3 on the same day (got %d)" % offers_after_delivery.size())

	# After m06, LATE contracts DO count toward the 3-open limit (X-D5).
	var late_check_offers: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if late_check_offers.size() >= 3:
		var late_candidate: StringName = late_check_offers[0]
		var accept_day: int = flow.session.clock.get_day()
		flow.contracts.accept(late_candidate, accept_day)
		var late_day: int = flow.contracts.get_deadline_day(late_candidate) + 1
		_advance_to_day(flow, late_day)
		_check(flow.contracts.get_status(late_candidate) == ContractsState.STATUS_LATE,
			"post-m06 project becomes late past deadline")
		var waiting_with_late: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
		_check(waiting_with_late.size() == 2,
			"after m06, 1 LATE + 2 offers already fills the 3-open limit (got %d offers)" % waiting_with_late.size())
		flow.contracts.cancel(late_candidate)

	# Freelancer schedules up to 3 meetings on the same day. Runs after the LATE
	# check because a scheduled-but-unmet appointment would mark its project lost.
	_advance_to_day(flow, flow.session.clock.get_day() + 1)
	var appt_day: int = flow.session.clock.get_day()
	var current_offers: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	if current_offers.size() >= 3:
		var d0: int = flow.appointments.schedule(current_offers[0], appt_day, &"freelancer")
		var d1: int = flow.appointments.schedule(current_offers[1], appt_day, &"freelancer")
		var d2: int = flow.appointments.schedule(current_offers[2], appt_day, &"freelancer")
		_check(d0 == appt_day + 1 and d1 == appt_day + 1 and d2 == appt_day + 1,
			"Freelancer schedules up to 3 meetings on the next day (got %d, %d, %d)" % [d0, d1, d2])

	# Startup: pending negotiation + 1 waiting offer still tops up to offers_per_day (3 waiting offers).
	flow.economy.credit(5000 - flow.economy.get_balance(), &"startup_fixture")
	flow.progression.try_promote(&"startup", flow.session.clock.get_day())
	flow._configure_stage()
	for oid: StringName in flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER):
		flow.contracts.decline_offer(oid)
	var startup_day: int = flow.session.clock.get_day() + 1
	_advance_to_day(flow, startup_day)
	var startup_offers: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
	_check(startup_offers.size() == 3,
		"Startup day start publishes 3 offers (got %d)" % startup_offers.size())
	if startup_offers.size() >= 3:
		# Move one to negotiation, decline one, leave one waiting.
		flow.contracts.schedule_offer(startup_offers[0], startup_day)
		flow.contracts.decline_offer(startup_offers[1])
		_advance_to_day(flow, startup_day + 1)
		var after_startup_day: Array[StringName] = flow.contracts.get_ids_with_status(ContractsState.STATUS_OFFER)
		_check(after_startup_day.size() == 3,
			"Startup with 1 waiting offer and 1 negotiation tops up to 3 waiting offers (got %d)" % after_startup_day.size())

	app.free()
	await create_timer(0.2).timeout
	_remove_save()
	if _failures == 0:
		print("PASS test_offer_supply (integration)")
	else:
		printerr("FAIL test_offer_supply (integration): %d failure(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _set_missions(flow: Node, active: StringName, completed: Array[StringName]) -> void:
	flow._milestones.set_mission_state({
		&"active_mission": active,
		&"completed_missions": completed.duplicate(),
		&"task_progress": {},
		&"counters": {},
	})
	flow.get_mission_manager().restore_or_bootstrap()


func _advance_to_day(flow: Node, target_day: int) -> void:
	var current: int = flow.session.clock.get_day()
	while current < target_day:
		current += 1
		flow.session.clock.from_save({"day": current, "elapsed": 0.0})
		flow._on_day_changed(current)


func _remove_save() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_offer_supply: %s" % message)
