extends Control
## Shared chat app for the phone, used by two scenes (team decision, 2026-11-23):
## - Crews (`mode = &"crews"`): messages from the player's own team only, a
##   satirical mechanic that interrupts and annoys. No offers, no tasks.
## - Chateo (`mode = &"chateo"`): conversations with clients; contract offers
##   appear inside the client's conversation, among the messages.
## The list shows one row per conversation (sender) with unread counters. Opening
## a conversation reports its unread messages; nothing is marked read here (the
## domain answers). Accept / reject only emit intents and the card waits pending.
## Contract: docs/contracts/presentation_phone.md (#12, change proposed in #106).

## The player opened a conversation that holds this unread message.
signal message_opened(message_id: StringName)
## The player pressed "Aceptar" / "Rechazar" on an offer (Chateo only).
signal offer_accept_requested(offer_id: StringName)
signal offer_reject_requested(offer_id: StringName)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CREWS := Color(0.357, 0.373, 0.78)        # 5B5FC7, the Crews icon
const CHATEO := Color(0.13, 0.72, 0.79)         # 22B8C9, the Chateo icon
const AVATAR_COLORS: Array[Color] = [
	Color(0.357, 0.373, 0.78), Color(0.961, 0.635, 0.039), Color(0.298, 0.765, 0.353),
	Color(0.184, 0.502, 0.929), Color(1.0, 0.435, 0.682), Color(0.635, 0.349, 0.969),
]
const HEADER_H := 92.0

## &"crews" (team, satire) or &"chateo" (clients + offers).
@export var mode: StringName = &"crews"
## Currency shown before the payment; the GCD keeps currencies unnamed.
## # PROVISIONAL (R5: currency name / symbol)
@export var currency_prefix: String = "$ "
## Turns off the entry animation of new items.
@export var reduce_motion: bool = false

var _messages: Array[Dictionary] = []   # {id, sender, body, unread, seq}
var _offers: Array[Dictionary] = []     # {id, client, summary, payment, deadline, pending, seq}
var _open_sender: String = ""
var _rows: Dictionary[String, Button] = {}
var _seen: Dictionary[String, bool] = {}

var _title: Label
var _subtitle: Label
var _logo: Control
var _back: Button
var _badge: PanelContainer
var _badge_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat: VBoxContainer
var _composer: PanelContainer


func _ready() -> void:
	_build()
	_rebuild()


## Called by the phone before the app enters the tree.
func configure(app_id: StringName, _display: String) -> void:
	if app_id == &"crews" or app_id == &"chateo":
		mode = app_id


## Messages as the phone stores them: {id, sender, body, unread, seq}.
func set_messages(messages: Array[Dictionary]) -> void:
	_messages = messages.duplicate(true)
	if is_node_ready():
		_rebuild()


## Offers (Chateo): {id, client, summary, payment, deadline, pending, seq}.
func set_offers(offers: Array[Dictionary]) -> void:
	_offers.clear()
	if mode == &"chateo":   # Crews never shows offers
		_offers.assign(offers.duplicate(true))
	if is_node_ready():
		_rebuild()


## Back inside the app: from a conversation to the list. false on the list.
func handle_back() -> bool:
	if _open_sender.is_empty():
		return false
	close_conversation()
	return true


## Opens the conversation with [param sender]; reports its unread messages.
func open_conversation(sender: String) -> void:
	_open_sender = sender
	_rebuild()
	var unread: Array[Dictionary] = []
	for message in _messages:
		if message["sender"] == sender and message["unread"]:
			unread.append(message)
	unread.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seq"] < b["seq"])
	for message in unread:
		message_opened.emit(message["id"])
	_focus_later.call_deferred(_back)


func close_conversation() -> void:
	var sender: String = _open_sender
	_open_sender = ""
	_rebuild()
	_focus_later.call_deferred(get_conversation_row(sender))


func get_open_conversation() -> String:
	return _open_sender


## The list row of a conversation (null if absent).
func get_conversation_row(sender: String) -> Button:
	var row: Button = _rows.get(sender, null)
	return row if is_instance_valid(row) else null


## Conversations, most recent first: {sender, last_body, unread, count, offers}.
func get_conversations() -> Array[Dictionary]:
	var by_sender: Dictionary[String, Dictionary] = {}
	for item in _items():
		var sender: String = item["sender"]
		if not by_sender.has(sender):
			by_sender[sender] = {"sender": sender, "last_body": "", "unread": 0, "count": 0, "offers": 0, "last_seq": -1}
		var entry: Dictionary = by_sender[sender]
		if item["seq"] > entry["last_seq"]:
			entry["last_seq"] = item["seq"]
			entry["last_body"] = item["preview"]
		if item["kind"] == &"message":
			entry["count"] += 1
			if item["unread"]:
				entry["unread"] += 1
		elif not item["pending"]:
			entry["offers"] += 1
	var list: Array[Dictionary] = []
	list.assign(by_sender.values())
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["last_seq"] > b["last_seq"])
	return list


func get_unread_total() -> int:
	var total: int = 0
	for message in _messages:
		if message["unread"]:
			total += 1
	return total


## Accept / reject buttons of an offer card in the open conversation: [accept, reject].
func get_offer_buttons(offer_id: StringName) -> Array[Button]:
	var card: Node = _chat.find_child("Offer_%s" % offer_id, true, false)
	if card == null:
		return []
	return [card.find_child("Accept", true, false) as Button, card.find_child("Reject", true, false) as Button]


# --- Data helpers ----------------------------------------------------------------

## Messages and offers as one sequence: {kind, sender, seq, preview, ...}.
func _items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for message in _messages:
		items.append({"kind": &"message", "sender": message["sender"], "seq": message["seq"], "preview": _one_line(message["body"]),
			"unread": message["unread"], "data": message})
	for offer in _offers:
		items.append({"kind": &"offer", "sender": offer["client"], "seq": offer["seq"], "preview": "Oferta: " + _one_line(offer["summary"]),
			"pending": offer.get("pending", false), "data": offer})
	return items


func _has_sender(sender: String) -> bool:
	for item in _items():
		if item["sender"] == sender:
			return true
	return false


func _accent() -> Color:
	return CHATEO if mode == &"chateo" else CREWS


# --- View: frame -------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()   # keeps text readable over the wallpaper
	dim.color = Color(0.07, 0.06, 0.1, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var header := MarginContainer.new()
	header.name = "Header"
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.custom_minimum_size = Vector2(0, HEADER_H)
	for side in ["left", "right"]:
		header.add_theme_constant_override("margin_" + side, 16)
	header.add_theme_constant_override(&"margin_top", 10)
	header.add_theme_constant_override(&"margin_bottom", 10)
	add_child(header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	header.add_child(row)
	_back = Button.new()
	_back.name = "ChatsBack"
	_back.tooltip_text = "Volver a los chats"
	_back.custom_minimum_size = Vector2(56, 56)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back.text = ""
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var style := _box(Color(1, 1, 1, 0.1 if state == &"normal" else 0.2), 3 if state != &"focus" else 4,
			Palette.BRAND_YELLOW if state == &"focus" else Palette.PANEL_BORDER, [], 28, 0, 0)
		_back.add_theme_stylebox_override(state, style)
	_back.draw.connect(_draw_back_chevron)   # drawn, so it is exactly centered
	_back.pressed.connect(close_conversation)
	row.add_child(_back)
	_logo = Control.new()
	_logo.name = "HeaderLogo"
	_logo.custom_minimum_size = Vector2(56, 56)
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.draw.connect(_draw_header_logo)
	row.add_child(_logo)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override(&"separation", -2)
	row.add_child(titles)
	_title = Label.new()
	_title.theme_type_variation = &"BoldLabel"
	_title.add_theme_font_size_override(&"font_size", 30)
	_title.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_title.add_theme_constant_override(&"outline_size", 8)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.name = "Subtitle"
	_subtitle.theme_type_variation = &"MutedLabel"
	_subtitle.add_theme_font_size_override(&"font_size", 17)
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_subtitle)
	_badge = PanelContainer.new()
	_badge.name = "UnreadBadge"
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge.custom_minimum_size = Vector2(40, 40)
	_badge.add_theme_stylebox_override(&"panel", _box(Palette.STRESS_CRITICAL, 3, Color.WHITE, [], 20, 0, 10))
	row.add_child(_badge)
	_badge_label = Label.new()
	_badge_label.theme_type_variation = &"BoldLabel"
	_badge_label.add_theme_font_size_override(&"font_size", 20)
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.add_child(_badge_label)
	var line := ColorRect.new()
	line.color = Palette.PANEL_BORDER
	line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	line.offset_top = HEADER_H
	line.offset_bottom = HEADER_H + 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

	_scroll = _make_scroll("ListScroll")
	_list = _make_column(_scroll, "List", 10)
	_chat_scroll = _make_scroll("ChatScroll")
	_chat_scroll.offset_bottom = -78
	_chat = _make_column(_chat_scroll, "Chat", 12)
	_build_composer()


func _make_scroll(node_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = HEADER_H + 2
	add_child(scroll)
	return scroll


## Column inside a scroll; everything in it must fit the width (no horizontal cut).
func _make_column(scroll: ScrollContainer, node_name: String, separation: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.add_theme_constant_override(&"margin_top", 12)
	margin.add_theme_constant_override(&"margin_bottom", 12)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.name = node_name
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", separation)
	margin.add_child(column)
	return column


## Reply bar, disabled on purpose (the design has no replies).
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
	var hint := Label.new()
	hint.name = "ComposerHint"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.theme_type_variation = &"MutedLabel"
	hint.add_theme_font_size_override(&"font_size", 19)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.text = "Responder no está disponible"
	row.add_child(hint)


# --- View: content --------------------------------------------------------------------

func _rebuild() -> void:
	var in_chat: bool = not _open_sender.is_empty() and _has_sender(_open_sender)
	if not in_chat:
		_open_sender = ""
	_back.visible = in_chat
	_composer.visible = in_chat
	_scroll.visible = not in_chat
	_chat_scroll.visible = in_chat
	var unread: int = get_unread_total()
	_badge.visible = unread > 0 and not in_chat
	_badge_label.text = str(unread)
	var chats: int = get_conversations().size()
	if in_chat:
		_title.text = _open_sender
		_subtitle.text = "Tu equipo · en otra reunión" if mode == &"crews" else "Cliente"
	else:
		_title.text = "Crews" if mode == &"crews" else "Chateo"
		var noun: String = "chat" if chats == 1 else "chats"
		_subtitle.text = ("Tu equipo · %d %s" if mode == &"crews" else "Clientes · %d %s") % [chats, noun]
	_logo.queue_redraw()
	_clear(_list)
	_clear(_chat)
	_rows.clear()
	if in_chat:
		_build_chat()
	else:
		_build_list()
	_animate_new(_chat if in_chat else _list)


func _build_list() -> void:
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
		empty.text = "Tu equipo está en silencio. Sospechoso." if mode == &"crews" else "Ningún cliente te escribe. Todavía."
		_list.add_child(empty)
	for conversation in conversations:
		_list.add_child(_conversation_row(conversation))


func _build_chat() -> void:
	var items: Array[Dictionary] = []
	for item in _items():
		if item["sender"] == _open_sender:
			items.append(item)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seq"] < b["seq"])
	var day := Label.new()
	day.theme_type_variation = &"MutedLabel"
	day.add_theme_font_size_override(&"font_size", 17)
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day.text = "Hoy"
	_chat.add_child(day)
	var first_bubble: bool = true
	for item in items:
		if item["kind"] == &"offer":
			_chat.add_child(_offer_card(item["data"]))
			first_bubble = true
			continue
		var message: Dictionary = item["data"]
		var line := HBoxContainer.new()
		line.name = "Line_%s" % message["id"]
		line.add_theme_constant_override(&"separation", 8)
		line.set_meta(&"anim_key", "bubble:%s" % message["id"])
		_chat.add_child(line)
		if first_bubble:
			var face := _avatar(_open_sender, 40)
			face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			line.add_child(face)
		else:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(40, 0)
			line.add_child(gap)
		var bubble := PanelContainer.new()
		bubble.name = "Bubble_%s" % message["id"]
		bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := _box(Color(0.2, 0.19, 0.3, 0.96), 3, Palette.OUTLINE, [], 20, 12, 16)
		style.corner_radius_top_left = 6 if first_bubble else 20
		bubble.add_theme_stylebox_override(&"panel", style)
		var text := Label.new()
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_font_size_override(&"font_size", 21)
		text.text = message["body"]
		bubble.add_child(text)
		line.add_child(bubble)
		var right_gap := Control.new()   # bubbles never reach the right edge
		right_gap.custom_minimum_size = Vector2(36, 0)
		line.add_child(right_gap)
		first_bubble = false


func _conversation_row(conversation: Dictionary) -> Button:
	var sender: String = conversation["sender"]
	var unread: int = conversation["unread"]
	var row := Button.new()
	row.name = "Chat%d" % _rows.size()
	_rows[sender] = row
	row.set_meta(&"anim_key", "chat:%s:%d:%d" % [sender, conversation["count"], conversation["offers"]])
	row.custom_minimum_size = Vector2(0, 88)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.focus_mode = Control.FOCUS_ALL
	row.tooltip_text = sender
	var fill := Color(1, 1, 1, 0.1) if unread > 0 else Color(1, 1, 1, 0.04)
	for state in [&"normal", &"hover", &"pressed"]:
		var bg: Color = fill if state == &"normal" else Color(1, 1, 1, 0.16 if state == &"hover" else 0.22)
		var style := _box(bg, 2, Palette.PANEL_BORDER, [], 18)
		if unread > 0:
			style.border_width_left = 7
			style.border_color = _accent().lightened(0.25)
		row.add_theme_stylebox_override(state, style)
	row.add_theme_stylebox_override(&"focus", _box(Color(0, 0, 0, 0), 4, Palette.BRAND_YELLOW, [], 18))
	row.pressed.connect(open_conversation.bind(sender))
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 14
	hbox.offset_right = -12
	hbox.add_theme_constant_override(&"separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	hbox.add_child(_avatar(sender, 56))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	var name_label := _label(sender, 24, Palette.TEXT, unread > 0)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name_label)
	var preview := _label(conversation["last_body"], 19, Palette.TEXT if unread > 0 else Palette.TEXT_MUTED, false)
	preview.name = "Preview"
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(preview)
	if conversation["offers"] > 0:
		var tag := PanelContainer.new()
		tag.name = "OfferTag"
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_stylebox_override(&"panel", _box(Palette.BRAND_YELLOW, 3, Palette.OUTLINE, [], 12, 0, 8))
		tag.add_child(_label("Oferta", 15, Palette.OUTLINE, true))
		hbox.add_child(tag)
	if unread > 0:
		var badge := PanelContainer.new()
		badge.name = "Badge"
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.custom_minimum_size = Vector2(34, 34)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override(&"panel", _box(Palette.STRESS_CRITICAL, 3, Color.WHITE, [], 17, 0, 8))
		var count := _label(str(unread), 19, Palette.TEXT, true)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_child(count)
		hbox.add_child(badge)
	return row


## Offer card shown inside the client's conversation (Chateo).
func _offer_card(offer: Dictionary) -> PanelContainer:
	var pending: bool = offer.get("pending", false)
	var card := PanelContainer.new()
	card.name = "Offer_%s" % offer["id"]
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta(&"anim_key", "offer:%s" % offer["id"])
	var card_style := _box(Color(0.106, 0.106, 0.141, 0.97), 4, Palette.BRAND_YELLOW, [], 22, 14, 16)
	card_style.shadow_color = Color(0, 0, 0, 0.4)
	card_style.shadow_size = 8
	card_style.shadow_offset = Vector2(0, 4)
	card.add_theme_stylebox_override(&"panel", card_style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	card.add_child(box)
	box.add_child(_label("OFERTA DE CONTRATO", 16, Palette.BRAND_YELLOW, true))
	var summary := _label(offer["summary"], 20, Palette.TEXT, false)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(summary)
	# Chips wrap to a new line instead of widening the card (they used to get cut).
	var terms := HFlowContainer.new()
	terms.add_theme_constant_override(&"h_separation", 8)
	terms.add_theme_constant_override(&"v_separation", 6)
	box.add_child(terms)
	terms.add_child(_chip("Pago %s%s" % [currency_prefix, _thousands(offer["payment"])], Palette.BUTTON, Palette.OUTLINE, &"coin"))
	terms.add_child(_chip("Entrega: %s" % offer["deadline"], Color(1, 1, 1, 0.12), Palette.TEXT, &"clock"))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 10)
	box.add_child(buttons)
	var reject := Button.new()
	reject.name = "Reject"
	reject.text = "Espera" if pending else "Rechazar"
	reject.custom_minimum_size = Vector2(0, 54)
	reject.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reject.clip_text = true
	reject.add_theme_stylebox_override(&"normal", _box(Color(0.24, 0.2, 0.3), 3, Palette.OUTLINE, [], 14))
	reject.add_theme_stylebox_override(&"hover", _box(Color(0.42, 0.2, 0.26), 3, Palette.STRESS_CRITICAL, [], 14))
	reject.add_theme_stylebox_override(&"pressed", _box(Color(0.3, 0.14, 0.18), 3, Palette.STRESS_CRITICAL, [], 14))
	reject.add_theme_stylebox_override(&"disabled", _box(Color(0.2, 0.18, 0.25, 0.6), 3, Palette.OUTLINE, [], 14))
	reject.add_theme_stylebox_override(&"focus", _box(Color(0, 0, 0, 0), 4, Palette.BRAND_YELLOW, [], 14))
	var accept := Button.new()
	accept.name = "Accept"
	accept.text = "Enviando…" if pending else "Aceptar"
	accept.custom_minimum_size = Vector2(0, 54)
	accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accept.clip_text = true
	reject.disabled = pending
	accept.disabled = pending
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


# --- Widgets ----------------------------------------------------------------------------

func _label(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"BoldLabel" if bold else &""
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	return label


func _chip(text: String, bg: Color, fg: Color, icon: StringName) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override(&"panel", _box(bg, 2, Palette.OUTLINE, [], 12, 2, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	chip.add_child(row)
	var glyph := Control.new()
	glyph.custom_minimum_size = Vector2(20, 20)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.draw.connect(_draw_chip_icon.bind(glyph, icon, fg))
	row.add_child(glyph)
	row.add_child(_label(text, 17, fg, true))
	return chip


func _avatar(sender: String, diameter: int) -> PanelContainer:
	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = Vector2(diameter, diameter)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color: Color = AVATAR_COLORS[absi(sender.hash()) % AVATAR_COLORS.size()]
	avatar.add_theme_stylebox_override(&"panel", _box(color, 3, Palette.OUTLINE, [], diameter >> 1, 0, 0))
	var letter := _label(sender.left(1).to_upper(), int(diameter * 0.46), Palette.TEXT, true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar.add_child(letter)
	return avatar


func _draw_back_chevron() -> void:
	var c: Vector2 = _back.size * 0.5 + Vector2(-2, 0)
	var pts := PackedVector2Array([c + Vector2(6, -11), c + Vector2(-6, 0), c + Vector2(6, 11)])
	_back.draw_polyline(pts, Palette.TEXT, 5.0, true)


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


## App logo on the list; the contact's face inside a conversation.
func _draw_header_logo() -> void:
	var c: Vector2 = _logo.size * 0.5
	if not _open_sender.is_empty():
		var color: Color = AVATAR_COLORS[absi(_open_sender.hash()) % AVATAR_COLORS.size()]
		_logo.draw_circle(c, 27.0, Palette.OUTLINE)
		_logo.draw_circle(c, 24.0, color)
		var font: Font = get_theme_font(&"font", &"BoldLabel")
		var letter: String = _open_sender.left(1).to_upper()
		var w: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		_logo.draw_string(font, c + Vector2(-w * 0.5, 9), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		return
	_logo.draw_style_box(_box(_accent(), 3, Palette.OUTLINE, [], 16, 0, 0), Rect2(Vector2(2, 2), _logo.size - Vector2(4, 4)))
	if mode == &"chateo":   # speech bubble with three dots
		var bubble := Rect2(c - Vector2(16, 12), Vector2(32, 22))
		_logo.draw_style_box(_box(Color.WHITE, 0, Color.WHITE, [], 10, 0, 0), bubble)
		_logo.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 9), c + Vector2(-2, 9), c + Vector2(-10, 17)]), Color.WHITE)
		for k in 3:
			_logo.draw_circle(c + Vector2(-8 + k * 8, -1), 2.6, CHATEO)
	else:
		_logo.draw_arc(c, 11.0, PI * 0.3, PI * 1.7, 24, Color.WHITE, 5.0)


## Empty inbox: a big sleepy app plate with floating Zs.
func _draw_empty_art(art: Control) -> void:
	var c := Vector2(art.size.x * 0.5, 90)
	art.draw_style_box(_box(_accent(), 5, Palette.OUTLINE, [], 30, 0, 0), Rect2(c - Vector2(56, 56), Vector2(112, 112)))
	art.draw_arc(c + Vector2(0, 4), 26.0, PI * 0.3, PI * 1.7, 32, Color(1, 1, 1, 0.9), 11.0)
	var font: Font = get_theme_font(&"font", &"BoldLabel")
	for i in 3:
		var size_px: int = 22 + i * 8
		var at := c + Vector2(58 + i * 16, -30 - i * 20)
		art.draw_string_outline(font, at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Palette.OUTLINE)
		art.draw_string(font, at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, _accent().lightened(0.35))


## Fades in rows / cards / bubbles that were not on screen before, staggered.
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


func _box(bg: Color, border: int, border_color: Color, sides: Array = [], radius: int = 16, pad_v: int = 8, pad_h: int = -1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border_color
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	box.content_margin_left = pad_h if pad_h >= 0 else 14
	box.content_margin_right = pad_h if pad_h >= 0 else 14
	box.anti_aliasing = true
	return box


func _one_line(text: String) -> String:
	return text.replace("\n", " ")


func _thousands(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = "." + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


func _focus_later(control: Variant) -> void:
	if is_instance_valid(control) and control is Control and control.is_visible_in_tree():
		(control as Control).grab_focus()


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
