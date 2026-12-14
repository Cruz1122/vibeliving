extends SceneTree
## A late project with its work complete offers a recovery meeting (CON-021,
## OQ-10): the card books an appointment with the recovery context and a perfect
## meeting delivers the contract at full price instead of the late ratio.
## Run: godot --headless --path . -s res://tests/integration/test_recovery_meeting_flow.gd

const MAIN := preload("res://game/app/app_root.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"
const CANCELLED_DATA: ContractData = preload("res://game/content/contracts/freelancer/freelancer_02.tres")
const DELIVERED_DATA: ContractData = preload("res://game/content/contracts/freelancer/freelancer_03.tres")

var _failures := 0
var _save_path := "user://recovery_meeting_flow_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow := app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node("TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.events.from_save({"last_day": 999, "active": []})

	var phone: Control = ui.get_node("Phone")
	phone.linkedout_profile_submitted.emit()
	phone.contract_accept_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"active", "the intro project is active")

	# A project worked after an acquisition meeting carries its resolved appointment.
	flow.appointments.schedule(INTRO_ID, 1, &"freelancer")
	flow.appointments.begin(INTRO_ID)
	flow.appointments.finish(INTRO_ID)
	flow.contracts.add_work(INTRO_ID, flow.contracts.get_work_required(INTRO_ID))
	var clock: GameClock = flow.session.clock
	while clock.get_day() <= flow.contracts.get_deadline_day(INTRO_ID):
		clock.sleep()
	_check(flow.contracts.get_status(INTRO_ID) == &"late", "the finished project went late")
	_check(flow.contracts.get_remaining_work(INTRO_ID) <= 0.0, "the late project has no work left")

	var shown := _shown(phone)
	_check(shown.get("state") == &"late" and shown.get("work_done") == shown.get("work_required"),
		"the phone card receives the late project with its work complete")

	phone.recovery_requested.emit(INTRO_ID)
	_check(flow.appointments.get_context(INTRO_ID) == &"recovery",
		"the late card books a recovery appointment")
	_check(flow.appointments.get_state(INTRO_ID) == &"scheduled",
		"the recovery appointment is scheduled")
	_check(flow.contracts.get_status(INTRO_ID) == &"late",
		"the contract stays late until the meeting resolves it")

	# Sleeping through the recovery day loses the meeting, not the project.
	clock.sleep()
	clock.sleep()
	_check(flow.appointments.get_state(INTRO_ID) == &"lost", "a missed recovery appointment is lost")
	_check(flow.contracts.get_status(INTRO_ID) == &"late", "a missed recovery leaves the project late")
	phone.recovery_requested.emit(INTRO_ID)
	_check(flow.appointments.get_state(INTRO_ID) == &"scheduled" \
			and flow.appointments.get_context(INTRO_ID) == &"recovery",
		"the player can ask for the recovery again")

	var balance: int = flow.economy.get_balance()
	_check(flow.aserrador_meeting.start(&"recovery_test", INTRO_ID, AserradorRules.CONTEXT_RECOVERY),
		"the recovery meeting starts on the late contract")
	for index: int in flow.aserrador_meeting.get_phrase_count():
		flow.aserrador_meeting.resolve_phrase(index, true)
	_check(flow.aserrador_meeting.close() == AserradorRules.RESULT_PERFECT,
		"all phrases right is a perfect recovery")
	_check(flow.contracts.get_status(INTRO_ID) == &"delivered",
		"a perfect recovery delivers the contract")
	_check(flow.economy.get_balance() > balance, "the recovery pays")

	_check_booking_follows_the_late_project(flow, phone, CANCELLED_DATA, &"cancel")
	_check_booking_follows_the_late_project(flow, phone, DELIVERED_DATA, &"deliver")

	app.free()
	DirAccess.remove_absolute(_save_path)
	if _failures == 0:
		print("PASS test_recovery_meeting_flow")
	quit(0 if _failures == 0 else 1)


## A recovery meeting is booked for a late project; the project then leaves late
## another way. The booking must go with it, or the client would come to a meeting
## that cannot start.
func _check_booking_follows_the_late_project(
	flow: Node, phone: Control, data: ContractData, leaves_by: StringName
) -> void:
	var id: StringName = data.id
	var day: int = flow.session.clock.get_day()
	flow.contracts.add_offer(flow._content.offer_definition(data))
	flow.contracts.schedule_offer(id, day)
	flow.contracts.open_project(id, day)
	flow.contracts.add_work(id, flow.contracts.get_work_required(id))
	flow.contracts.advance_day(flow.contracts.get_deadline_day(id) + 1)
	_check(flow.contracts.get_status(id) == &"late", "%s: the project is late with its work done" % id)
	phone.recovery_requested.emit(id)
	_check(flow.appointments.get_state(id) == &"scheduled", "%s: the recovery is booked" % id)
	if leaves_by == &"cancel":
		phone.contract_cancel_requested.emit(id)
		_check(flow.contracts.get_status(id) == &"cancelled", "%s: the late project is cancelled" % id)
	else:
		phone.delivery_requested.emit(id)
		_check(flow.contracts.get_status(id) == &"delivered", "%s: the late project is delivered" % id)
	_check(flow.appointments.get_state(id) == &"", "%s: its recovery booking is released (%s)" % [id, leaves_by])
	_check(not flow.appointments.has_scheduled_on(day + 1), "%s: no meeting waits for it" % id)


func _shown(phone: Control) -> Dictionary:
	for entry: Dictionary in phone.get_contracts():
		if entry["id"] == INTRO_ID:
			return entry
	return {}


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL test_recovery_meeting_flow: %s" % message)
