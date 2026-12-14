extends SceneTree
## Mensajes Redactar and outreach in the real session (OQ-08, GDD-D8, T-511): no client
## is listed (and Redactar is hidden) until one reaches 50 esteem and one delivered
## contract; then Redactar lists it and an outreach gets an answer in its thread.
## Run: godot --headless --path . -s res://tests/integration/test_phone_outreach.gd

const APP := preload("res://game/app/app_root.tscn")
const INTRO_ID := &"intro_dashboard_chispazo"

var _failures := 0
var _save_path := "user://phone_outreach_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := APP.instantiate() as AppRoot
	app.save_path = _save_path
	root.add_child(app)
	var ui := app.presentation_mount
	var title: Control = ui.get_node(^"TitleMenu")
	title.new_game_requested.emit()
	title.exit_transition_finished.emit()
	(ui.get_node(^"CharacterCreator") as Control).confirm()
	(ui.get_node(^"IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node(^"SessionFlow")
	flow.events.from_save({"last_day": 999, "active": []})
	var phone: Control = flow._phone

	_check(phone.get_clients().is_empty(), "a fresh run lists no client to write to")
	_check(not phone.get_message_sections().has(&"compose"), "a fresh run hides Redactar: %s" % [phone.get_message_sections()])
	phone.show()
	phone.open_app(&"chateo")
	await process_frame
	_check(_texts(_app(phone)).has("Chats"), "the Mensajes tabs are on screen")
	_check(not _texts(_app(phone)).has("Redactar"), "Mensajes shows no Redactar tab")
	_check(not _texts(_app(phone)).any(func(text: String) -> bool: return text.contains("Prueba en Redactar")),
		"Mensajes does not point at the hidden Redactar tab")
	_check(_texts(_app(phone)).any(func(text: String) -> bool: return text.contains("ya trabajó contigo")),
		"the hint says Redactar needs a client who already worked with you")

	phone.linkedout_profile_submitted.emit()
	phone.contract_accept_requested.emit(INTRO_ID)
	flow.contracts.add_work(INTRO_ID, flow.contracts.get_remaining_work(INTRO_ID))
	phone.delivery_requested.emit(INTRO_ID)
	_check(flow.contracts.get_status(INTRO_ID) == &"delivered", "the intro project is delivered on time")
	var client_id: StringName = flow.contracts.get_client_id(INTRO_ID)
	var esteem: float = flow.contracts.get_clients().get_esteem(client_id)
	_check(esteem >= 50.0, "the intro client keeps at least 50 esteem: %.1f" % esteem)
	await process_frame
	var listed: Array = phone.get_clients().filter(func(client: Dictionary) -> bool: return client["id"] == client_id)
	_check(listed.size() == 1 and listed[0]["worked_before"], "the contact is listed as a past client: %s" % [phone.get_clients()])
	_check(phone.get_message_sections().has(&"compose"), "Redactar shows once there is a contact")
	phone.open_messages(&"compose")
	await process_frame
	var send: Button = _app(phone).get_compose_button(client_id)
	_check(send != null and not send.disabled, "Redactar lists the contact with Enviar")
	if send == null:
		_finish(app)
		return
	var before: int = phone.get_chat_messages().size()
	send.pressed.emit()
	await process_frame
	var name: String = listed[0]["name"]
	var answers: Array = phone.get_chat_messages().slice(0, phone.get_chat_messages().size() - before).filter(
		func(message: Dictionary) -> bool: return message["sender"] == name and not message["from_player"])
	_check(answers.size() >= 1, "the client answers in its thread: %s" % [answers])
	var waiting: Array = phone.get_clients().filter(func(client: Dictionary) -> bool: return client["id"] == client_id and client["pending"])
	_check(waiting.is_empty(), "the answer ends the wait")
	await _a_board_contact_answers_with_an_offer(flow, phone)
	_finish(app)


## A contact on today's board, with an open offer slot and 100 esteem, answers the
## outreach with an offer: the card and its pitch arrive in its Mensajes thread.
func _a_board_contact_answers_with_an_offer(flow: Node, phone: Control) -> void:
	flow.session.clock.sleep()
	await process_frame
	var day: int = flow.session.clock.get_day()
	var board_client: Dictionary = flow._offers.get_clients()[0]
	var contact: StringName = board_client["id"]
	flow.contracts.get_clients().set_esteem(contact, 100.0)
	var base: Dictionary = (board_client["catalog"][0] as Dictionary).duplicate(true)
	base["id"] = StringName("%s:%s:%d:%d" % [contact, base["id"], day, 900])
	base["client_id"] = contact
	_check(flow.contracts.add_offer(base) and flow.contracts.accept(base["id"], day), "the contact gets one project")
	flow.contracts.add_work(base["id"], flow.contracts.get_remaining_work(base["id"]))
	_check(flow.contracts.deliver(base["id"], flow.economy), "the contact's project is delivered")
	for offer_id: StringName in flow.contracts.get_ids_with_status(&"offer"):
		flow.contracts.decline_offer(offer_id)
	await process_frame
	_check(phone.get_clients().any(func(client: Dictionary) -> bool: return client["id"] == contact), "the board client is now a contact")
	phone.open_messages(&"compose")
	await process_frame
	var send: Button = _app(phone).get_compose_button(contact)
	_check(send != null and not send.disabled, "Redactar lists the board contact")
	if send == null:
		return
	send.pressed.emit()
	await process_frame
	var name: String = board_client["display_name"]
	var offers: Array = phone.get_contract_offers().filter(func(offer: Dictionary) -> bool: return offer["client"] == name)
	_check(offers.size() == 1, "the contact answers with an offer card: %s" % [phone.get_contract_offers()])
	_check(flow.contracts.get_ids_with_status(&"offer").size() == 1, "the offer is a real contract offer")
	_check(phone.get_chat_messages().any(func(message: Dictionary) -> bool:
		return message["sender"] == name and String(message["id"]).begins_with("offer_pitch:")), "its pitch is in the contact's thread")


func _finish(app: Node) -> void:
	app.free()
	DirAccess.remove_absolute(_save_path)
	if _failures == 0:
		print("PASS test_phone_outreach")
	quit(0 if _failures == 0 else 1)


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _texts(node: Node) -> Array:
	var list: Array = []
	if (node is Label or node is Button) and node.is_visible_in_tree():
		list.append(node.text)
	for child in node.get_children():
		list.append_array(_texts(child))
	return list


func _check(condition: bool, message: String) -> void:
	if condition:
		print("ok   %s" % message)
		return
	_failures += 1
	printerr("FAIL %s" % message)
