extends SceneTree
## Headless tests for #189 on the phone: change requests in Crews (CON-015), the
## aggregated reputation in Crews and the client's answer after a delivery that names
## the lateness or the quality (NPC-005). The view decides no result.
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_scope_delivery.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"
const LONG_BODY := "Necesitamos que la app también haga facturación electrónica, inventario, nómina y un modo oscuro con animaciones, todo sin mover la fecha de entrega ni el precio acordado."

var _failures: int = 0


func _initialize() -> void:
	await _test_change_request_arrives_in_mensajes()
	await _test_three_answers_wait_for_domain()
	await _test_change_request_states()
	await _test_reputation_in_crews()
	await _test_delivery_reply_names_lateness_and_quality()
	await _test_unknown_ids()
	await _test_layouts()
	await _test_playground()
	if _failures == 0:
		print("test_scope_delivery: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_change_request_arrives_in_mensajes() -> void:
	var phone: Control = await _phone_with_project()
	phone.show_change_request(&"cr1", &"p1", "¿Le ponemos modo oscuro?", 20, 25, 3)
	await process_frame
	_check(phone.is_banner_shown(), "a new change request shows a notification banner")
	var requests: Array[Dictionary] = phone.get_change_requests()
	_check(requests.size() == 1 and requests[0]["client"] == "Cliente S.A." and requests[0]["state"] == &"pending", "the request is stored with the project's client, pending: %s" % [requests])
	phone.open_app(&"chateo")
	await process_frame
	var app: Control = _app(phone)
	var row: Button = app.get_conversation_row("Cliente S.A.")
	_check(row != null, "Mensajes lists a conversation with the client (UX-D1 B)")
	_check(row != null and row.find_child("ChangeTag", true, false) != null and _has_text(row, "Cambio"), "the row says 'Cambio' in text")
	_check(row != null and _has_text(row, "@Tú Cambio de alcance: ¿Le ponemos modo oscuro?") == false and app.get_conversations()[0]["last_body"].begins_with("Cambio de alcance:"), "the preview names the change of scope")
	app.open_conversation("Cliente S.A.")
	await process_frame
	var card: Control = app.get_change_card(&"cr1")
	_check(card != null, "the conversation holds the change request card")
	var card_style := card.get_theme_stylebox(&"panel") as StyleBoxFlat
	_check(card_style.border_color == Palette.PANEL_BORDER and card_style.border_width_top <= 2, "the card has the thin panel border, not orange (shared palette of 2/12)")
	_check(_has_text(card, "CAMBIO DE ALCANCE") and _has_text(card, "Proyecto: App de reservas") and _has_text(card, "¿Le ponemos modo oscuro?"), "the card names the project and the client's words")
	_check(_has_text(card, "Aceptar: +20 % de trabajo en este proyecto.") and _has_text(card, "Negociar: una reunión; si la ganas, +25 % de precio.") and _has_text(card, "Rechazar: todo sigue igual y la estima del cliente baja 3."), "the terms are the ones the domain sent")
	for button_name in ["Accept", "Negotiate", "Reject"]:
		var button: Button = _button(card, button_name)
		_check(button != null and button.is_visible_in_tree() and not button.disabled, "%s is offered" % button_name)
	# Crews is the team's app (UX-D1 B): it never shows a client's request.
	phone.open_app(&"crews")
	await process_frame
	_check(_app(phone).get_conversations().is_empty(), "Crews does not show the change request")
	phone.free()


func _test_three_answers_wait_for_domain() -> void:
	for answer in [["Accept", &"accept", &"accepted", "Aceptado"], ["Negotiate", &"negotiate", &"negotiating", "En negociación"], ["Reject", &"reject", &"rejected", "Rechazado"]]:
		var phone: Control = await _phone_with_project()
		var emitted: Array = []
		phone.change_request_accept_requested.connect(func(id: StringName) -> void: emitted.append([&"accept", id]))
		phone.change_request_negotiate_requested.connect(func(id: StringName) -> void: emitted.append([&"negotiate", id]))
		phone.change_request_reject_requested.connect(func(id: StringName) -> void: emitted.append([&"reject", id]))
		phone.show_change_request(&"cr1", &"p1", "Más cosas", 20, 25, 3)
		var app: Control = await _open_client_chat(phone)
		_button(app.get_change_card(&"cr1"), answer[0]).pressed.emit()
		await process_frame
		_button(app.get_change_card(&"cr1"), answer[0]).pressed.emit()
		await process_frame
		_check(emitted == [[answer[1], &"cr1"]], "%s emits its intent once: %s" % [answer[0], emitted])
		var card: Control = app.get_change_card(&"cr1")
		_check(not _button(card, answer[0]).text.contains("Enviando") and not _button(card, "Accept").text.contains("Espera"), "%s waits with no 'Enviando…' (comment of 2/12)" % answer[0])
		_check(_button(card, "Accept").disabled and _button(card, "Negotiate").disabled and _button(card, "Reject").disabled, "while it waits, no answer can be pressed")
		_check(phone.get_change_requests()[0]["state"] == &"pending", "the view does not change the state by itself")
		_check(phone.get_contracts()[0]["work_required"] == 40 and phone.get_contracts()[0]["payment"] == 800, "the view does not touch the project's work or price")
		phone.set_change_request_state(&"cr1", answer[2])
		await process_frame
		card = app.get_change_card(&"cr1")
		_check(_has_text(card, answer[3]) and not _visible(card, "Actions"), "the domain's state '%s' is shown and the answers go away" % answer[3])
		phone.free()


func _test_change_request_states() -> void:
	var phone: Control = await _phone_with_project()
	var emitted: Array = []
	phone.change_request_accept_requested.connect(func(id: StringName) -> void: emitted.append(id))
	phone.show_change_request(&"cr1", &"p1", "Más cosas", -1, -1, -1)
	var app: Control = await _open_client_chat(phone)
	var card: Control = app.get_change_card(&"cr1")
	_check(not _visible(card, "Term_work") and not _visible(card, "Term_price") and not _visible(card, "Term_esteem"), "terms that did not arrive are hidden")
	_button(card, "Accept").pressed.emit()
	await process_frame
	phone.set_change_request_state(&"cr1", &"pending")   # refused: answered with the same state
	await process_frame
	card = app.get_change_card(&"cr1")
	_check(not _button(card, "Accept").disabled and _button(card, "Accept").text == "Aceptar", "set_change_request_state with the same state ends the wait")
	phone.show_change_request(&"cr1", &"p1", "Más cosas", 20, 25, 3, &"negotiating")
	await process_frame
	card = app.get_change_card(&"cr1")
	_check(_has_text(card, "En negociación") and _has_text(card, "Se negocia en una reunión. El resultado llega después.") and not _visible(card, "Actions"), "negotiating: no answers, it says the meeting decides")
	_check(app.get_conversations()[0]["changes"] == 0, "a request already answered no longer tags the conversation")
	phone.remove_change_request(&"cr1")
	await process_frame
	_check(phone.get_change_requests().is_empty() and app.get_change_card(&"cr1") == null, "remove_change_request takes it off")
	phone.free()


func _test_reputation_in_crews() -> void:
	var phone: Control = await _phone()
	phone.open_app(&"crews")
	await process_frame
	var app: Control = _app(phone)
	_check(app.find_child("ReputationRow", true, false) == null, "no reputation line before the domain sends one")
	phone.set_reputation(64)
	await process_frame
	var row: Node = app.find_child("ReputationRow", true, false)
	_check(row != null and _has_text(row, "Reputación general") and _has_text(row, "64/100"), "set_reputation(64) shows 'Reputación general · 64/100' in Crews")
	_check(row != null and not (row is BaseButton), "the reputation is data, not a button")
	_check(phone.get_reputation() == 64, "get_reputation returns what was sent")
	phone.set_reputation(-1)
	await process_frame
	_check(_has_text(app.find_child("ReputationRow", true, false), "—/100"), "an unknown reputation shows '—'")
	phone.open_app(&"chateo")
	await process_frame
	_check(_app(phone).find_child("ReputationRow", true, false) == null, "Mensajes does not show the reputation")
	phone.free()


func _test_delivery_reply_names_lateness_and_quality() -> void:
	var phone: Control = await _phone_with_project()
	phone.add_delivery_reply(&"d1", &"p1", "", "1 día", 72, false)
	phone.add_delivery_reply(&"d2", &"p1", "Esto no es lo que pedimos.", "", 41, true)
	phone.add_delivery_reply(&"d3", &"p1", "", "", 85, false)
	var messages: Dictionary = {}
	for message in phone.get_chat_messages():
		messages[message["id"]] = message
	_check(messages[&"d1"]["sender"] == "Cliente S.A." and messages[&"d1"]["body"] == phone.delivery_reply_texts[&"late"], "a late delivery without text uses the 'late' line, in the client's thread")
	_check(Array(messages[&"d1"]["delivery_note"]).has("Llegó tarde: 1 día"), "the late answer says how late: %s" % [messages[&"d1"]["delivery_note"]])
	_check(messages[&"d2"]["body"] == "Esto no es lo que pedimos.", "the domain's own text wins")
	_check(Array(messages[&"d2"]["delivery_note"]).has("Calidad: 41/100 · esperaba 70 · baja"), "the low quality answer names the quality: %s" % [messages[&"d2"]["delivery_note"]])
	_check(Array(messages[&"d3"]["delivery_note"]).has("Llegó a tiempo") and messages[&"d3"]["body"] == phone.delivery_reply_texts[&"good"], "an on-time, good delivery says so")
	_check(phone.get_chat_unread_count() == 3, "the answers count as unread client messages")
	phone.open_app(&"chateo")
	await process_frame
	var app: Control = _app(phone)
	app.open_conversation("Cliente S.A.")
	await process_frame
	var bubble: Node = app.find_child("Bubble_d1", true, false)
	_check(bubble != null and bubble.find_child("DeliveryNote", true, false) != null and _has_text(bubble, "Llegó tarde: 1 día") and _has_text(bubble, "Entrega: App de reservas"), "the bubble shows the delivery facts under the text")
	_check(_has_text(app.find_child("Bubble_d2", true, false), "Calidad: 41/100 · esperaba 70 · baja"), "the low quality is written in the bubble")
	_check(phone.get_contracts()[0]["state"] == &"active", "the answer does not change the project's state")
	phone.free()


func _test_unknown_ids() -> void:
	var phone: Control = await _phone()
	phone.show_change_request(&"cr9", &"nope", "x")
	phone.add_delivery_reply(&"d9", &"nope", "x")
	phone.set_change_request_state(&"cr9", &"accepted")
	phone.remove_change_request(&"cr9")
	_check(phone.get_change_requests().is_empty() and phone.get_chat_messages().is_empty(), "unknown projects and requests are ignored with a warning")
	phone.free()


func _test_layouts() -> void:
	var phone: Control = await _phone_with_project()
	phone.show_change_request(&"cr1", &"p1", LONG_BODY, 20, 25, 3)
	phone.set_reputation(100)
	phone.open_app(&"crews")
	await process_frame
	await process_frame
	var reputation: Control = _app(phone).find_child("ReputationRow", true, false)
	_check(_overflow(reputation, _app(phone).get_global_rect()) == "", "the reputation line fits the phone: %s" % _overflow(reputation, _app(phone).get_global_rect()))
	phone.open_app(&"chateo")
	await process_frame
	await process_frame
	var app: Control = _app(phone)
	var screen: Rect2 = app.get_global_rect()
	app.open_conversation("Cliente S.A.")
	await process_frame
	await process_frame
	var card: Control = app.get_change_card(&"cr1")
	_check(_overflow(card, screen) == "", "a long change request fits the phone width: %s" % _overflow(card, screen))
	for button_name in ["Accept", "Negotiate", "Reject"]:
		var button: Button = _button(card, button_name)
		var font: Font = button.get_theme_font(&"font")
		var text_w: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
		var room: float = button.size.x - button.get_theme_stylebox(&"normal").get_minimum_size().x
		_check(text_w <= room, "'%s' is not cut (%.0f of %.0f px)" % [button.text, text_w, room])
	phone.free()
	phone = await _phone_with_project()
	phone.add_delivery_reply(&"d1", &"p1", LONG_BODY, "3 días", 12, true)
	phone.open_app(&"chateo")
	await process_frame
	_app(phone).open_conversation("Cliente S.A.")
	await process_frame
	await process_frame
	var note: Control = _app(phone).find_child("DeliveryNote", true, false)
	_check(_overflow(note, _app(phone).get_global_rect()) == "", "the delivery note fits the phone: %s" % _overflow(note, _app(phone).get_global_rect()))
	phone.free()


func _test_playground() -> void:
	for box in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var holder := Control.new()
		holder.size = box
		root.add_child(holder)
		var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
		holder.add_child(playground)
		playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await process_frame
		await process_frame
		var row: Control = playground.get_node("Center/Row")
		_check(_overflow(row, Rect2(Vector2.ZERO, box), true) == "", "the playground fits %s: %s" % [box, _overflow(row, Rect2(Vector2.ZERO, box), true)])
		holder.free()
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	root.add_child(playground)
	await process_frame
	playground.get_node("ScopeStub").answer_delay = 0.0
	var phone: Control = playground.get_node("%Phone")
	_check(phone.get_reputation() >= 0, "playground: the stub sends a reputation")
	playground.get_node("%ChangeRequest").pressed.emit()
	await process_frame
	_check(phone.get_change_requests().size() == 1 and phone.get_current_app() == &"chateo", "playground: 'Cambio de alcance' sends a request and opens Mensajes")
	var app: Control = _app(phone)
	app.open_conversation(phone.get_change_requests()[0]["client"])
	await process_frame
	_button(app.get_change_card(phone.get_change_requests()[0]["id"]), "Accept").pressed.emit()
	await process_frame
	_check(phone.get_change_requests()[0]["state"] == &"accepted", "playground: the stub answers Aceptar")
	playground.get_node("%LateDelivery").pressed.emit()
	await process_frame
	var late: Array = phone.get_chat_messages().filter(func(m: Dictionary) -> bool: return m.has("delivery_note"))
	_check(late.size() == 1 and Array(late[0]["delivery_note"]).has("Llegó tarde: 1 día"), "playground: 'Entrega tarde' brings the client's answer naming the delay")
	playground.get_node("%LowDelivery").pressed.emit()
	await process_frame
	var all: Array = phone.get_chat_messages().filter(func(m: Dictionary) -> bool: return m.has("delivery_note"))
	_check(all.size() == 2 and String(all[0]["delivery_note"][-1]).ends_with("· baja"), "playground: 'Entrega de baja calidad' names the quality")
	playground.free()


# --- Helpers ------------------------------------------------------------------------

func _phone() -> Control:
	var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
	phone.reduce_motion = true
	root.add_child(phone)
	await process_frame
	return phone


func _phone_with_project() -> Control:
	var phone: Control = await _phone()
	phone.show_contract(&"p1", "Cliente S.A.", "App de reservas", 800, "Mañana", 40, 10, 70, 2, &"active")
	return phone


func _open_client_chat(phone: Control) -> Control:
	phone.open_app(&"chateo")
	await process_frame
	var app: Control = _app(phone)
	app.open_conversation("Cliente S.A.")
	await process_frame
	return app


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _button(node: Node, button_name: String) -> Button:
	return node.find_child(button_name, true, false) as Button if node != null else null


func _visible(node: Node, child_name: String) -> bool:
	if node == null:
		return false
	var child: Node = node.find_child(child_name, true, false)
	return child != null and child.is_visible_in_tree()


func _has_text(node: Node, text: String) -> bool:
	if node == null:
		return false
	if node is CanvasItem and not node.visible:
		return false
	if (node is Label or node is Button) and node.text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


## Name of the first visible Control that sticks out of [param area] ("" if none).
func _overflow(node: Node, area: Rect2, vertical: bool = false, depth: int = 0) -> String:
	if node == null:
		return "(missing)"
	if node is Control and node.is_visible_in_tree():
		var rect: Rect2 = node.get_global_rect()
		if rect.position.x < area.position.x - 0.5 or rect.end.x > area.end.x + 0.5:
			return String(node.name)
		if vertical and depth < 2 and (rect.position.y < area.position.y - 0.5 or rect.end.y > area.end.y + 0.5):
			return String(node.name)
	if vertical and depth >= 2:
		return ""
	for child in node.get_children():
		var found: String = _overflow(child, area, vertical, depth + 1)
		if found != "":
			return found
	return ""


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
