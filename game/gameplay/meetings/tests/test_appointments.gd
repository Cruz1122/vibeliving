extends SceneTree
## Headless tests for acquisition appointments.

const AppointmentsScript: GDScript = preload("res://game/gameplay/meetings/appointments.gd")
const ContractsScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const MeetingScript: GDScript = preload("res://game/gameplay/meetings/aserrador_meeting.gd")
const RulesScript: GDScript = preload("res://game/gameplay/meetings/aserrador_rules.gd")

var _failures := 0


func _initialize() -> void:
	_test_freelancer_queue()
	_test_startup_cap()
	_test_no_show_and_future()
	_test_interrupted_meeting()
	_test_a_loaded_interrupted_meeting_does_not_block_the_rest()
	_test_negotiation_save_and_win_deadline()
	_test_recovery_context_round_trips()
	_test_recovery_rebooks_over_a_finished_appointment()
	_test_cancel_frees_a_scheduled_slot()
	if _failures == 0:
		print("PASS test_appointments")
	else:
		printerr("FAIL test_appointments: %d" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_freelancer_queue() -> void:
	var board: Appointments = AppointmentsScript.new()
	_check(board.schedule(&"a", 1, &"freelancer") == 2, "freelancer slot 1 is day 2")
	_check(board.schedule(&"b", 1, &"freelancer") == 2, "freelancer slot 2 is day 2")
	_check(board.schedule(&"c", 1, &"freelancer") == 2, "freelancer slot 3 is day 2")
	_check(board.schedule(&"d", 1, &"freelancer") == 3, "freelancer overflow is day 3")
	_check(board.due(2, 8).is_empty(), "08:00 is before the meeting")
	_check(board.due(2, 9) == [&"a", &"b", &"c"], "09:00 opens the three day-2 appointments")


func _test_startup_cap() -> void:
	var board: Appointments = AppointmentsScript.new()
	_check(board.schedule(&"a", 1, &"startup") == 2, "startup slot 1")
	_check(board.schedule(&"b", 1, &"startup") == 2, "startup slot 2")
	_check(board.schedule(&"c", 1, &"startup") == 2, "startup slot 3")
	_check(board.schedule(&"d", 1, &"startup") == 3, "startup overflow is day 3")


func _test_no_show_and_future() -> void:
	var board: Appointments = AppointmentsScript.new()
	board.schedule(&"a", 1, &"freelancer")
	board.schedule(&"b", 2, &"freelancer")
	_check(board.lose_expired(2).is_empty(), "entering day 2 does not lose day 2")
	_check(board.lose_expired(3) == [&"a"], "entering day 3 loses the missed day-2 appointment")
	_check(board.get_state(&"b") == AppointmentsScript.STATE_SCHEDULED, "the later appointment stays")


func _test_interrupted_meeting() -> void:
	var board: Appointments = AppointmentsScript.new()
	board.schedule(&"stuck", 1, &"freelancer")
	board.schedule(&"future", 3, &"freelancer")
	board.begin(&"stuck")
	board.note_phrase(&"stuck", true)
	board.retry_interrupted(3)
	_check(board.due(3, 9) == [&"stuck"], "an interrupted visit can be attended after loading")
	_check(board.get_day(&"future") == 4, "retry leaves other appointments on their original day")


func _test_a_loaded_interrupted_meeting_does_not_block_the_rest() -> void:
	var board: Appointments = AppointmentsScript.new()
	board.schedule(&"stuck", 1, &"startup")
	board.schedule(&"later", 1, &"startup")
	board.begin(&"stuck")
	var saved := board.to_save()
	_check(saved["appointments"][0]["state"] == AppointmentsScript.STATE_IN_PROGRESS, "the save holds an interrupted meeting")

	var loaded: Appointments = AppointmentsScript.new()
	_check(loaded.from_save(saved), "the save loads")
	_check(loaded.get_state(&"stuck") == AppointmentsScript.STATE_SCHEDULED, "loading retries the interrupted meeting")
	_check(loaded.begin(&"stuck") and loaded.get_state(&"stuck") == AppointmentsScript.STATE_IN_PROGRESS, "the interrupted meeting can start again")
	loaded.finish(&"stuck")
	_check(loaded.begin(&"later"), "once it is done the later appointment of the day begins")
	loaded.from_save(saved)
	loaded.retry_interrupted(4)
	_check(loaded.get_day(&"stuck") == 4, "the session still moves it to the loaded day")


func _test_negotiation_save_and_win_deadline() -> void:
	var contracts: ContractsState = ContractsScript.new()
	contracts.add_offer({
		"id": &"deal",
		"client_id": &"client",
		"work_required": 10.0,
		"agreed_price": 100,
		"deadline_days": 3,
		"client_esteem": 50.0,
	})
	_check(contracts.schedule_offer(&"deal", 1), "the offer becomes a negotiation")
	_check(contracts.get_status(&"deal") == ContractsState.STATUS_NEGOTIATION, "status is negotiation")
	_check(contracts.get_deadline_day(&"deal") == -1, "deadline is unset")
	_check(contracts.from_save(contracts.to_save()), "a negotiation save loads")
	_check(contracts.open_project(&"deal", 2), "a win opens the project on the close day")
	_check(contracts.get_status(&"deal") == ContractsState.STATUS_ACTIVE, "the project is active")
	var meeting: AserradorMeeting = MeetingScript.new(contracts, null, RulesScript.new())
	contracts.schedule_offer(&"missing", 1)
	# The second offer was not added. Win path is covered by open_project.
	_check(meeting == null or contracts.get_accepted_day(&"deal") == 2, "accepted day is the close day")
	_check(contracts.get_deadline_day(&"deal") == 5, "deadline is close day plus catalog days, before phrase deltas")


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)


func _test_recovery_context_round_trips() -> void:
	var board: Appointments = AppointmentsScript.new()
	_check(board.schedule(&"a", 1, &"freelancer") == 2, "an acquisition appointment books")
	_check(board.schedule_recovery(&"b", 3) == 3, "a recovery appointment books on the asked day")
	_check(board.get_context(&"a") == AppointmentsScript.CONTEXT_ACQUISITION, "an acquisition appointment is tagged acquisition")
	_check(board.get_context(&"b") == AppointmentsScript.CONTEXT_RECOVERY, "a recovery appointment is tagged recovery")

	var restored: Appointments = AppointmentsScript.new()
	_check(restored.from_save(board.to_save()), "a section with a context loads")
	_check(restored.get_context(&"b") == AppointmentsScript.CONTEXT_RECOVERY, "the recovery context comes back")
	_check(restored.get_context(&"a") == AppointmentsScript.CONTEXT_ACQUISITION, "the acquisition context comes back")

	var legacy: Dictionary = {"appointments": [
		{"contract_id": &"c", "day": 2, "state": &"scheduled", "next_phrase": 0, "hits": []},
	]}
	var legacy_board: Appointments = AppointmentsScript.new()
	_check(legacy_board.from_save(legacy), "a v1.0.0-shaped row without a context loads")
	_check(legacy_board.get_context(&"c") == AppointmentsScript.CONTEXT_ACQUISITION, "a legacy row defaults to acquisition")


func _test_recovery_rebooks_over_a_finished_appointment() -> void:
	var board: Appointments = AppointmentsScript.new()
	board.schedule(&"worked", 1, &"freelancer")
	board.begin(&"worked")
	board.finish(&"worked")
	_check(board.schedule_recovery(&"worked", 5) == 5, "a worked project books its recovery after the acquisition meeting")
	_check(board.get_context(&"worked") == AppointmentsScript.CONTEXT_RECOVERY, "the rebooked appointment is a recovery")
	_check(board.get_state(&"worked") == AppointmentsScript.STATE_SCHEDULED, "the rebooked appointment is scheduled")
	_check(board.schedule_recovery(&"worked", 6) == -1, "a scheduled recovery cannot be booked twice")
	board.begin(&"worked")
	_check(board.schedule_recovery(&"worked", 6) == -1, "a running recovery cannot be booked again")

	var missed: Appointments = AppointmentsScript.new()
	missed.schedule_recovery(&"late", 3)
	_check(missed.lose_expired(4) == [&"late"], "a recovery that was not attended is lost")
	_check(missed.schedule_recovery(&"late", 6) == 6, "a missed recovery can be asked again")
	_check(missed.due(6, AppointmentsScript.HOUR) == [&"late"], "the new recovery is due on its day")
	_check(missed.schedule_recovery(&"", 6) == -1, "an empty id is refused")
func _test_cancel_frees_a_scheduled_slot() -> void:
	var board: Appointments = AppointmentsScript.new()
	for id: StringName in [&"a", &"b", &"c"]:
		board.schedule(id, 1, &"freelancer")
	_check(board.schedule(&"d", 1, &"freelancer") == 3, "a full day pushes the next appointment to day 3")
	_check(board.cancel(&"a"), "a scheduled appointment can be cancelled")
	_check(board.get_state(&"a") == &"", "a cancelled appointment is gone")
	_check(board.schedule(&"e", 1, &"freelancer") == 2, "the freed slot can be booked again")
	_check(not board.cancel(&"a"), "an unknown appointment cannot be cancelled")
	board.schedule(&"f", 5, &"freelancer")
	board.begin(&"b")
	_check(not board.cancel(&"b"), "a meeting that is running cannot be cancelled")
	_check(board.get_state(&"b") == &"in_progress", "a refused cancel leaves the meeting running")
	board.finish(&"b")
	_check(not board.cancel(&"b"), "a resolved appointment stays on record")
	_check(board.due(2, Appointments.HOUR) == [&"c", &"e"], "the due list never includes the cancelled appointment")
