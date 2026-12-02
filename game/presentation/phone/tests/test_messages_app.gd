extends SceneTree
## Headless tests for the Mensajes app (team decision of 2026-12-01, #176): the client
## messaging app formerly called Chateo, with three sections (Redactar, Chats,
## Solicitudes de mensajes), outreach to new and old clients, client replies, message
## requests and the projects nested under each client.
## Run: godot --headless --path . -s res://game/presentation/phone/tests/test_messages_app.gd

const PHONE_PATH := "res://game/presentation/phone/phone.tscn"
const PLAYGROUND_PATH := "res://game/presentation/phone/phone_playground.tscn"
const STUB_SCRIPT := preload("res://game/presentation/phone/scripts/phone_messages_stub.gd")

var _failures: int = 0


func _initialize() -> void:
	await _test_rename()
	await _test_sections_by_stage()
	await _test_outreach()
	await _test_replies_and_offer()
	await _test_projects_nested()
	await _test_retry_old_client()
	await _test_requests()
	await _test_stub()
	await _test_tab_counters()
	await _test_long_project_names()
	await _test_layout()
	await _test_playground()
	if _failures == 0:
		print("test_messages_app: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_rename() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var home: Control = phone.get_node("%Home")
	var icon: Control = home.get_app_button(&"chateo")
	_check(icon != null and icon.get_meta(&"display_name") == "Mensajes" and icon.tooltip_text == "Mensajes", "the home icon is called Mensajes")
	phone.add_chat_message(&"c1", "Cliente", "Hola")
	var banner: Node = phone.find_child("NotificationBanner", true, false)
	_check(phone.is_banner_shown() and _texts(banner).has("M") and not _texts(banner).has("Ch"), "the banner of a client message carries the Mensajes letter")
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	_check(_texts(app).has("Mensajes"), "the app title says Mensajes")
	_check(_mentions(phone, "Chateo") == "", "no visible text says Chateo (found: %s)" % _mentions(phone, "Chateo"))
	phone.free()


func _test_sections_by_stage() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	_check(phone.get_message_sections() == [&"compose", &"chats"], "Freelancer: Redactar and Chats")
	_check(_tab(app, &"compose") != null and _tab(app, &"requests") == null and app.get_section() == &"chats", "Freelancer shows the Redactar tab, no Solicitudes tab, and opens on Chats")
	var hint: Label = app.find_child("SectionHint", true, false)
	_check(hint != null and hint.is_visible_in_tree() and hint.text.contains("Solicitudes") and hint.text.contains("Startup"), "Freelancer explains why Solicitudes is missing")
	phone.set_company_stage(&"startup")
	_check(phone.get_message_sections() == [&"compose", &"chats", &"requests"], "Startup: the three sections")
	_check(_tab(app, &"compose") != null and _tab(app, &"requests") != null, "Startup shows both tabs")
	hint = app.find_child("SectionHint", true, false)
	_check(hint == null or not hint.is_visible_in_tree(), "Startup needs no explanation")
	app.open_section(&"compose")
	phone.set_company_stage(&"enterprise")
	_check(phone.get_message_sections() == [&"chats", &"requests"], "Enterprise: Chats and Solicitudes")
	_check(_tab(app, &"compose") == null and app.get_section() == &"chats", "Enterprise hides Redactar and falls back to Chats")
	hint = app.find_child("SectionHint", true, false)
	_check(hint != null and hint.is_visible_in_tree() and hint.text.contains("Redactar"), "Enterprise explains why Redactar is missing")
	_tab(app, &"requests").pressed.emit()
	_check(app.get_section() == &"requests" and app.find_child("RequestsEmpty", true, false) != null, "the Solicitudes tab opens its (empty) list")
	phone.set_company_stage(&"freelancer")
	_check(app.get_section() == &"chats", "a section that goes away falls back to Chats")
	phone.free()


func _test_outreach() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var asked: Array[StringName] = []
	phone.outreach_requested.connect(func(id: StringName) -> void: asked.append(id))
	phone.show_client(&"k1", "Tía Marta")
	phone.show_client(&"k2", "Panadería La Miga", 72, true)
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	app.open_section(&"compose")
	var send: Button = app.get_compose_button(&"k1")
	_check(send != null and send.text == "Enviar" and not send.disabled, "Redactar lists the client with an Enviar button")
	_check(_texts(app.get_compose_row(&"k1")).has("Cliente nuevo · sin historial"), "a new client says so in text")
	_check(_texts(app.get_compose_row(&"k2")).has("Cliente antiguo · Relación: Buena (72/100)"), "an old client shows the relationship in text")
	send.pressed.emit()
	_check(asked == [&"k1"], "Enviar emits outreach_requested(client_id) once")
	var mine: Array[Dictionary] = phone.get_chat_messages().filter(func(m: Dictionary) -> bool: return m["from_player"])
	_check(mine.size() == 1 and mine[0]["sender"] == "Tía Marta" and phone.outreach_texts.has(mine[0]["body"]), "the thread gets one offer of services picked from the placeholder list")
	_check(app.get_open_conversation() == "Tía Marta" and app.find_child("Line_%s" % mine[0]["id"], true, false) != null, "Enviar opens the thread with the player's message in it")
	_check(phone.get_clients()[0]["pending"] and app.find_child("WaitingReply", true, false) != null, "the thread waits for the client's answer")
	_check(app.get_outreach_button().disabled, "the thread cannot send again while waiting")
	app.get_outreach_button().pressed.emit()
	app.close_conversation()
	app.open_section(&"compose")
	_check(app.get_compose_button(&"k1").disabled and app.get_compose_button(&"k1").text == "Enviado", "Redactar shows the client waiting")
	app.get_compose_button(&"k1").pressed.emit()
	_check(asked == [&"k1"], "a waiting client emits nothing else")
	phone.show_client(&"k1", "Tía Marta", 10, false)
	_check(phone.get_clients()[0]["pending"], "refreshing the client keeps the wait")
	phone.remove_client(&"zzz")
	_check(phone.get_clients().size() == 2, "unknown client ids only warn")
	phone.free()


func _test_replies_and_offer() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	phone.show_client(&"k1", "Tía Marta")
	phone.show_client(&"k2", "Gimnasio Músculo Fino")
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	app.open_section(&"compose")
	app.get_compose_button(&"k1").pressed.emit()
	phone.add_client_reply(&"a1", &"k1", "Gracias, mijo, pero mi sobrino sabe de computadores.")
	_check(app.find_child("Line_a1", true, false) != null and app.find_child("WaitingReply", true, false) == null, "the client's reply shows in the thread and ends the wait")
	_check(not phone.get_clients()[0]["pending"] and not app.get_outreach_button().disabled, "after a reply the player can try again")
	_check(app.find_child("Offer_", true, false) == null and phone.get_contract_offers().is_empty(), "a reply without an offer shows no offer")
	app.close_conversation()
	app.open_section(&"compose")
	app.get_compose_button(&"k2").pressed.emit()
	phone.add_client_reply(&"a2", &"k2", "¡Justo lo que necesitaba! Te paso los detalles.")
	phone.show_contract_offer(&"o9", "Gimnasio Músculo Fino", "App para reservar máquinas.", 800, "Mañana", 20, 70, 1)
	var card: Node = app.find_child("Offer_o9", true, false)
	_check(card != null and card.get_index() > app.find_child("Line_a2", true, false).get_index(), "with an offer, the existing offer card pops up in the thread after the reply")
	var accepted: Array[StringName] = []
	phone.contract_accept_requested.connect(func(id: StringName) -> void: accepted.append(id))
	app.get_offer_buttons(&"o9")[0].pressed.emit()
	_check(accepted == [&"o9"], "the offer is accepted as before")
	phone.add_client_reply(&"a3", &"nobody", "Hola")
	_check(phone.get_chat_messages().size() == 4, "a reply from an unknown client only warns")
	phone.free()


func _test_projects_nested() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	phone.add_chat_message(&"c1", "Panadería La Miga", "Hola")
	phone.add_chat_message(&"c2", "Cliente S.A.", "¿Ya está?")
	phone.show_contract(&"p1", "Panadería La Miga", "Landing de pan de bono", 1200, "Hoy, 18:00", 20, 5, 70, 1, &"active")
	phone.show_contract(&"p2", "Panadería La Miga", "Menú digital", 500, "Viernes", 10, 10, 60, 1, &"ready")
	phone.show_contract(&"p3", "Ferretería El Tornillo", "Inventario", 900, "Lunes", 30, 0, 50, 2, &"late")
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	var group: Node = app.get_conversation_row("Panadería La Miga").get_parent()
	var p1: Control = app.get_project_row(&"p1")
	var p2: Control = app.get_project_row(&"p2")
	_check(p1 != null and p2 != null and group.is_ancestor_of(p1) and group.is_ancestor_of(p2), "the client's projects are nested under its chat")
	_check(not app.get_conversation_row("Cliente S.A.").get_parent().is_ancestor_of(p1), "projects do not leak into other clients")
	_check(_texts(p1).has("Activo") and _texts(p1).has("Entrega: Hoy, 18:00") and _texts(p2).has("Listo para entregar"), "each nested project shows its state and deadline")
	var p3: Control = app.get_project_row(&"p3")
	_check(p3 != null and app.get_conversation_row("Ferretería El Tornillo") != null and _texts(p3).has("Atrasado"), "a client with projects and no messages still gets its group")
	phone.set_contract_state(&"p1", &"delivered")
	_check(_texts(app.get_project_row(&"p1")).has("Entregado"), "the nested state follows set_contract_state")
	app.get_project_row(&"p2").pressed.emit()
	_check(app.is_contracts_open(), "pressing a nested project opens the contracts view (#135)")
	phone.free()


func _test_retry_old_client() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var asked: Array[StringName] = []
	phone.outreach_requested.connect(func(id: StringName) -> void: asked.append(id))
	phone.show_client(&"k2", "Panadería La Miga", 72, true)
	phone.add_chat_message(&"c1", "Panadería La Miga", "Gracias por la landing.")
	phone.add_chat_message(&"c2", "Desconocido", "Hola")
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	app.open_conversation("Panadería La Miga")
	var bar: Control = app.find_child("OutreachBar", true, false)
	_check(bar != null and bar.visible and _texts(bar).has("Cliente antiguo · Relación: Buena (72/100)"), "the old client's chat shows the relationship next to the retry")
	_check((app.find_child("Subtitle", true, false) as Label).text == "Relación: Buena (72/100)", "the chat header shows the relationship")
	app.get_outreach_button().pressed.emit()
	_check(asked == [&"k2"] and app.find_child("WaitingReply", true, false) != null, "retrying from the chat emits outreach_requested and waits")
	app.close_conversation()
	app.open_conversation("Desconocido")
	_check(not app.find_child("OutreachBar", true, false).visible and app.find_child("Composer", true, false).visible, "a chat with a client the domain did not list cannot offer services")
	phone.set_company_stage(&"enterprise")
	app.close_conversation()
	app.open_conversation("Panadería La Miga")
	phone.add_client_reply(&"a1", &"k2", "Ahora no, gracias.")
	_check(app.find_child("OutreachBar", true, false).visible and not app.get_outreach_button().disabled, "old clients can be retried from their chat in Enterprise too")
	phone.free()


func _test_requests() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	phone.set_company_stage(&"startup")
	await process_frame
	var opened: Array[StringName] = []
	phone.chat_message_opened.connect(func(id: StringName) -> void: opened.append(id))
	phone.show_client(&"k5", "Startup Disruptiva")
	phone.add_message_request(&"q1", &"k5", "Hola, ¿haces apps? Tenemos un proyecto.")
	phone.show_contract_offer(&"o5", "Startup Disruptiva", "Red social con gatos", 15000, "En 3 días")
	_check(phone.get_chat_unread_count() == 1 and phone.is_banner_shown(), "a request counts as unread and notifies")
	phone.open_app(&"chateo")
	var app: Control = _app(phone)
	_check(app.get_conversation_row("Startup Disruptiva") == null, "the request is not in Chats")
	app.open_section(&"requests")
	var row: Button = app.get_conversation_row("Startup Disruptiva")
	_check(row != null and row.find_child("OfferTag", true, false) != null, "Solicitudes lists the client who wrote first, with its offer")
	_check(_texts(_tab(app, &"requests")).has("1"), "the Solicitudes tab counts the unread requests")
	row.pressed.emit()
	_check(opened == [&"q1"] and app.find_child("Offer_o5", true, false) != null, "opening the request reports it and shows the offer card")
	app.close_conversation()
	phone.show_contract(&"p5", "Startup Disruptiva", "Red social con gatos", 15000, "En 3 días", 30, 0, 70, 2, &"active")
	app.open_section(&"requests")
	_check(app.get_conversation_row("Startup Disruptiva") == null, "with a project the client leaves Solicitudes")
	app.open_section(&"chats")
	_check(app.get_conversation_row("Startup Disruptiva") != null and app.get_project_row(&"p5") != null, "and moves to Chats with its project")
	phone.add_message_request(&"q2", &"zzz", "¿Hola?")
	_check(phone.get_chat_messages().size() == 1, "a request from an unknown client only warns")
	phone.free()
	phone = _spawn(PHONE_PATH)
	await process_frame
	phone.show_client(&"k5", "Startup Disruptiva")
	phone.add_message_request(&"q1", &"k5", "Hola")
	phone.open_app(&"chateo")
	_check(_app(phone).get_conversation_row("Startup Disruptiva") != null, "in Freelancer (no Solicitudes) a request still shows in Chats")
	phone.free()


func _test_stub() -> void:
	var phone: Control = _spawn(PHONE_PATH)
	await process_frame
	var stub: Node = STUB_SCRIPT.new()
	stub.reply_delay = 0.0
	stub.rng_seed = 7
	root.add_child(stub)
	stub.bind_phone(phone)
	_check(phone.get_clients().size() >= 3, "the stub lists clients for Redactar")
	var old: Dictionary = phone.get_clients().filter(func(c: Dictionary) -> bool: return c["worked_before"])[0]
	stub.interest_at_full = 1.0
	stub.interest_at_zero = 1.0
	stub.new_client_interest = 1.0
	phone.open_app(&"chateo")
	_app(phone).open_section(&"compose")
	_app(phone).get_compose_button(old["id"]).pressed.emit()
	await process_frame
	_check(phone.get_contract_offers().size() == 1 and phone.get_contract_offers()[0]["client"] == old["name"], "interested client: the stub answers and sends an offer")
	_check(not phone.get_clients().filter(func(c: Dictionary) -> bool: return c["id"] == old["id"])[0]["pending"], "the stub's answer ends the wait")
	stub.interest_at_full = 0.0
	stub.interest_at_zero = 0.0
	stub.new_client_interest = 0.0
	_app(phone).get_outreach_button().pressed.emit()
	await process_frame
	_check(phone.get_contract_offers().size() == 1 and phone.get_chat_messages()[0]["sender"] == old["name"] and not phone.get_chat_messages()[0]["from_player"], "uninterested client: a reply and no offer")
	_check(stub.interest_chance(old["id"]) == 0.0, "the stub's chance depends on the relationship (PROVISIONAL)")
	phone.set_company_stage(&"startup")
	_check(stub.push_request() != &"" and phone.get_contract_offers().size() == 2, "the stub sends a message request with its offer in Startup")
	phone.set_company_stage(&"freelancer")
	_check(stub.push_request() == &"", "no requests in Freelancer")
	stub.free()
	phone.free()


## The counters on Redactar / Chats / Solicitudes are readable (>= 16 px) and never
## cover the tab text.
func _test_tab_counters() -> void:
	for size in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var holder := Control.new()
		holder.size = size
		root.add_child(holder)
		var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
		holder.add_child(phone)
		phone.set_company_stage(&"startup")
		phone.show_client(&"k9", "Gimnasio Músculo Fino")
		for i in 12:
			phone.add_message_request(StringName("r%d" % i), &"k9", "Hola %d" % i)
		for i in 15:
			phone.add_chat_message(StringName("m%d" % i), "Panadería La Miga", "Mensaje %d" % i)
		phone.open_app(&"chateo")
		await process_frame
		await process_frame
		var app: Control = _app(phone)
		for section in [&"chats", &"requests", &"requests_active"]:
			if section == &"requests_active":   # bold text when it is the open tab
				app.open_section(&"requests")
				await process_frame
				section = &"requests"
			var tab: Button = _tab(app, section)
			var badge: Control = tab.get_node("Count") as Control
			var count: Label = badge.get_child(0) as Label
			_check(badge.visible and count.text == str(15 if section == &"chats" else 12), "%dx%d: %s shows its counter" % [size.x, size.y, section])
			_check(count.get_theme_font_size(&"font_size") >= 16, "%dx%d: %s counter is at least 16 px (is %d)" % [size.x, size.y, section, count.get_theme_font_size(&"font_size")])
			_check(badge.size.y >= 24.0 and badge.size.x >= badge.size.y - 0.5, "%dx%d: %s badge is proportioned to its number (%s)" % [size.x, size.y, section, badge.size])
			var text_rect: Rect2 = _tab_text_rect(tab)
			var badge_rect: Rect2 = Rect2(badge.position, badge.size)
			_check(not text_rect.grow(-0.5).intersects(badge_rect), "%dx%d: %s counter does not cover the tab text (%s vs %s)" % [size.x, size.y, section, text_rect, badge_rect])
			_check(badge_rect.position.x - text_rect.end.x <= 10.0, "%dx%d: %s counter sits right after its own text" % [size.x, size.y, section])
			_check(badge_rect.position.x >= -0.5 and badge_rect.end.x <= tab.size.x + 0.5 and badge_rect.position.y >= -0.5 and badge_rect.end.y <= tab.size.y + 0.5, "%dx%d: %s counter stays inside its tab" % [size.x, size.y, section])
		holder.free()


## Where a tab draws its text, in tab coordinates (centered in the style's content area).
func _tab_text_rect(tab: Button) -> Rect2:
	var font: Font = tab.get_theme_font(&"font")
	var font_size: int = tab.get_theme_font_size(&"font_size")
	var text_size: Vector2 = font.get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var style: StyleBox = tab.get_theme_stylebox(&"normal")
	var left: float = style.get_margin(SIDE_LEFT)
	var right: float = tab.size.x - style.get_margin(SIDE_RIGHT)
	var x: float = left + ((right - left) - text_size.x) * 0.5
	return Rect2(x, (tab.size.y - text_size.y) * 0.5, text_size.x, text_size.y)


## A project name under its client is not cut while it fits in two lines, and the state
## chip never sits on top of it.
func _test_long_project_names() -> void:
	for size in [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]:
		var holder := Control.new()
		holder.size = size
		root.add_child(holder)
		var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
		holder.add_child(phone)
		phone.add_chat_message(&"c1", "Panadería La Miga", "Hola")
		phone.show_contract(&"p2", "Panadería La Miga", "Menú digital con fotos de pan", 500, "Viernes", 10, 10, 60, 1, &"ready")
		phone.show_contract(&"p3", "Panadería La Miga", "Inventario de tornillos y tuercas para la sucursal", 900, "Lunes", 30, 0, 50, 2, &"late")
		phone.set_contract_hours_left(&"p2", 2.0)
		phone.open_app(&"chateo")
		await process_frame
		await process_frame
		await process_frame
		var app: Control = _app(phone)
		for id in [&"p2", &"p3"]:
			var row: Control = app.get_project_row(id)
			var summary: Label = row.find_child("Summary", true, false) as Label
			_check(summary != null and summary.autowrap_mode != TextServer.AUTOWRAP_OFF and summary.get_visible_line_count() >= summary.get_line_count(), "%dx%d: %s name wraps and is shown whole (%d lines)" % [size.x, size.y, id, summary.get_line_count() if summary else -1])
			_check(summary.get_line_count() <= 2 and summary.size.y >= summary.get_minimum_size().y - 0.5, "%dx%d: %s name takes at most two lines, all of them drawn" % [size.x, size.y, id])
			var chip: Control = row.find_child("State", true, false) as Control
			_check(not summary.get_global_rect().intersects(chip.get_global_rect()), "%dx%d: %s state chip does not overlap the name" % [size.x, size.y, id])
			var inside: Rect2 = row.get_global_rect().grow(0.5)
			for node in [summary, chip, row.find_child("Deadline", true, false)]:
				_check(inside.encloses((node as Control).get_global_rect()), "%dx%d: %s %s fits inside its row" % [size.x, size.y, id, (node as Node).name])
		holder.free()


func _test_layout() -> void:
	for size in [Vector2(2520, 1080), Vector2(1920, 1200)]:
		var holder := Control.new()
		holder.size = size
		root.add_child(holder)
		var phone: Control = (load(PHONE_PATH) as PackedScene).instantiate()
		holder.add_child(phone)
		phone.set_company_stage(&"startup")
		phone.show_client(&"k1", "Gimnasio Músculo Fino con un nombre larguísimo", 55, true)
		phone.add_chat_message(&"c1", "Gimnasio Músculo Fino con un nombre larguísimo", "Hola")
		phone.show_contract(&"p1", "Gimnasio Músculo Fino con un nombre larguísimo", "Un proyecto con un nombre larguísimo que no cabe", 1, "Un plazo larguísimo de varios días", 1, 0, 1, 1, &"active")
		phone.open_app(&"chateo")
		await process_frame
		await process_frame
		var app: Control = _app(phone)
		var right: float = (app.find_child("ListScroll", true, false) as Control).get_global_rect().end.x + 0.5
		_check(app.get_project_row(&"p1").get_global_rect().end.x <= right and app.get_conversation_row("Gimnasio Músculo Fino con un nombre larguísimo").get_global_rect().end.x <= right, "%dx%d: chat and nested project fit the screen" % [size.x, size.y])
		var tabs: Control = app.find_child("Sections", true, false)
		_check(tabs.get_global_rect().end.x <= app.get_global_rect().end.x + 0.5, "%dx%d: the three tabs fit" % [size.x, size.y])
		app.open_section(&"compose")
		await process_frame
		_check(app.get_compose_button(&"k1").get_global_rect().end.x <= right, "%dx%d: the Enviar button fits next to a long name" % [size.x, size.y])
		holder.free()


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	var phone: Control = playground.get_node("%Phone")
	_check(phone.get_clients().size() >= 3, "the playground lists clients through the messages stub")
	var offers: int = phone.get_contract_offers().size()
	playground.get_node("%NewRequest").pressed.emit()
	_check(phone.get_contract_offers().size() == offers + 1, "the playground button brings a message request with its offer")
	playground.free()


# --- Helpers -------------------------------------------------------------------

func _tab(app: Control, section: StringName) -> Button:
	var tab: Node = app.find_child("Tab_%s" % section, true, false)
	return tab as Button if tab != null and (tab as Control).visible else null


func _app(phone: Control) -> Control:
	return phone.get_node("%Content").get_child(1) as Control


## Texts of every visible Label / Button under [param node].
func _texts(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if node == null:
		return out
	if (node is Label or node is Button) and (node as Control).visible:
		out.append(node.text)
	if node is Control and not (node as Control).tooltip_text.is_empty():
		out.append((node as Control).tooltip_text)
	for child in node.get_children():
		out.append_array(_texts(child))
	return out


## First visible text containing [param word], or "".
func _mentions(node: Node, word: String) -> String:
	for text in _texts(node):
		if text.contains(word):
			return text
	return ""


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
