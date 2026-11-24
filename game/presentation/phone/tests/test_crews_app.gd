extends SceneTree
## Headless tests for the Crews app and the notification banner (#14).
## Contract: docs/contracts/presentation_phone.md (#12).
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_crews_app.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_conversations()
	await _test_offers()
	await _test_banner()
	await _test_playground()
	if _failures == 0:
		print("test_crews_app: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_conversations() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var opened: Array[StringName] = []
	phone.crews_message_opened.connect(func(id: StringName) -> void: opened.append(id))
	phone.open_app(&"crews")
	var app: Control = _app(phone)
	_check(app.get_conversations().is_empty() and app.find_child("Empty", true, false) != null, "empty Crews shows the empty state")
	_check(not app.get_node("%s" % "Header").find_child("UnreadPill", true, false).visible, "no unread pill without messages")

	phone.add_crews_message(&"m1", "Cliente S.A.", "Hola")
	phone.add_crews_message(&"m2", "ACME", "Paga ya")
	phone.add_crews_message(&"m3", "Cliente S.A.", "¿Ya está?")
	var conversations: Array[Dictionary] = app.get_conversations()
	_check(conversations.size() == 2, "messages are grouped by sender into conversations")
	_check(app.find_child("Subtitle", true, false).text == "2 chats · 0 ofertas" and not app.find_child("Composer", true, false).visible, "list header counts chats and offers; no reply bar")
	_check(conversations[0]["sender"] == "Cliente S.A." and conversations[0]["unread"] == 2, "newest conversation first, with its unread count")
	_check(conversations[0]["last_body"] == "¿Ya está?", "row previews the latest message")
	var pill: Control = app.find_child("UnreadPill", true, false)
	_check(pill.visible and (pill.get_child(0) as Label).text == "3 sin leer", "header shows the unread total")
	var row: Button = app.get_conversation_row("Cliente S.A.")
	_check(row != null and row.find_child("Badge", true, false) != null, "unread conversation row shows a counter badge")

	row.pressed.emit()
	_check(app.get_open_conversation() == "Cliente S.A.", "pressing a row opens the conversation")
	_check(app.find_child("Composer", true, false).visible and app.find_child("Subtitle", true, false).text == "No molestar · siempre", "conversation shows the disabled reply bar and the contact status")
	_check(opened == [&"m1", &"m3"], "opening reports each unread message, oldest first")
	_check(phone.get_unread_count() == 3, "opening does not mark anything read by itself")
	_check(app.find_child("Bubble_m1", true, false) != null and app.find_child("Bubble_m3", true, false) != null, "conversation shows its messages as bubbles")
	phone.set_crews_message_read(&"m1", true)
	phone.set_crews_message_read(&"m3", true)
	_check(app.get_unread_total() == 1 and app.get_open_conversation() == "Cliente S.A.", "read updates arrive while the conversation stays open")

	phone.go_back()
	_check(phone.get_current_app() == &"crews" and app.get_open_conversation() == "", "Back closes the conversation before leaving Crews")
	phone.go_back()
	await process_frame
	_check(phone.get_current_app() == &"", "Back on the conversation list goes home")
	phone.open_app(&"crews")
	_check(_app(phone).get_unread_total() == 1, "reopening Crews replays the stored messages")
	phone.reduce_motion = true
	phone.go_home()
	phone.open_app(&"crews")
	_check(_app(phone).reduce_motion and _app(phone).get_conversation_row("Cliente S.A.").modulate.a == 1.0, "reduce_motion reaches Crews and skips the entry fade")
	phone.free()


func _test_offers() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var accepted: Array[StringName] = []
	var rejected: Array[StringName] = []
	phone.contract_accept_requested.connect(func(id: StringName) -> void: accepted.append(id))
	phone.contract_reject_requested.connect(func(id: StringName) -> void: rejected.append(id))
	phone.show_contract_offer(&"o1", "Panadería", "Landing page", 1200, "Hoy, 18:00")
	phone.show_contract_offer(&"o2", "", "", -5, "")
	phone.open_app(&"crews")
	var app: Control = _app(phone)
	var card: Control = app.find_child("Offer_o1", true, false)
	_check(card != null, "offer card is shown in Crews")
	_check(_has_text(card, "Pago $ 1.200") and _has_text(card, "Entrega: Hoy, 18:00"), "card shows payment and deadline as received")
	_check(_has_text(app.find_child("Offer_o2", true, false), "Pago $ -5") and _has_text(app.find_child("Offer_o2", true, false), "—"), "negative payment shown as received, empty fields as —")

	var buttons: Array[Button] = app.get_offer_buttons(&"o1")
	buttons[0].pressed.emit()
	_check(accepted == [&"o1"], "Aceptar emits contract_accept_requested")
	buttons = app.get_offer_buttons(&"o1")
	_check(buttons[0].disabled and buttons[1].disabled and buttons[0].text == "Enviando…", "card waits in a pending state")
	buttons[1].pressed.emit()
	_check(rejected.is_empty(), "a pending card emits nothing else")
	_check(phone.get_contract_offers().size() == 2, "the offer stays until the domain removes it")
	phone.go_home()
	phone.open_app(&"crews")
	_check(_app(phone).get_offer_buttons(&"o1")[0].disabled, "pending state survives leaving and reopening Crews")
	phone.remove_contract_offer(&"o1")
	_check(_app(phone).find_child("Offer_o1", true, false) == null, "remove_contract_offer removes the card")
	_app(phone).get_offer_buttons(&"o2")[1].pressed.emit()
	_check(rejected == [&"o2"], "Rechazar emits contract_reject_requested")
	phone.remove_contract_offer(&"zzz")
	_check(phone.get_contract_offers().size() == 1, "unknown offer id only warns")
	phone.show_contract_offer(&"o2", "Otro", "Cambiado", 10, "Ya")
	_check(phone.get_contract_offers().size() == 1 and not _app(phone).get_offer_buttons(&"o2")[0].disabled, "re-using an offer id replaces it")
	phone.free()


func _test_banner() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	phone.banner_duration = 0.2
	await process_frame
	var banner: Button = phone.find_child("NotificationBanner", true, false)
	_check(banner != null and not phone.is_banner_shown(), "banner exists and starts hidden")
	_check(phone.notification_sound == null, "no notification sound is bundled (audio blocked, #25)")
	phone.add_crews_message(&"m1", "Cliente", "Hola", true)
	_check(phone.is_banner_shown() and banner.get_title() == "Cliente", "a new unread message pops up the banner")
	await create_timer(0.8).timeout
	_check(not phone.is_banner_shown(), "the banner hides itself after its duration")
	phone.add_crews_message(&"m1", "Cliente", "Editado", true)
	_check(not phone.is_banner_shown(), "replacing a message does not notify again")
	phone.add_crews_message(&"m2", "Cliente", "Leído", false)
	_check(not phone.is_banner_shown(), "a message that arrives read does not notify")
	phone.set_muted(true)
	phone.add_crews_message(&"m3", "Cliente", "Silencio", true)
	phone.show_contract_offer(&"o1", "X", "Y", 1, "Z")
	_check(not phone.is_banner_shown(), "no banner while muted")
	phone.set_muted(false)
	phone.show_contract_offer(&"o2", "Panadería", "Pan", 1, "Hoy")
	_check(phone.is_banner_shown() and banner.get_title() == "Nueva oferta · Panadería", "a new offer pops up the banner")
	banner.pressed.emit()
	_check(phone.get_current_app() == &"crews" and not phone.is_banner_shown(), "pressing the banner opens Crews")
	phone.add_crews_message(&"m4", "Cliente", "Ya estás aquí", true)
	_check(not phone.is_banner_shown(), "no banner while Crews is open")
	phone.go_home()
	phone.hide()
	phone.add_crews_message(&"m5", "Cliente", "Replay", true)
	_check(not phone.is_banner_shown(), "no banner while the phone is hidden (replayed state)")
	phone.show()
	phone.add_crews_message(&"m6", "Cliente", "Visible", true)
	var screen: Control = banner.get_parent()
	_check(is_equal_approx(banner.size.x, screen.size.x - 24.0) and banner.position.x == 12.0, "banner spans the screen width minus margins")
	phone.free()


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	_check(phone.get_contract_offers().size() == 1, "playground seeds one offer through the stub")
	playground.get_node("%NewOffer").pressed.emit()
	_check(phone.get_contract_offers().size() == 2, "playground adds an offer")
	var stub: Node = playground.get_node("PhoneStateStub")
	stub.answer_delay = 0.0
	phone.open_app(&"crews")
	_app(phone).get_offer_buttons(&"o1")[0].pressed.emit()
	await process_frame
	_check(phone.get_contract_offers().size() == 1, "stub answers the accept by removing the offer")
	playground.free()


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _has_text(node: Node, text: String) -> bool:
	if node == null:
		return false
	if node is Label and (node as Label).text == text:
		return true
	if node is Button and (node as Button).text == text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _spawn(path: String) -> Control:
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	return scene


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
