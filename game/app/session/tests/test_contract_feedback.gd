extends SceneTree
## Contract lifecycle messages tell the truth and the next step (T-308): the tutorial
## pitch matches the tutorial flow, a late delivery says "Llegó tarde" with its quality,
## and a refused Aceptar says what is missing and where without re-marking the pitch.
## Run: godot --headless --path . -s res://game/app/session/tests/test_contract_feedback.gd

const APP := preload("res://game/app/app_root.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"
const ContractMessages := preload("res://game/app/session/contract_messages.gd")

var _failures := 0
var _save_path := "user://contract_feedback_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var flow: Node = app.get_node(^"SessionFlow")
	var ui := app.presentation_mount
	var title: Control = ui.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node(^"CharacterCreator") as Control).confirm()
	(ui.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	flow.events.from_save({"last_day": 999, "active": []})
	var phone: Control = flow._phone
	phone.linkedout_profile_submitted.emit()

	_late_label_counts_hours()
	_intro_pitch_matches_the_tutorial(phone)
	await _late_delivery_says_so(flow, phone)
	await _refused_accept_says_what_and_where(flow, phone)

	app.free()
	DirAccess.remove_absolute(_save_path)
	if _failures == 0:
		print("PASS test_contract_feedback")
	quit(0 if _failures == 0 else 1)


## Lateness follows the domain's deadline hour, so a project late the same day says so.
func _late_label_counts_hours() -> void:
	_check(ContractMessages.late_label(0) == "" and ContractMessages.late_label(-3) == "", "on time at or before the deadline hour")
	_check(ContractMessages.late_label(5) == "5 h", "five hours late the same day: '%s'" % ContractMessages.late_label(5))
	_check(ContractMessages.late_label(24) == "1 día" and ContractMessages.late_label(50) == "2 días", "late by whole days")


func _intro_pitch_matches_the_tutorial(phone: Control) -> void:
	var pitch := _message(phone, StringName("offer_pitch:%s" % INTRO_ID))
	var body := String(pitch.get("body", "")).to_lower()
	_check(not pitch.is_empty(), "the tutorial offer has a pitch")
	_check(not body.contains("rechaza") and not body.contains("reunión") and not body.contains("nos vemos"),
		"the tutorial pitch neither invites rejecting nor promises a meeting: '%s'" % body)
	_check(body.contains("hoy"), "the tutorial pitch says the work starts today: '%s'" % body)


func _late_delivery_says_so(flow: Node, phone: Control) -> void:
	phone.contract_accept_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"active", "the intro project is active")
	var clock: GameClock = flow.session.clock
	while clock.get_day() <= flow.contracts.get_deadline_day(INTRO_ID):
		clock.sleep()
	await process_frame
	flow.contracts.add_work(INTRO_ID, flow.contracts.get_remaining_work(INTRO_ID))
	_check(flow.contracts.get_status(INTRO_ID) == &"late", "the intro project went late")
	var hours_late: int = -flow.contracts.get_hours_until_deadline(INTRO_ID, clock.get_day(), clock.get_hour())
	phone.delivery_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"delivered", "the late project is delivered")
	var reply := _message(phone, StringName("delivery:%s" % INTRO_ID))
	var notes := Array(reply.get("delivery_note", []))
	var late_line := "Llegó tarde: %s" % ContractMessages.late_label(hours_late)
	_check(notes.has(late_line), "the client's answer says '%s': %s" % [late_line, notes])
	_check(notes.any(func(note: String) -> bool: return note.begins_with("Calidad: ")),
		"the client's answer names the quality: %s" % [notes])


func _refused_accept_says_what_and_where(flow: Node, phone: Control) -> void:
	_check(not flow.is_meeting_ready(), "a new home has no meeting table and chairs")
	var offers: Array = flow.contracts.get_ids_with_status(&"offer").filter(func(id: StringName) -> bool:
		return id != INTRO_ID)
	_check(not offers.is_empty(), "a delivered Freelancer receives a new offer")
	if offers.is_empty():
		return
	var offer: StringName = offers[0]
	var pitch_id := StringName("offer_pitch:%s" % offer)
	_check(not _message(phone, pitch_id).is_empty(), "the offer has a pitch")
	phone.set_chat_message_read(pitch_id, true)
	var unread_before: int = phone.get_chat_unread_count()
	phone.contract_accept_requested.emit(offer)
	await process_frame
	_check(flow.contracts.get_status(offer) == &"offer", "the offer stays an offer without meeting furniture")
	_check(_message(phone, pitch_id).get("unread", true) == false, "the pitch is not marked unread again")
	_check(phone.get_chat_unread_count() == unread_before, "the refusal adds no unread badge")
	var client: String = _message(phone, pitch_id)["sender"]
	var refusal := _message(phone, StringName("offer_blocked:%s" % offer))
	var text := String(refusal.get("body", ""))
	_check(refusal.get("sender", "") == client, "the refusal is in the client's thread")
	_check(text.contains("tu casa") and text.contains("mesa") and text.contains("silla"),
		"the refusal names what is missing and where: '%s'" % text)
	_check(String(flow._prompt.text).contains("tu casa"), "the prompt names the place: '%s'" % flow._prompt.text)
	_check(not String(flow._prompt.text).contains("Así no aceptas"), "the prompt drops the garbled line")


func _message(phone: Control, message_id: StringName) -> Dictionary:
	for message: Dictionary in phone.get_chat_messages():
		if message["id"] == message_id:
			return message
	return {}


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
