extends SceneTree
## Headless tests for Crews (team messages) and Chateo (client conversations with
## offers inside them) and the notification banner (#14; contract change #106).
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_chat_apps.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_crews_team()
	await _test_chateo_offers()
	await _test_layout_fits()
	await _test_replies()
	await _test_banner()
	await _test_focus_survives_rebuild()
	await _test_team_view_coalesces()
	await _test_playground()
	if _failures == 0:
		print("test_chat_apps: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_crews_team() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var opened: Array[StringName] = []
	phone.crews_message_opened.connect(func(id: StringName) -> void: opened.append(id))
	phone.show_contract_offer(&"o1", "Cliente", "Algo", 10, "Hoy")
	phone.open_app(&"crews")
	var app: Control = _app(phone)
	_check(app.mode == &"crews" and app.find_child("Empty", true, false) != null, "Crews opens empty for the team")
	_check(app.get_conversations().is_empty(), "offers never show in Crews")
	phone.add_crews_message(&"m1", "Tu jefe", "Reunión para planear la reunión")
	phone.add_crews_message(&"m2", "Laura de QA", "Llena el timesheet")
	phone.add_crews_message(&"m3", "Tu jefe", "¿Y el estado?")
	var conversations: Array[Dictionary] = app.get_conversations()
	_check(conversations.size() == 2 and conversations[0]["sender"] == "Tu jefe" and conversations[0]["unread"] == 2, "team messages group by sender, newest first, with unread counts")
	_check((app.find_child("UnreadBadge", true, false) as Control).visible and app.find_child("Tabs", true, false) != null, "Crews header shows the unread badge and its corporate tabs")
	_check(app.find_child("Background", true, false).color.v > 0.8, "Crews uses its own light office theme")
	_check(app.get_conversation_row("Tu jefe").find_child("Badge", true, false) != null, "unread row has a counter badge")
	app.get_conversation_row("Tu jefe").pressed.emit()
	_check(opened == [&"m1", &"m3"] and phone.get_unread_count() == 3, "opening reports unread messages oldest first; nothing is marked read by the app")
	_check((app.find_child("ChatsBack", true, false) as Control).visible and app.find_child("Composer", true, false).visible, "conversation shows the back button and the reply bar")
	phone.set_crews_message_read(&"m1", true)
	phone.set_crews_message_read(&"m3", true)
	phone.go_back()
	_check(phone.get_current_app() == &"crews" and app.get_open_conversation() == "", "Back closes the conversation first")
	phone.go_back()
	await process_frame
	_check(phone.get_current_app() == &"", "Back on the list goes home")
	phone.free()


func _test_chateo_offers() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var opened: Array[StringName] = []
	var accepted: Array[StringName] = []
	var rejected: Array[StringName] = []
	phone.chat_message_opened.connect(func(id: StringName) -> void: opened.append(id))
	phone.contract_accept_requested.connect(func(id: StringName) -> void: accepted.append(id))
	phone.contract_reject_requested.connect(func(id: StringName) -> void: rejected.append(id))
	phone.add_chat_message(&"c1", "Panadería", "Hola, te escribo por la página")
	phone.show_contract_offer(&"o1", "Panadería", "Landing page", 1200, "Hoy, 18:00")
	phone.add_chat_message(&"c2", "Cliente S.A.", "¿Ya está?")
	phone.show_contract_offer(&"o2", "", "", -5, "")
	_check(phone.get_chat_unread_count() == 2 and phone.get_unread_count() == 0, "client messages count in Chateo, not in Crews")
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	_check(app.mode == &"chateo", "Chateo opens its own app scene")
	_check(app.find_child("Background", true, false).color.v < 0.3 and app.find_child("Tabs", true, false) == null, "Chateo uses its own dark messenger theme, without the Crews tabs")
	var conversations: Array[Dictionary] = app.get_conversations()
	_check(conversations.size() == 3, "offers create or join the client's conversation")
	_check(app.get_conversation_row("Panadería").find_child("OfferTag", true, false) == null, "while unread, the conversation hides its Oferta tag (comment of 2/12)")
	phone.set_chat_message_read(&"c1", true)
	_check(app.get_conversation_row("Panadería").find_child("OfferTag", true, false) != null, "once read, a conversation with an open offer shows an Oferta tag")
	phone.set_chat_message_read(&"c1", false)
	_check(app.find_child("Offer_o1", true, false) == null, "offers are not shown on the list")
	app.get_conversation_row("Panadería").pressed.emit()
	_check(opened == [&"c1"], "opening reports the unread client message")
	var chat: Node = app.find_child("Chat", true, false)
	var bubble_index: int = chat.find_child("Line_c1", false, false).get_index()
	var card: Node = chat.find_child("Offer_o1", false, false)
	_check(card != null and card.get_index() > bubble_index, "the offer card sits inside the conversation, after the earlier message")
	_check(_has_text(card, "Pago 1,2 palos") and _has_text(card, "Entrega: Hoy, 18:00"), "card shows payment and deadline as received")
	var buttons: Array[Button] = app.get_offer_buttons(&"o1")
	buttons[0].pressed.emit()
	_check(accepted == [&"o1"], "Aceptar emits contract_accept_requested")
	buttons = app.get_offer_buttons(&"o1")
	_check(buttons[0].disabled and buttons[1].disabled, "card waits pending: both buttons disabled")
	_check(buttons[0].text == "Aceptar" and buttons[1].text == "Rechazar" and not _has_text(app.find_child("Offer_o1", true, false), "Enviando…") and not _has_text(app.find_child("Offer_o1", true, false), "Espera"), "the waiting card keeps its own texts, no Enviando (comment of 2/12)")
	buttons[1].pressed.emit()
	_check(rejected.is_empty(), "a pending card emits nothing else")
	phone.go_home()
	phone.open_app(&"chateo")
	_app(phone).open_conversation("Panadería")
	_check(_app(phone).get_offer_buttons(&"o1")[0].disabled, "pending state survives leaving and reopening")
	phone.remove_contract_offer(&"o1")
	_check(_app(phone).find_child("Offer_o1", true, false) == null, "remove_contract_offer removes the card")
	_app(phone).open_conversation("—")
	_check(_has_text(_app(phone).find_child("Offer_o2", true, false), "Pago −5 lucas"), "empty client goes to a — conversation; payment shown with real minus")
	_app(phone).get_offer_buttons(&"o2")[1].pressed.emit()
	_check(rejected == [&"o2"], "Rechazar emits contract_reject_requested")
	phone.remove_contract_offer(&"zzz")
	phone.set_chat_message_read(&"zzz", true)
	_check(phone.get_contract_offers().size() == 1, "unknown ids only warn")
	phone.free()


func _test_layout_fits() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	phone.show_contract_offer(&"o1", "Gimnasio Músculo Fino con un nombre larguísimo", "App para reservar máquinas que nadie usa.", 800, "Mañana, 12:00 en punto si no llueve")
	phone.add_chat_message(&"c1", "Gimnasio Músculo Fino con un nombre larguísimo", "Un mensaje muy largo que no debería ensanchar nada en la pantalla del celular.")
	phone.open_app(&"chateo")
	await process_frame
	await process_frame
	var app: Control = _app(phone)
	var list_scroll: ScrollContainer = app.find_child("ListScroll", true, false)
	var row: Control = app.get_conversation_row("Gimnasio Músculo Fino con un nombre larguísimo")
	_check(row.get_global_rect().end.x <= list_scroll.get_global_rect().end.x + 0.5, "conversation rows fit the screen width (nothing cut on the right)")
	app.open_conversation("Gimnasio Músculo Fino con un nombre larguísimo")
	await process_frame
	await process_frame
	var card: Control = app.find_child("Offer_o1", true, false)
	var chat_scroll: ScrollContainer = app.find_child("ChatScroll", true, false)
	_check(card.get_global_rect().end.x <= chat_scroll.get_global_rect().end.x + 0.5, "offer card fits the screen width; long chips wrap")
	phone.free()


func _test_replies() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var crews_chosen: Array = []
	var chat_chosen: Array = []
	phone.crews_reply_chosen.connect(func(id: StringName, i: int) -> void: crews_chosen.append([id, i]))
	phone.chat_reply_chosen.connect(func(id: StringName, i: int) -> void: chat_chosen.append([id, i]))
	phone.add_crews_message(&"m1", "Tu jefe", "¿Reunión?")
	phone.set_reply_options(&"m1", PackedStringArray(["Sí", "No", "Tal vez", "Cuarta"]))
	_check(phone.get_reply_options(&"m1").size() == 3, "more than 3 options are cut to 3 (warning)")
	phone.set_reply_options(&"zzz", PackedStringArray(["A"]))
	phone.open_app(&"crews")
	var app: Control = _app(phone)
	_check(app.get_reply_buttons().is_empty(), "no reply buttons on the list")
	app.open_conversation("Tu jefe")
	var buttons: Array[Button] = app.get_reply_buttons()
	_check(buttons.size() == 3 and buttons[1].text == "No" and not app.find_child("Composer", true, false).visible, "the conversation shows exactly the 3 options instead of free typing")
	buttons[1].pressed.emit()
	_check(crews_chosen == [[&"m1", 1]], "picking an option emits crews_reply_chosen(id, index)")
	buttons = app.get_reply_buttons()
	_check(buttons.size() == 3 and buttons[0].disabled and buttons[2].disabled, "options wait disabled until the domain answers")
	buttons[0].pressed.emit()
	_check(crews_chosen.size() == 1, "a pending choice emits nothing else")
	phone.add_crews_message(&"r1", "Tu jefe", "No", false, true)
	phone.set_reply_options(&"m1", PackedStringArray())
	_check(app.get_reply_buttons().is_empty() and app.find_child("Line_r1", true, false) != null, "the domain's reply appears as the player's post and the options go away")
	_check(app.find_child("Line_m1", true, false).find_child("Reaction2", true, false) != null and app.find_child("Line_r1", true, false).find_child("Reaction1", true, false) != null, "Crews posts get automatic emote reactions from the team, also the player's")
	_check(phone.get_unread_count() == 1 and app.get_conversations()[0]["last_body"] == "Tú: No", "the player's reply is never unread and previews as Tú:")
	phone.go_home()
	phone.add_chat_message(&"c1", "Cliente", "Hola")
	phone.set_reply_options(&"c1", PackedStringArray(["Hola", "Luego"]))
	phone.open_app(&"chateo")
	_app(phone).open_conversation("Cliente")
	_app(phone).get_reply_buttons()[0].pressed.emit()
	_check(chat_chosen == [[&"c1", 0]] and crews_chosen.size() == 1, "Chateo options emit chat_reply_chosen")
	phone.add_chat_message(&"r2", "Cliente", "Hola", false, true)
	_check(_app(phone).find_child("Line_r2", true, false) != null and phone.get_chat_unread_count() == 1, "the player's Chateo reply shows on the right and is not unread")
	_check(_app(phone).find_child("Line_r2", true, false).find_child("Reaction0", true, false) != null, "the client reacts to the player's message with an automatic emote")
	_check(_app(phone).find_child("Line_c1", true, false).find_child("Reaction0", true, false) == null, "client messages carry no reactions")
	phone.free()


func _test_banner() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	phone.banner_duration = 0.2
	await process_frame
	var banner: Button = phone.find_child("NotificationBanner", true, false)
	phone.add_crews_message(&"m1", "Tu jefe", "Hola", true)
	_check(phone.is_banner_shown() and banner.get_app_id() == &"crews", "a team message pops up a Crews banner")
	await create_timer(0.8).timeout
	_check(not phone.is_banner_shown(), "the banner hides itself")
	phone.add_chat_message(&"c1", "Cliente", "Hola", true)
	_check(phone.is_banner_shown() and banner.get_app_id() == &"chateo", "a client message pops up a Chateo banner")
	banner.pressed.emit()
	_check(phone.get_current_app() == &"chateo", "pressing the banner opens its app")
	phone.show_contract_offer(&"o1", "Cliente", "Algo", 1, "Hoy")
	_check(not phone.is_banner_shown(), "no Chateo banner while Chateo is open")
	phone.add_crews_message(&"m2", "Tu jefe", "Otra", true)
	_check(phone.is_banner_shown() and banner.get_app_id() == &"crews", "Crews still notifies while Chateo is open")
	phone.set_muted(true)
	phone.add_crews_message(&"m3", "Tu jefe", "Silencio", true)
	_check(not phone.is_banner_shown(), "no banner while muted")
	phone.free()


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	_check(phone.get_unread_count() == 2 and phone.get_chat_unread_count() == 2 and phone.get_contract_offers().size() == 1, "stub seeds team messages, client messages and one offer")
	playground.get_node("%NewChat").pressed.emit()
	_check(phone.get_chat_unread_count() == 3, "playground adds a client message")
	playground.get_node("%NewOffer").pressed.emit()
	_check(phone.get_contract_offers().size() == 2, "playground adds an offer")
	playground.get_node("%ReadAll").pressed.emit()
	_check(phone.get_unread_count() == 0 and phone.get_chat_unread_count() == 0, "stub marks opened messages read in both apps")
	playground.free()


func _test_focus_survives_rebuild() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	phone.add_crews_message(&"f1", "Ana", "Hola")
	phone.add_crews_message(&"f2", "Beto", "Qué tal")
	phone.open_app(&"crews")
	var app: Control = _app(phone)
	await process_frame
	await process_frame
	var row: Button = app.get_conversation_row("Ana")
	row.grab_focus()
	_check(root.gui_get_focus_owner() == row, "a Crews row can take focus")
	phone.add_crews_message(&"f3", "Cris", "Nuevo")
	var rebuilt: Button = app.get_conversation_row("Ana")
	_check(rebuilt != row, "a new message rebuilds the Crews list")
	_check(root.gui_get_focus_owner() == rebuilt, "Crews keeps focus on the same row after a rebuild")

	phone.go_home()
	phone.add_chat_message(&"f4", "Panadería", "Hola")
	phone.add_chat_message(&"f5", "Ferretería", "Buenas")
	phone.show_contract(&"fp", "Panadería", "Landing", 1200, "Hoy", 20, 5, 70, 1, &"active")
	phone.open_app(&"chateo")
	var chat: Control = _app(phone)
	await process_frame
	await process_frame
	var project: Button = chat.get_project_row(&"fp")
	project.grab_focus()
	phone.add_chat_message(&"f6", "Ferretería", "¿Sigues ahí?")
	_check(chat.get_project_row(&"fp") != project and root.gui_get_focus_owner() == chat.get_project_row(&"fp"), "Mensajes keeps focus on the same project row after a rebuild")
	var conversation: Button = chat.get_conversation_row("Ferretería")
	conversation.grab_focus()
	phone.add_chat_message(&"f7", "Panadería", "Otro más")
	_check(root.gui_get_focus_owner() == chat.get_conversation_row("Ferretería"), "Mensajes keeps focus on the same chat row, even when the order changes")

	chat.open_conversation("Panadería")
	phone.show_contract_offer(&"fo", "Panadería", "Menú", 500, "Viernes")
	await process_frame
	var accept: Button = chat.get_offer_buttons(&"fo")[0]
	accept.grab_focus()
	phone.add_chat_message(&"f8", "Panadería", "Responde")
	_check(root.gui_get_focus_owner() == chat.get_offer_buttons(&"fo")[0], "an offer button keeps focus when the thread rebuilds")
	phone.free()


## Several team changes in one frame rebuild the team view once, and a hidden
## phone waits until it is shown (T-220: A02-025, A16-002).
func _test_team_view_coalesces() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	phone.show_employee(&"e1", "Ana", &"development", &"junior", 100, &"desk_1", &"", &"idle", {})
	phone.open_app(&"crews")
	var app: Control = _app(phone)
	await process_frame
	var before: int = app._team_view_updates
	for index in 3:
		phone.show_employee(&"e%d" % (index + 2), "Dev %d" % index, &"development", &"junior", 100, &"desk_1", &"", &"idle", {})
	_check(app._team_view_updates == before, "team changes inside a frame wait for its end")
	await process_frame
	_check(app._team_view_updates == before + 1, "three team changes in one frame rebuild the team view once")
	phone.hide()
	phone.show_employee(&"e9", "Oculto", &"development", &"junior", 100, &"desk_1", &"", &"idle", {})
	await process_frame
	_check(app._team_view_updates == before + 1, "a hidden phone does not rebuild the team view")
	phone.show()
	await process_frame
	_check(app._team_view_updates == before + 2, "showing the phone rebuilds the team view it missed")
	phone.queue_free()
	await process_frame


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


func _has_text(node: Node, text: String) -> bool:
	if node == null:
		return false
	if (node is Label or node is Button) and node.text == text:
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
