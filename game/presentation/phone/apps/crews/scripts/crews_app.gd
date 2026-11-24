extends Control
## Crews: client chat app (GCD). Shows contract offers on top and the conversations
## below, grouped by sender, with unread counters. Opening a conversation asks the
## phone to report every unread message in it; nothing is marked read here (the
## domain answers with set_crews_message_read). Accept / reject only emit intents:
## the card waits in a pending state until the domain removes the offer.
## The phone feeds it with [method set_messages] and [method set_offers] and
## forwards the signals (contract presentation_phone.md, #12).

## The player opened a conversation that holds this unread message.
signal message_opened(message_id: StringName)
## The player pressed "Aceptar" on an offer.
signal offer_accept_requested(offer_id: StringName)
## The player pressed "Rechazar" on an offer.
signal offer_reject_requested(offer_id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
## Teams-like violet of the home icon.
const CREWS := Color(0.357, 0.373, 0.78)        # 5B5FC7
const CREWS_DEEP := Color(0.24, 0.18, 0.62)     # 3D2E9E
const CREWS_LIGHT := Color(0.588, 0.663, 1.0)   # 96A9FF
const AVATAR_COLORS: Array[Color] = [
	Color(0.357, 0.373, 0.78), Color(0.961, 0.635, 0.039), Color(0.298, 0.765, 0.353),
	Color(0.184, 0.502, 0.929), Color(1.0, 0.435, 0.682), Color(0.635, 0.349, 0.969),
]
## Currency shown before the payment. The GCD keeps currencies fictional and unnamed.
## # PROVISIONAL (R5: currency name / symbol)
@export var currency_prefix: String = "$ "

var _messages: Array[Dictionary] = []   # newest first: {id, sender, body, unread}
var _offers: Array[Dictionary] = []     # {id, client, summary, payment, deadline, pending}
## Turns off the entry animation of new rows and cards.
@export var reduce_motion: bool = false

var _open_sender: String = ""
var _seen: Dictionary[String, bool] = {}   # animation keys already shown
var _rows: Dictionary[String, Button] = {}

var _title: Label
var _subtitle: Label
var _logo: Control
var _composer: PanelContainer
var _back: Button
var _unread_pill: PanelContainer
var _unread_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat: VBoxContainer


func _ready() -> void:
	_build()
	_rebuild()


## Called by the phone before the app enters the tree.
func configure(_app_id: StringName, _display: String) -> void:
	pass


## Messages newest first, as the phone stores them: {id, sender, body, unread}.
func set_messages(messages: Array[Dictionary]) -> void:
	_messages = messages.duplicate(true)
	if is_node_ready():
		_rebuild()


## Offers in arrival order: {id, client, summary, payment, deadline, pending}.
func set_offers(offers: Array[Dictionary]) -> void:
	_offers = offers.duplicate(true)
	if is_node_ready():
		_rebuild()


## Back inside the app: from a conversation to the list. Returns false on the list
## so the phone goes home.
func handle_back() -> bool:
	if _open_sender.is_empty():
		return false
	close_conversation()
	return true


## Opens the conversation with [param sender] and reports its unread messages
## (oldest first).
func open_conversation(sender: String) -> void:
	_open_sender = sender
	_rebuild()
	var unread: Array[StringName] = []
	for message in _messages:
		if message["sender"] == sender and message["unread"]:
			unread.push_front(message["id"])
	for message_id in unread:
		message_opened.emit(message_id)
	_focus_later.call_deferred(_back)


func close_conversation() -> void:
	var sender: String = _open_sender
	_open_sender = ""
	_rebuild()
	var row: Button = get_conversation_row(sender)
	if row != null:
		_focus_later.call_deferred(row)


## The list row of a conversation (null if absent), for focus and tests.
func get_conversation_row(sender: String) -> Button:
	var row: Button = _rows.get(sender, null)
	return row if is_instance_valid(row) else null


func get_open_conversation() -> String:
	return _open_sender


## Conversations newest first: {sender, last_body, unread, count}.
func get_conversations() -> Array[Dictionary]:
	var by_sender: Dictionary[String, Dictionary] = {}
	var order: Array[String] = []
	for message in _messages:
		var sender: String = message["sender"]
		if not by_sender.has(sender):
			order.append(sender)
			by_sender[sender] = {"sender": sender, "last_body": message["body"], "unread": 0, "count": 0}
		by_sender[sender]["count"] += 1
		if message["unread"]:
			by_sender[sender]["unread"] += 1
	var list: Array[Dictionary] = []
	for sender in order:
		list.append(by_sender[sender])
	return list


func get_unread_total() -> int:
	var total: int = 0
	for message in _messages:
		if message["unread"]:
			total += 1
	return total


## The accept / reject buttons of an offer card, for tests: [accept, reject].
func get_offer_buttons(offer_id: StringName) -> Array[Button]:
	var card: Node = _list.get_node_or_null("Offer_%s" % offer_id)
	if card == null:
		return []
	return [card.find_child("Accept", true, false) as Button, card.find_child("Reject", true, false) as Button]


# --- View ---------------------------------------------------------------------

func _build() -> void:
	var header := PanelContainer.new()
	header.name = "Header"
	header.add_theme_stylebox_override(&"panel", _box(CREWS, 0, Palette.OUTLINE, [0, 0, 0, 4], 18, 10))
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.custom_minimum_size = Vector2(0, 84)
	add_child(header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	header.add_child(row)
	_back = Button.new()
	_back.name = "ChatsBack"
	_back.text = "‹"
	_back.tooltip_text = "Volver a los chats"
	_back.custom_minimum_size = Vector2(52, 52)
	_back.add_theme_font_size_override(&"font_size", 40)
	_back.pressed.connect(close_conversation)
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var back_style := _box(Color(1, 1, 1, 0.0 if state == &"normal" else 0.18), 0 if state != &"focus" else 3, Palette.BRAND_YELLOW, [], 26)
		_back.add_theme_stylebox_override(state, back_style)
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		_back.add_theme_color_override(color_name, Color.WHITE)
	row.add_child(_back)
	_logo = Control.new()
	_logo.name = "HeaderLogo"
	_logo.custom_minimum_size = Vector2(52, 52)
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.draw.connect(_draw_header_logo)
	row.add_child(_logo)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override(&"separation", -4)
	row.add_child(titles)
	_title = Label.new()
	_title.theme_type_variation = &"BoldLabel"
	_title.add_theme_font_size_override(&"font_size", 30)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.name = "Subtitle"
	_subtitle.add_theme_font_size_override(&"font_size", 17)
	_subtitle.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.78))
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_subtitle)
	_unread_pill = PanelContainer.new()
	_unread_pill.name = "UnreadPill"
	_unread_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_unread_pill.add_theme_stylebox_override(&"panel", _box(Palette.BRAND_YELLOW, 3, Palette.OUTLINE, [], 12, 2, 16))
	row.add_child(_unread_pill)
	_unread_label = Label.new()
	_unread_label.add_theme_color_override(&"font_color", Palette.OUTLINE)
	_unread_label.add_theme_font_size_override(&"font_size", 20)
	_unread_pill.add_child(_unread_label)

	_scroll = _make_scroll("ListScroll")
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.add_theme_constant_override(&"separation", 10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.get_child(0).add_child(_list)
	_chat_scroll = _make_scroll("ChatScroll")
	_chat = VBoxContainer.new()
	_chat.name = "Chat"
	_chat.add_theme_constant_override(&"separation", 12)
	_chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_scroll.get_child(0).add_child(_chat)
	_chat_scroll.offset_bottom = -78
	_build_composer()


## Reply bar of the conversation, disabled on purpose (the GCD has no replies).
func _build_composer() -> void:
	_composer = PanelContainer.new()
	_composer.name = "Composer"
	_composer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_composer.offset_top = -72
	_composer.offset_left = 12
	_composer.offset_right = -12
	_composer.offset_bottom = -8
	_composer.add_theme_stylebox_override(&"panel", _box(Color(0.106, 0.106, 0.141, 0.95), 3, Palette.OUTLINE, [], 30, 6, 18))
	add_child(_composer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	_composer.add_child(row)
	var field := Label.new()
	field.name = "ComposerHint"
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.theme_type_variation = &"MutedLabel"
	field.add_theme_font_size_override(&"font_size", 19)
	field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	field.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	field.text = "Responder no está disponible"
	row.add_child(field)
	var send := Control.new()
	send.custom_minimum_size = Vector2(46, 46)
	send.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	send.draw.connect(func() -> void:
		var c: Vector2 = send.size * 0.5
		send.draw_circle(c, 23.0, Color(CREWS, 0.45))
		send.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -11), c + Vector2(12, 0), c + Vector2(-9, 11), c + Vector2(-5, 0)]), Color(1, 1, 1, 0.55)))
	row.add_child(send)


func _make_scroll(node_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = 84
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.add_theme_constant_override(&"margin_top", 14)
	margin.add_theme_constant_override(&"margin_bottom", 14)
	scroll.add_child(margin)
	return scroll


func _rebuild() -> void:
	var in_chat: bool = not _open_sender.is_empty() and _has_sender(_open_sender)
	if not in_chat:
		_open_sender = ""
	_back.visible = in_chat
	_title.text = _open_sender if in_chat else "Crews"
	var chats: int = get_conversations().size()
	if in_chat:
		_subtitle.text = "No molestar · siempre"
	else:
		_subtitle.text = "%d %s · %d %s" % [chats, "chat" if chats == 1 else "chats", _offers.size(), "oferta" if _offers.size() == 1 else "ofertas"]
	_logo.queue_redraw()
	_composer.visible = in_chat
	var unread: int = get_unread_total()
	_unread_pill.visible = unread > 0 and not in_chat
	_unread_label.text = "%d sin leer" % unread
	_scroll.visible = not in_chat
	_chat_scroll.visible = in_chat
	_clear(_list)
	_clear(_chat)
	_rows.clear()
	if in_chat:
		_build_chat()
	else:
		_build_list()
	_animate_new(_chat if in_chat else _list)


func _build_list() -> void:
	if not _offers.is_empty():
		_list.add_child(_section("Ofertas (%d)" % _offers.size()))
		for offer in _offers:
			_list.add_child(_offer_card(offer))
	_list.add_child(_section("Chats"))
	var conversations: Array[Dictionary] = get_conversations()
	if conversations.is_empty():
		var art := Control.new()
		art.name = "EmptyArt"
		art.custom_minimum_size = Vector2(0, 170)
		art.draw.connect(_draw_empty_art.bind(art))
		_list.add_child(art)
		var empty := Label.new()
		empty.name = "Empty"
		empty.theme_type_variation = &"MutedLabel"
		empty.add_theme_font_size_override(&"font_size", 20)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.text = "Sin mensajes. Disfruta el silencio mientras dure."
		_list.add_child(empty)
	for conversation in conversations:
		_list.add_child(_conversation_row(conversation))


func _build_chat() -> void:
	var bodies: Array[Dictionary] = []
	for message in _messages:
		if message["sender"] == _open_sender:
			bodies.push_front(message)
	var day := Label.new()
	day.theme_type_variation = &"MutedLabel"
	day.add_theme_font_size_override(&"font_size", 17)
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day.text = "Hoy"
	_chat.add_child(day)
	for i in bodies.size():
		var message: Dictionary = bodies[i]
		var line := HBoxContainer.new()
		line.name = "Line_%s" % message["id"]
		line.add_theme_constant_override(&"separation", 8)
		line.set_meta(&"anim_key", "bubble:%s" % message["id"])
		_chat.add_child(line)
		if i == 0:
			var face := _avatar(_open_sender, 40)
			face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			line.add_child(face)
		else:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(40, 0)
			line.add_child(gap)
		var bubble := PanelContainer.new()
		bubble.name = "Bubble_%s" % message["id"]
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var style := _box(Color(0.2, 0.19, 0.3, 0.96), 3, Palette.OUTLINE, [], 20, 12, 16)
		style.corner_radius_top_left = 6 if i == 0 else 20   # the "tail" of the first bubble
		bubble.add_theme_stylebox_override(&"panel", style)
		var text := Label.new()
		text.custom_minimum_size = Vector2(270, 0)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_font_size_override(&"font_size", 21)
		text.text = message["body"]
		bubble.add_child(text)
		line.add_child(bubble)


func _section(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel"
	label.add_theme_font_size_override(&"font_size", 20)
	label.add_theme_color_override(&"font_color", Palette.TEXT_MUTED)
	label.text = text.to_upper()
	return label


func _conversation_row(conversation: Dictionary) -> Button:
	var sender: String = conversation["sender"]
	var unread: int = conversation["unread"]
	var row := Button.new()
	row.name = "Chat%d" % _rows.size()
	_rows[sender] = row
	row.custom_minimum_size = Vector2(0, 88)
	row.focus_mode = Control.FOCUS_ALL
	row.tooltip_text = sender
	row.set_meta(&"anim_key", "chat:%s:%d" % [sender, conversation["count"]])
	var fill := Color(1, 1, 1, 0.1) if unread > 0 else Color(1, 1, 1, 0.04)
	for state in [&"normal", &"hover", &"pressed"]:
		var bg: Color = fill if state == &"normal" else Color(1, 1, 1, 0.16 if state == &"hover" else 0.22)
		var style := _box(bg, 2, Palette.PANEL_BORDER, [], 18)
		if unread > 0:
			style.border_width_left = 7   # unread accent stripe
			style.border_color = CREWS_LIGHT
		row.add_theme_stylebox_override(state, style)
	row.add_theme_stylebox_override(&"focus", _box(Color(0, 0, 0, 0), 4, Palette.BRAND_YELLOW, [], 18))
	row.pressed.connect(open_conversation.bind(sender))
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 14
	hbox.offset_right = -14
	hbox.add_theme_constant_override(&"separation", 14)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	hbox.add_child(_avatar(sender))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	var name_label := Label.new()
	name_label.theme_type_variation = &"BoldLabel" if unread > 0 else &""
	name_label.add_theme_font_size_override(&"font_size", 24)
	name_label.text = sender
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(name_label)
	var preview := Label.new()
	preview.name = "Preview"
	preview.theme_type_variation = &"" if unread > 0 else &"MutedLabel"
	preview.add_theme_font_size_override(&"font_size", 19)
	preview.text = _preview(conversation["last_body"])
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(preview)
	if unread > 0:
		var badge := PanelContainer.new()
		badge.name = "Badge"
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.custom_minimum_size = Vector2(34, 34)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override(&"panel", _box(Palette.STRESS_CRITICAL, 3, Color.WHITE, [], 17, 0, 8))
		var count := Label.new()
		count.text = str(unread)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.theme_type_variation = &"BoldLabel"
		count.add_theme_font_size_override(&"font_size", 19)
		badge.add_child(count)
		hbox.add_child(badge)
	return row


func _offer_card(offer: Dictionary) -> PanelContainer:
	var pending: bool = offer.get("pending", false)
	var card := PanelContainer.new()
	card.name = "Offer_%s" % offer["id"]
	card.set_meta(&"anim_key", "offer:%s" % offer["id"])
	var card_style := _box(Color(0.106, 0.106, 0.141, 0.97), 4, Palette.BRAND_YELLOW, [], 22, 14, 16)
	card_style.shadow_color = Color(0, 0, 0, 0.4)
	card_style.shadow_size = 8
	card_style.shadow_offset = Vector2(0, 4)
	card.add_theme_stylebox_override(&"panel", card_style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 12)
	box.add_child(top)
	top.add_child(_avatar(offer["client"], 48))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override(&"separation", -2)
	top.add_child(who)
	var tag := Label.new()
	tag.theme_type_variation = &"BoldLabel"
	tag.add_theme_font_size_override(&"font_size", 16)
	tag.add_theme_color_override(&"font_color", Palette.BRAND_YELLOW)
	tag.text = "OFERTA DE CONTRATO"
	who.add_child(tag)
	var client := Label.new()
	client.theme_type_variation = &"BoldLabel"
	client.add_theme_font_size_override(&"font_size", 25)
	client.text = offer["client"]
	client.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(client)
	if not pending:
		var fresh := PanelContainer.new()
		fresh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fresh.add_theme_stylebox_override(&"panel", _box(Palette.BRAND_YELLOW, 3, Palette.OUTLINE, [], 12, 0, 10))
		var fresh_label := Label.new()
		fresh_label.theme_type_variation = &"BoldLabel"
		fresh_label.add_theme_font_size_override(&"font_size", 15)
		fresh_label.add_theme_color_override(&"font_color", Palette.OUTLINE)
		fresh_label.text = "NUEVA"
		fresh.add_child(fresh_label)
		top.add_child(fresh)
	var summary := Label.new()
	summary.add_theme_font_size_override(&"font_size", 20)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.text = offer["summary"]
	box.add_child(summary)
	var terms := HBoxContainer.new()
	terms.add_theme_constant_override(&"separation", 8)
	box.add_child(terms)
	terms.add_child(_chip("Pago %s%s" % [currency_prefix, _thousands(offer["payment"])], Palette.BUTTON, Palette.OUTLINE, &"coin"))
	terms.add_child(_chip("Entrega: %s" % offer["deadline"], Color(1, 1, 1, 0.12), Palette.TEXT, &"clock"))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 10)
	box.add_child(buttons)
	var reject := Button.new()
	reject.name = "Reject"
	reject.text = "Rechazar"
	reject.custom_minimum_size = Vector2(0, 56)
	reject.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reject.add_theme_stylebox_override(&"normal", _box(Color(0.24, 0.2, 0.3), 3, Palette.OUTLINE, [], 14))
	reject.add_theme_stylebox_override(&"hover", _box(Color(0.42, 0.2, 0.26), 3, Palette.STRESS_CRITICAL, [], 14))
	reject.add_theme_stylebox_override(&"pressed", _box(Color(0.3, 0.14, 0.18), 3, Palette.STRESS_CRITICAL, [], 14))
	reject.add_theme_stylebox_override(&"disabled", _box(Color(0.2, 0.18, 0.25, 0.6), 3, Palette.OUTLINE, [], 14))
	reject.add_theme_stylebox_override(&"focus", _box(Color(0, 0, 0, 0), 4, Palette.BRAND_YELLOW, [], 14))
	var accept := Button.new()
	accept.name = "Accept"
	accept.text = "Aceptar"
	accept.custom_minimum_size = Vector2(0, 56)
	accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reject.disabled = pending
	accept.disabled = pending
	if pending:
		accept.text = "Enviando…"
		reject.text = "Espera"
	var offer_id: StringName = offer["id"]
	accept.pressed.connect(_on_offer_pressed.bind(offer_id, true))
	reject.pressed.connect(_on_offer_pressed.bind(offer_id, false))
	buttons.add_child(reject)
	buttons.add_child(accept)
	return card


func _on_offer_pressed(offer_id: StringName, accept: bool) -> void:
	for offer in _offers:
		if offer["id"] == offer_id:
			if offer.get("pending", false):
				return
			offer["pending"] = true
	_rebuild()
	if accept:
		offer_accept_requested.emit(offer_id)
	else:
		offer_reject_requested.emit(offer_id)


func _chip(text: String, bg: Color, fg: Color, icon: StringName = &"") -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override(&"panel", _box(bg, 2, Palette.OUTLINE, [], 12, 2, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	chip.add_child(row)
	if icon != &"":
		var glyph := Control.new()
		glyph.custom_minimum_size = Vector2(20, 20)
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		glyph.draw.connect(_draw_chip_icon.bind(glyph, icon, fg))
		row.add_child(glyph)
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel"
	label.add_theme_font_size_override(&"font_size", 18)
	label.add_theme_color_override(&"font_color", fg)
	label.text = text
	row.add_child(label)
	return chip


func _draw_chip_icon(glyph: Control, icon: StringName, ink: Color) -> void:
	var c: Vector2 = glyph.size * 0.5
	if icon == &"coin":
		glyph.draw_circle(c, 9.0, Palette.OUTLINE)
		glyph.draw_circle(c, 7.0, Palette.BRAND_YELLOW)
		glyph.draw_rect(Rect2(c + Vector2(-1.5, -4), Vector2(3, 8)), Palette.OUTLINE)
	else:
		glyph.draw_arc(c, 8.0, 0, TAU, 24, ink, 2.5)
		glyph.draw_line(c, c + Vector2(0, -5), ink, 2.5)
		glyph.draw_line(c, c + Vector2(4, 2), ink, 2.5)


## Crews logo in the list; the contact's face inside a conversation.
func _draw_header_logo() -> void:
	var c: Vector2 = _logo.size * 0.5
	if not _open_sender.is_empty():
		var color: Color = AVATAR_COLORS[absi(_open_sender.hash()) % AVATAR_COLORS.size()]
		_logo.draw_circle(c, 25.0, Palette.OUTLINE)
		_logo.draw_circle(c, 22.0, color)
		var font: Font = get_theme_font(&"font", &"BoldLabel")
		var letter: String = _open_sender.left(1).to_upper()
		var w: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		_logo.draw_string(font, c + Vector2(-w * 0.5, 9), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		_draw_dnd_dot(_logo, c + Vector2(17, 17), 7.0)
		return
	_logo.draw_style_box(_box(Color.WHITE, 3, Palette.OUTLINE, [], 14), Rect2(Vector2(2, 2), _logo.size - Vector2(4, 4)))
	_logo.draw_style_box(_box(CREWS_DEEP, 0, CREWS_DEEP, [], 10), Rect2(Vector2(8, 8), _logo.size - Vector2(16, 16)))
	_logo.draw_arc(c, 10.0, PI * 0.3, PI * 1.7, 24, Color.WHITE, 5.0)
	_draw_dnd_dot(_logo, c + Vector2(16, -16), 6.0)


## Red "Do not disturb" dot, the satire of the home icon.
func _draw_dnd_dot(target: Control, at: Vector2, radius: float) -> void:
	target.draw_circle(at, radius + 2.5, Color.WHITE)
	target.draw_circle(at, radius, Palette.STRESS_CRITICAL)
	target.draw_line(at - Vector2(radius * 0.5, 0), at + Vector2(radius * 0.5, 0), Color.WHITE, 2.0)


## Empty inbox: a big sleepy Crews plate with floating Zs.
func _draw_empty_art(art: Control) -> void:
	var c := Vector2(art.size.x * 0.5, 90)
	var plate := Rect2(c - Vector2(56, 56), Vector2(112, 112))
	art.draw_style_box(_box(CREWS_DEEP, 5, Palette.OUTLINE, [], 30), plate)
	art.draw_arc(c + Vector2(0, 4), 26.0, PI * 0.3, PI * 1.7, 32, Color(1, 1, 1, 0.9), 11.0)
	var font: Font = get_theme_font(&"font", &"BoldLabel")
	for i in 3:
		var size: int = 22 + i * 8
		art.draw_string_outline(font, c + Vector2(58 + i * 16, -30 - i * 20), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Palette.OUTLINE)
		art.draw_string(font, c + Vector2(58 + i * 16, -30 - i * 20), "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, size, CREWS_LIGHT)


## Fades in the rows / cards / bubbles that were not on screen before, staggered.
func _animate_new(container: Node) -> void:
	var delay: float = 0.0
	for child in container.get_children():
		if not child.has_meta(&"anim_key"):
			continue
		var key: String = child.get_meta(&"anim_key")
		if _seen.has(key):
			continue
		_seen[key] = true
		if reduce_motion or not is_inside_tree():
			continue
		var item := child as CanvasItem
		item.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(delay)
		tween.tween_property(item, "modulate:a", 1.0, 0.22)
		delay += 0.045


func _avatar(sender: String, diameter: int = 56) -> PanelContainer:
	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = Vector2(diameter, diameter)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color: Color = AVATAR_COLORS[absi(sender.hash()) % AVATAR_COLORS.size()]
	avatar.add_theme_stylebox_override(&"panel", _box(color, 3, Palette.OUTLINE, [], diameter >> 1, 0, 0))
	var letter := Label.new()
	letter.theme_type_variation = &"BoldLabel"
	letter.add_theme_font_size_override(&"font_size", int(diameter * 0.46))
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.text = sender.left(1).to_upper()
	avatar.add_child(letter)
	if diameter >= 48:
		# Status dot: clients are "available", always.
		avatar.draw.connect(func() -> void:
			var at := Vector2(diameter - 8.0, diameter - 8.0)
			avatar.draw_circle(at, 9.0, Palette.OUTLINE)
			avatar.draw_circle(at, 6.5, Palette.BUTTON))
	return avatar


func _box(bg: Color, border: int, border_color: Color, sides: Array = [], radius: int = 16, pad_v: int = 8, pad_h: int = -1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border_color
	if sides.size() == 4:
		box.border_width_left = sides[0]
		box.border_width_top = sides[1]
		box.border_width_right = sides[2]
		box.border_width_bottom = sides[3]
	else:
		box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	if sides.size() == 4:
		box.set_corner_radius_all(0)
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	box.content_margin_left = pad_h if pad_h >= 0 else 14
	box.content_margin_right = pad_h if pad_h >= 0 else 14
	box.anti_aliasing = true
	return box


func _preview(body: String) -> String:
	return body.replace("\n", " ")  # The label trims it with an ellipsis.


func _thousands(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = "." + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


func _has_sender(sender: String) -> bool:
	for message in _messages:
		if message["sender"] == sender:
			return true
	return false


func _focus_later(control: Control) -> void:
	if is_instance_valid(control) and control.is_visible_in_tree():
		control.grab_focus()


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
