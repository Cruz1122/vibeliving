extends Control
## Shared logic for the phone's two chat apps, each with its own interface
## (team decision 2026-11-23; contract change proposed in #106):
## - Crews (`mode = &"crews"`): the team chat, a corporate parody. Light office
##   theme, decorative tabs, presence dots and messages shown as posts (author,
##   text, "+1", "Visto por n"). Team messages only, satire; no offers.
## - Mensajes (`mode = &"chateo"`, the id did not change when the team renamed the app
##   on 2026-12-01, #176): a messenger for clients. Dark teal theme, doodle chat
##   wallpaper, flat list with dividers and green counters, bubbles with a tail;
##   contract offers appear inside the client's conversation. Three sections, as the
##   phone says for the stage ([method set_messaging]): Redactar (write to new and old
##   clients), Chats (threads grouped by client, with the client's projects nested
##   under it) and Solicitudes de mensajes (clients who wrote first).
##   Comments of 2/12 (R5): the organization stays; the look follows the shared palette
##   (brand purple, one action green, thin borders, no yellow focus); Solicitudes
##   leaves out clients you already talk to (Redactar lists every OQ-08 contact); there is no "Contratos" item in
##   Chats and no visible waiting state ("Enviando…"); an unread chat shows only its
##   counter and the last line, so the list says what arrived; answers can arrive at any moment.
## Opening a conversation reports its unread messages; nothing is marked read here.
## Accept / reject only emit intents and the card waits pending.
## Either app can host the contracts view (#135): the phone calls [method set_contracts]
## on the one that does (Chateo until R5 decides in #144). The team view (#138) is
## hosted the same way, through [method set_team] (Crews, OQ-14), and so are the daily
## meetings (#203), through [method set_meetings].
## #189: change requests arrive as cards in the client's conversation of the app the
## phone routes them to (Mensajes, UX-D1 B) ([method set_change_requests]); Crews shows the aggregated reputation as a pinned
## line ([method set_reputation]); a client's answer after a delivery names the lateness
## and the quality under its text (the message's `delivery_note`).

## The player opened a conversation that holds this unread message.
signal message_opened(message_id: StringName)
## The player pressed "Aceptar" / "Rechazar" on an offer (Chateo only).
signal offer_accept_requested(offer_id: StringName)
signal offer_reject_requested(offer_id: StringName)
## The player picked reply option [param option_index] for [param message_id]. The
## options wait disabled until the domain sends the reply (no free typing).
signal reply_requested(message_id: StringName, option_index: int)
## The player pressed "Entregar" on a ready project, or confirmed "Cancelar" (#135).
signal delivery_requested(contract_id: StringName)
signal cancel_requested(contract_id: StringName)
## The player pressed "Pedir recuperación" on a late project with its work done.
signal recovery_requested(contract_id: StringName)
## Team view intents (#138), forwarded as they come from the view.
signal hire_requested(candidate_id: StringName)
signal assign_requested(employee_id: StringName, project_id: StringName)
signal fire_requested(employee_id: StringName)
signal tool_change_requested(station_id: StringName, tool_level: int)
## Enterprise policies and daily meetings (#203), forwarded as they come.
signal policy_value_requested(policy_id: StringName, value: int)
signal policy_toggle_requested(policy_id: StringName, enabled: bool)
signal meeting_attend_requested(meeting_id: StringName)
signal meeting_skip_requested(meeting_id: StringName)
signal meeting_delegate_requested(meeting_id: StringName)
## Mensajes: the player pressed "Enviar" in Redactar or "Ofrecer servicios" in a
## client's chat (#176). The phone adds the message and the client waits.
signal outreach_requested(client_id: StringName)
## The player answered a change request (#189): [param action] is `&"accept"`,
## `&"negotiate"` or `&"reject"`. The card waits until the phone sends the new state.
signal change_request_requested(request_id: StringName, action: StringName)

const ContractCard = preload("res://game/presentation/phone/apps/contracts/scripts/contract_card.gd")
const CONTRACTS_VIEW: PackedScene = preload("res://game/presentation/phone/apps/contracts/contracts_view.tscn")
const TEAM_VIEW: PackedScene = preload("res://game/presentation/phone/apps/team/team_view.tscn")
const TeamView = preload("res://game/presentation/phone/apps/team/scripts/team_view.gd")
const MEETINGS_VIEW: PackedScene = preload("res://game/presentation/phone/apps/meetings/meetings_view.tscn")
const MeetingsView = preload("res://game/presentation/phone/apps/meetings/scripts/meetings_view.gd")
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const ChangeRequestCard = preload("res://game/presentation/phone/apps/crews/scripts/change_request_card.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const CREWS := Color(0.357, 0.373, 0.78)        # 5B5FC7, the Crews icon
const CHATEO := Color(0.13, 0.72, 0.79)         # 22B8C9, the Chateo icon
const AVATAR_COLORS: Array[Color] = [
	Color(0.357, 0.373, 0.78), Color(0.961, 0.635, 0.039), Color(0.298, 0.765, 0.353),
	Color(0.184, 0.502, 0.929), Color(1.0, 0.435, 0.682), Color(0.635, 0.349, 0.969),
]
## Presence of team members (satire: nobody is ever simply available).
const PRESENCE: Array = [
	["Ocupado", Color(0.94, 0.23, 0.23)], ["Ausente", Color(1.0, 0.78, 0.16)],
	["No molestar", Color(0.94, 0.23, 0.23)], ["En una reunión", Color(0.94, 0.23, 0.23)],
]
## Per-app look. Crews: light corporate. Chateo: dark messenger.
const THEMES: Dictionary = {
	&"crews": {
		"bg": Color(0.93, 0.93, 0.98), "header": Color(1, 1, 1), "header_text": Color(0.24, 0.2, 0.5),
		"sub": Color(0.42, 0.4, 0.55), "text": Color(0.12, 0.1, 0.17), "muted": Color(0.42, 0.4, 0.52),
		"row": Color(1, 1, 1), "row_unread": Color(0.96, 0.95, 1.0), "row_border": Color(0.122, 0.098, 0.165),
		"badge": Color(0.357, 0.373, 0.78), "badge_text": Color(1, 1, 1), "header_h": HEADER_H_TABS,
	},
	&"chateo": {   # shared palette (decision of 2/12)
		"bg": Palette.BACKGROUND, "header": Palette.PANEL, "header_text": Palette.TEXT,
		"sub": Palette.TEXT_MUTED, "text": Palette.TEXT, "muted": Palette.TEXT_MUTED,
		"row": Color(0, 0, 0, 0), "row_unread": Color(1, 1, 1, 0.05), "row_border": Palette.PANEL_BORDER,
		"badge": Palette.BUTTON, "badge_text": Palette.TEXT, "header_h": HEADER_H_TABS,
	},
}
## Tab text of each Mensajes section (#176).
const SECTION_NAMES: Dictionary[StringName, String] = {
	&"compose": "Redactar", &"chats": "Chats", &"requests": "Solicitudes",
}
## Counter on each Mensajes tab: text size, round badge diameter and gap to the tab edge.
const TAB_BADGE_FONT := UiTokens.CAPTION
const TAB_BADGE_SIZE := UiTokens.SPACE_6 - UiTokens.SPACE_1
const TAB_BADGE_GAP := UiTokens.SPACE_1
## Section tabs (#178): one comfortable height; the open tab is filled, white and underlined in the accent.
const TAB_H := UiTokens.SPACE_6 + UiTokens.SPACE_4
const TAB_UNDERLINE := UiTokens.BORDER   # thin borders only in Mensajes (2/12)
## Header (#178): back button and app logo share one size; title and subtitle keep SPACE_1 apart.
const HEADER_ICON := UiTokens.SPACE_6 + UiTokens.SPACE_4
const HEADER_BADGE := UiTokens.SPACE_6 + UiTokens.SPACE_1
## Header heights: with the tab row, and without it (inside a chat or a hosted view).
const HEADER_H_TABS := float(UiTokens.SPACE_6 * 4)
const HEADER_H := UiTokens.SPACE_6 * 3
## Mensajes: thin light focus and selection border (shared palette of 2/12).
const FOCUS_BORDER := 2
## Mensajes: bubbles of the client and of the player.
const IN_BUBBLE := Palette.PANEL_BORDER
const OUT_BUBBLE := Palette.BUTTON_PRESSED
## Project row nested under a client in Chats: lowest height and vertical padding.
const PROJECT_ROW_MIN_H := 66.0
const PROJECT_ROW_PAD := 8.0
const SECTION_TIPS: Dictionary[StringName, String] = {
	&"compose": "Redactar mensaje nuevo: ofrece tus servicios a un cliente",
	&"chats": "Tus chats, agrupados por cliente, con sus proyectos",
	&"requests": "Solicitudes de mensajes: clientes que te escriben primero",
}

## &"crews" (team, satire) or &"chateo" (clients + offers).
@export var mode: StringName = &"crews"
## Turns off the entry animation of new items.
@export var reduce_motion: bool = false

var _messages: Array[Dictionary] = []   # {id, sender, body, unread, seq}
var _offers: Array[Dictionary] = []     # {id, client, summary, payment, deadline, pending, seq}
var _open_sender: String = ""
var _rows: Dictionary[String, Button] = {}
var _seen: Dictionary[String, bool] = {}
var _replies: Dictionary = {}   # message id -> {options: PackedStringArray, pending: int}
var _reply_panel: PanelContainer
var _reply_title: Label
var _reply_buttons: VBoxContainer
var _t: Dictionary = THEMES[&"crews"]
var _contracts_view: Control = null   # only in the app that hosts the contracts
var _has_contracts: bool = false
var _contracts_open: bool = false
var _contract_offers: Array = []
var _contract_projects: Array = []
var _contracts_summary: Label = null
var _contracts_near: Control = null
var _team_view: Control = null   # only in the app that hosts the team view
var _has_team: bool = false
var _team_open: bool = false
var _team_state: Dictionary = {}
## A hidden phone keeps only the latest team state and rebuilds once when shown (A16-002).
## A visible one rebuilds at once: the phone's setters are synchronous by contract.
var _team_queued := false
var _team_stale := false
## Times the team view was rebuilt; the tests count the coalescing with it.
var _team_view_updates := 0
var _team_summary: Label = null
var _meetings_view: Control = null   # only in the app that hosts the daily meetings
var _has_meetings: bool = false
var _meetings_open: bool = false
var _meetings_state: Dictionary = {}
var _meetings_summary: Label = null
# Mensajes (#176)
var _sections: Array[StringName] = [&"chats"]
var _section: StringName = &"chats"
var _section_hint: String = ""
var _clients: Array = []    # the phone's get_clients()
var _projects: Array = []   # the phone's get_contracts()
var _section_bar: HBoxContainer = null
var _section_tabs: Dictionary[StringName, Button] = {}
var _compose_rows: Dictionary[StringName, Control] = {}
var _project_rows: Dictionary[StringName, Button] = {}
var _outreach_bar: PanelContainer = null
var _outreach_status: Label
var _outreach_send: Button
var _chat_key: String = ""   # open thread and its size, to scroll to the newest message
# #189
var _changes: Array[Dictionary] = []   # the phone's get_change_requests()
var _reputation: Dictionary = {}       # {value, scale}; empty = not shown

var _title: Label
var _subtitle: Label
var _logo: Control
var _back: Button
var _badge: PanelContainer
var _badge_label: Label
var _tabs: HBoxContainer
var _header: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat: VBoxContainer
var _wallpaper: Control
var _composer: PanelContainer


func _ready() -> void:
	_t = THEMES.get(mode, THEMES[&"crews"])
	_build()
	_rebuild()
	if _has_contracts:
		set_contracts(_contract_offers, _contract_projects)
	if _has_team:
		set_team(_team_state)
	if _has_meetings:
		set_meetings(_meetings_state)


## Called by the phone before the app enters the tree.
func configure(app_id: StringName, _display: String) -> void:
	if THEMES.has(app_id):
		mode = app_id


## Messages as the phone stores them: {id, sender, body, unread, seq}.
func set_messages(messages: Array[Dictionary]) -> void:
	_messages = messages.duplicate(true)
	if is_node_ready():
		_rebuild()


## Offers (Chateo only): {id, client, summary, payment, deadline, pending, seq}.
func set_offers(offers: Array[Dictionary]) -> void:
	_offers.clear()
	if mode == &"chateo":   # Crews never shows offers
		_offers.assign(offers.duplicate(true))
	if is_node_ready():
		_rebuild()


## Change requests that arrive in this app (#189): the phone's get_change_requests().
## Each one is a card in the conversation with its client.
func set_change_requests(requests: Array) -> void:
	_changes.assign(requests.duplicate(true))
	if is_node_ready():
		_rebuild()


## Aggregated reputation shown as data on top of the chats (#189). [param shown] false
## hides the line; a negative [param value] shows "—".
func set_reputation(value: int, scale: int, shown: bool) -> void:
	var state: Dictionary = {"value": value, "scale": scale} if shown else {}
	if state == _reputation:
		return
	_reputation = state
	if is_node_ready():
		_rebuild()


## Text of the reputation value ("" while hidden).
func get_reputation_text() -> String:
	if _reputation.is_empty():
		return ""
	var value: int = _reputation["value"]
	return "%s/%d" % [str(value) if value >= 0 else "—", _reputation["scale"]]


## Card of a change request in the open conversation (null if not shown).
func get_change_card(request_id: StringName) -> Control:
	return _chat.find_child("Change_%s" % request_id, true, false) as Control


## Reply options per message: {id: {options, pending}} (pending = chosen index or -1).
func set_reply_options(replies: Dictionary) -> void:
	_replies = replies.duplicate(true)
	if is_node_ready():
		_rebuild()


## The reply buttons shown now (tests).
func get_reply_buttons() -> Array[Button]:
	var list: Array[Button] = []
	if _reply_panel.visible:
		for child in _reply_buttons.get_children():
			list.append(child as Button)
	return list


## Makes this app the host of the contracts view and shows these [param offers] and
## [param contracts] in it (#135). Only the host app receives this call.
func set_contracts(offers: Array, contracts: Array) -> void:
	_contract_offers = offers
	_contract_projects = contracts
	var first: bool = not _has_contracts or _contracts_view == null
	_has_contracts = true
	if not is_node_ready():
		return
	if first:
		_build_contracts_view()
		_rebuild()   # adds the way in to the list
	_contracts_view.set_entries(offers, contracts)
	_refresh_contracts_row()
	if _contracts_open:
		_subtitle.text = _contracts_text()


## Opens the contracts view (does nothing if this app does not host it).
func open_contracts() -> void:
	if _contracts_view == null:
		return
	_open_sender = ""
	_team_open = false
	_meetings_open = false
	_contracts_open = true
	_rebuild()
	_contracts_view.scroll_to_top()
	_focus_later.call_deferred(_back)


func close_contracts() -> void:
	_contracts_open = false
	_rebuild()
	var row: Control = _list.get_node_or_null("ContractsRow")
	if row != null:
		_focus_later.call_deferred(row)


func is_contracts_open() -> bool:
	return _contracts_open


## Makes this app the host of the team view (#138) and shows [param state] (the phone's
## get_team()) in it. Only the host app receives this call.
func set_team(state: Dictionary) -> void:
	_team_state = state
	var first: bool = not _has_team or _team_view == null
	_has_team = true
	if not is_node_ready():
		return
	if first:
		_build_team_view()
		_rebuild()   # adds the way in to the list
		_apply_team()
		return
	_queue_team()


func _queue_team() -> void:
	if is_visible_in_tree():
		_apply_team()
	else:
		_team_stale = true


func _apply_team() -> void:
	_team_queued = false
	_team_stale = false
	if _team_view == null:
		return
	_team_view_updates += 1
	_team_view.set_team(_team_state)
	if _team_summary != null:
		_team_summary.text = TeamView.summary_text(_team_state)
	if _team_open:
		_subtitle.text = TeamView.summary_text(_team_state)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _team_stale and is_visible_in_tree() and not _team_queued:
		_team_queued = true
		_apply_team.call_deferred()


## Opens the team view (does nothing if this app does not host it).
func open_team() -> void:
	if _team_view == null:
		return
	_open_sender = ""
	_contracts_open = false
	_meetings_open = false
	_team_open = true
	_rebuild()
	_team_view.scroll_to_top()
	_focus_later.call_deferred(_back)


func close_team() -> void:
	_team_open = false
	_rebuild()
	var row: Control = _list.get_node_or_null("TeamRow")
	if row != null:
		_focus_later.call_deferred(row)


func is_team_open() -> bool:
	return _team_open


## Makes this app the host of the daily meetings (#203) and shows [param state] in them.
func set_meetings(state: Dictionary) -> void:
	_meetings_state = state
	var first: bool = not _has_meetings or _meetings_view == null
	_has_meetings = true
	if not is_node_ready():
		return
	var had_row: bool = _list.get_node_or_null("MeetingsRow") != null
	if first:
		_build_meetings_view()
	_meetings_view.set_meetings(state)
	var wants_row: bool = not state.get("meetings", []).is_empty()
	if first or had_row != wants_row:
		_rebuild()   # adds or removes the way in
	if _meetings_summary != null:
		_meetings_summary.text = MeetingsView.summary_text(state)
	if _meetings_open:
		_subtitle.text = MeetingsView.summary_text(state)


## Opens the daily meetings (does nothing if this app does not host them).
func open_meetings() -> void:
	if _meetings_view == null:
		return
	_open_sender = ""
	_contracts_open = false
	_team_open = false
	_meetings_open = true
	_rebuild()
	_meetings_view.scroll_to_top()
	_focus_later.call_deferred(_back)


func close_meetings() -> void:
	_meetings_open = false
	_rebuild()
	var row: Control = _list.get_node_or_null("MeetingsRow")
	if row != null:
		_focus_later.call_deferred(row)


func is_meetings_open() -> bool:
	return _meetings_open


# --- Mensajes: sections, clients and projects (#176) ------------------------------

## Mensajes state from the phone: {sections (visible, in tab order), hint (why a section
## is missing), clients (get_clients()), projects (get_contracts())}.
func set_messaging(state: Dictionary) -> void:
	_sections.assign(state.get("sections", [&"chats"]))
	_section_hint = state.get("hint", "")
	_clients = state.get("clients", [])
	_projects = state.get("projects", [])
	if not _sections.has(_section):
		_section = &"chats"
	if is_node_ready():
		_rebuild()


## Shows [param section] of the list (`&"compose"`, `&"chats"`, `&"requests"`); one that
## the stage hides opens Chats. Leaves any open conversation or hosted view.
func open_section(section: StringName) -> void:
	_section = section if _sections.has(section) else &"chats"
	_open_sender = ""
	_contracts_open = false
	_team_open = false
	_meetings_open = false
	_rebuild()


func get_section() -> StringName:
	return _section


## Sections shown now, in tab order.
func get_sections() -> Array[StringName]:
	return _sections.duplicate()


## Row of a client in Redactar (null if not shown).
func get_compose_row(client_id: StringName) -> Control:
	var row: Control = _compose_rows.get(client_id, null)
	return row if is_instance_valid(row) else null


func get_compose_button(client_id: StringName) -> Button:
	var row: Control = get_compose_row(client_id)
	return row.find_child("Send", true, false) as Button if row != null else null


## "Ofrecer servicios" at the bottom of a known client's chat.
func get_outreach_button() -> Button:
	return _outreach_send


## Row of a project nested under its client in Chats (null if not shown).
func get_project_row(project_id: StringName) -> Button:
	var row: Button = _project_rows.get(project_id, null)
	return row if is_instance_valid(row) else null


## Back inside the app: from a conversation or the contracts view to the list. false
## on the list.
func handle_back() -> bool:
	if _meetings_open:
		if not _meetings_view.handle_back():
			close_meetings()
		return true
	if _team_open:
		if not _team_view.handle_back():
			close_team()
		return true
	if _contracts_open:
		if not _contracts_view.handle_back():
			close_contracts()
		return true
	if _open_sender.is_empty():
		return false
	close_conversation()
	return true


## Opens the conversation with [param sender]; reports its unread messages.
func open_conversation(sender: String) -> void:
	_contracts_open = false
	_team_open = false
	_meetings_open = false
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


func get_conversation_row(sender: String) -> Button:
	var row: Button = _rows.get(sender, null)
	return row if is_instance_valid(row) else null


## Conversations, most recent first: {sender, last_body, unread, count, offers, request}.
## [code]request[/code] (Mensajes): the client wrote first, the player has not written
## back and has no project with them.
func get_conversations() -> Array[Dictionary]:
	var by_sender: Dictionary[String, Dictionary] = {}
	var project_clients: Dictionary = _project_clients()
	var day_seq: Dictionary[String, int] = {}   # sender -> seq of the message that gave last_day
	for item in _items():
		var sender: String = item["sender"]
		if not by_sender.has(sender):
			by_sender[sender] = {"sender": sender, "last_body": "", "unread": 0, "count": 0, "offers": 0, "last_seq": -1,
				"last_day": -1, "request": false, "mine": false, "changes": 0}
		var entry: Dictionary = by_sender[sender]
		if item["day"] >= 0 and item["seq"] > day_seq.get(sender, -1):
			day_seq[sender] = item["seq"]
			entry["last_day"] = item["day"]
		if item["seq"] > entry["last_seq"]:
			entry["last_seq"] = item["seq"]
			entry["last_body"] = item["preview"]
		if item["kind"] == &"message":
			entry["count"] += 1
			if item["unread"]:
				entry["unread"] += 1
			entry["request"] = entry["request"] or item["data"].get("request", false)
			entry["mine"] = entry["mine"] or item["data"].get("from_player", false)
			# Any earlier message that is not a request means you already talk (2/12).
			entry["talked"] = entry.get("talked", false) or not item["data"].get("request", false)
		elif item["kind"] == &"change":
			if not item["pending"]:
				entry["changes"] += 1   # still waiting for the player's answer
		elif not item["pending"]:
			entry["offers"] += 1
	for entry in by_sender.values():
		entry["request"] = entry["request"] and not entry["mine"] and not entry.get("talked", false) and not project_clients.has(entry["sender"])
		entry.erase("mine")
		entry.erase("talked")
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


## Accept / reject buttons of an offer card in the open conversation.
func get_offer_buttons(offer_id: StringName) -> Array[Button]:
	var card: Node = _chat.find_child("Offer_%s" % offer_id, true, false)
	if card == null:
		return []
	return [card.find_child("Accept", true, false) as Button, card.find_child("Reject", true, false) as Button]


# --- Data helpers ----------------------------------------------------------------

func _items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for message in _messages:
		var mine: bool = message.get("from_player", false)
		items.append({"kind": &"message", "sender": message["sender"], "seq": message["seq"], "preview": ("Tú: " if mine else "") + _one_line(message["body"]),
			"unread": message["unread"], "day": int(message.get("day", -1)), "data": message})
	for offer in _offers:
		items.append({"kind": &"offer", "sender": offer["client"], "seq": offer["seq"], "preview": "Oferta: " + _one_line(offer["summary"]),
			"pending": offer.get("pending", false), "day": -1, "data": offer})
	for change in _changes:
		items.append({"kind": &"change", "sender": change["client"], "seq": change["seq"], "preview": "Cambio de alcance: " + _one_line(change["body"]),
			"pending": change["state"] != &"pending" or change["pending"] != &"", "day": -1, "data": change})
	return items


## A conversation can be open for a sender with messages or offers and, in Mensajes,
## for a client with projects or listed by the domain (an empty thread to write in).
func _has_sender(sender: String) -> bool:
	for item in _items():
		if item["sender"] == sender:
			return true
	return _project_clients().has(sender) or not _client_by_name(sender).is_empty()


## Client names with at least one project (Mensajes).
func _project_clients() -> Dictionary:
	var names: Dictionary = {}
	for project in _projects:
		names[project["client"]] = true
	return names


func _client_by_name(client_name: String) -> Dictionary:
	for client in _clients:
		if client["name"] == client_name:
			return client
	return {}


func _client_by_id(client_id: StringName) -> Dictionary:
	for client in _clients:
		if client["id"] == client_id:
			return client
	return {}


func _accent() -> Color:
	return CHATEO if mode == &"chateo" else CREWS


func _presence(sender: String) -> Array:
	return PRESENCE[absi(sender.hash()) % PRESENCE.size()]


# --- View: frame -------------------------------------------------------------------

func _build() -> void:
	var header_h: float = _t["header_h"]
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = _t["bg"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	if mode == &"chateo":
		_wallpaper = Control.new()   # doodle wallpaper behind the conversation
		_wallpaper.name = "ChatWallpaper"
		_wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_wallpaper.offset_top = header_h
		_wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wallpaper.draw.connect(_draw_wallpaper)
		add_child(_wallpaper)

	var header := PanelContainer.new()
	_header = header
	header.name = "Header"
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.custom_minimum_size = Vector2(0, header_h)
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = _t["header"]
	header_style.border_width_bottom = 4 if mode == &"crews" else 2
	header_style.border_color = Palette.OUTLINE if mode == &"crews" else Palette.PANEL_BORDER
	header_style.content_margin_left = UiTokens.SPACE_4
	header_style.content_margin_right = UiTokens.SPACE_4
	header_style.content_margin_top = UiTokens.SPACE_3
	header.add_theme_stylebox_override(&"panel", header_style)
	add_child(header)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	header.add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	column.add_child(row)
	_back = Button.new()
	_back.name = "ChatsBack"
	_back.tooltip_text = "Volver a los chats"
	_back.custom_minimum_size = Vector2(HEADER_ICON, HEADER_ICON)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back.text = ""
	var back_tint: Color = Color(0, 0, 0, 0.06) if mode == &"crews" else Color(1, 1, 1, 0.12)
	for state in [&"normal", &"hover", &"pressed", &"focus"]:
		var style: StyleBoxFlat
		if mode == &"crews":
			style = FocusRing.ring(HEADER_ICON >> 1, true) if state == &"focus" else _box(back_tint if state == &"normal" else back_tint * Color(1, 1, 1, 2.2), UiTokens.BORDER,
				Palette.OUTLINE, HEADER_ICON >> 1, 0, 0)
		elif state == &"focus":
			style = _focus_box(HEADER_ICON >> 1)
		else:
			style = _box(back_tint if state == &"normal" else back_tint * Color(1, 1, 1, 2.2), UiTokens.BORDER_THIN, Palette.PANEL_BORDER, HEADER_ICON >> 1, 0, 0)
		_back.add_theme_stylebox_override(state, style)
	_back.draw.connect(_draw_back_chevron)   # drawn, so it is exactly centered
	_back.pressed.connect(handle_back)
	row.add_child(_back)
	_logo = Control.new()
	_logo.name = "HeaderLogo"
	_logo.custom_minimum_size = Vector2(HEADER_ICON, HEADER_ICON)
	_logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.draw.connect(_draw_header_logo)
	row.add_child(_logo)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	row.add_child(titles)
	_title = _label("", UiTokens.SUBTITLE, _t["header_text"], true)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_title)
	_subtitle = _label("", UiTokens.CAPTION, _t["sub"], false)
	_subtitle.name = "Subtitle"
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_subtitle)
	_badge = PanelContainer.new()
	_badge.name = "UnreadBadge"
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge.custom_minimum_size = Vector2(HEADER_BADGE, HEADER_BADGE)
	_badge.add_theme_stylebox_override(&"panel", _box(_t["badge"], 3 if mode == &"crews" else 0, Palette.OUTLINE, UiTokens.RADIUS_L, 0, UiTokens.SPACE_3))
	row.add_child(_badge)
	_badge_label = _label("", UiTokens.CAPTION, _t["badge_text"], true)
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.add_child(_badge_label)
	if mode == &"crews":
		_tabs = HBoxContainer.new()   # decorative corporate tabs; only "Chat" is real
		_tabs.name = "Tabs"
		_tabs.add_theme_constant_override(&"separation", 0)
		column.add_child(_tabs)
		for tab in ["Actividad", "Chat", "Calendario"]:
			var holder := VBoxContainer.new()
			holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			holder.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
			var active: bool = tab == "Chat"
			var tab_label := _label(tab, UiTokens.CAPTION, CREWS if active else Color(0.55, 0.53, 0.66), active)
			tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			holder.add_child(tab_label)
			var underline := ColorRect.new()
			underline.custom_minimum_size = Vector2(0, UiTokens.SPACE_1)
			underline.color = CREWS if active else Color(0, 0, 0, 0)
			holder.add_child(underline)
			_tabs.add_child(holder)
	else:
		_build_section_bar(column)

	_scroll = _make_scroll("ListScroll", header_h)
	_list = _make_column(_scroll, "List", UiTokens.SPACE_3 if mode == &"crews" else 0, UiTokens.SPACE_4 if mode == &"crews" else 0)
	_chat_scroll = _make_scroll("ChatScroll", header_h)
	_chat_scroll.offset_bottom = -78
	_chat = _make_column(_chat_scroll, "Chat", UiTokens.SPACE_3, UiTokens.SPACE_4)
	_build_composer()
	_build_reply_panel()
	if mode == &"chateo":
		_build_outreach_bar()


## Mensajes: the real tabs Redactar · Chats · Solicitudes (#176). Hidden by stage as the
## phone says; each one with a counter of unread chats in it.
func _build_section_bar(column: VBoxContainer) -> void:
	_section_bar = HBoxContainer.new()
	_section_bar.name = "Sections"
	_section_bar.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	column.add_child(_section_bar)
	for section in SECTION_NAMES:
		var tab := Button.new()
		tab.name = "Tab_%s" % section
		tab.text = SECTION_NAMES[section]
		tab.tooltip_text = SECTION_TIPS[section]
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, TAB_H)
		tab.focus_mode = Control.FOCUS_ALL
		tab.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
		tab.pressed.connect(open_section.bind(section))
		# Counter right after the tab text, vertically centered; text and counter are
		# centered together (see _refresh_sections), so it never covers the text.
		var badge := PanelContainer.new()
		badge.name = "Count"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.custom_minimum_size = Vector2(TAB_BADGE_SIZE, TAB_BADGE_SIZE)
		badge.set_anchors_preset(Control.PRESET_CENTER)
		badge.add_theme_stylebox_override(&"panel", _box(_t["badge"], 0, _t["badge"], TAB_BADGE_SIZE >> 1, 0, UiTokens.SPACE_2))
		var count := _label("", TAB_BADGE_FONT, _t["badge_text"], true)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(count)
		tab.add_child(badge)
		_section_bar.add_child(tab)
		_section_tabs[section] = tab


## Visible tabs, the active one underlined and bold, and their counters.
func _refresh_sections() -> void:
	if _section_bar == null:
		return
	var counts: Dictionary[StringName, int] = {&"compose": 0, &"chats": 0, &"requests": 0}
	for conversation in _section_conversations(&"chats"):
		counts[&"chats"] += conversation["unread"]
	for conversation in _section_conversations(&"requests"):
		counts[&"requests"] += conversation["unread"]
	for section in _section_tabs:
		var tab: Button = _section_tabs[section]
		tab.visible = _sections.has(section)
		var active: bool = section == _section
		tab.theme_type_variation = &"BoldLabel" if active else &""
		var badge: PanelContainer = tab.get_node("Count")
		badge.visible = counts[section] > 0
		(badge.get_child(0) as Label).text = str(counts[section])
		# Room for the counter on the right of the content area: the text, centered in
		# what is left, starts where the group "text + gap + counter" would start.
		var badge_size: Vector2 = badge.get_combined_minimum_size()
		var room: float = badge_size.x + TAB_BADGE_GAP if badge.visible else 0.0
		var text_w: float = tab.get_theme_font(&"font").get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tab.get_theme_font_size(&"font_size")).x
		var half: float = (text_w + room) * 0.5
		badge.offset_left = half - badge_size.x
		badge.offset_right = half
		badge.offset_top = -badge_size.y * 0.5
		badge.offset_bottom = badge_size.y * 0.5
		for state in [&"normal", &"hover", &"pressed"]:
			var style := StyleBoxFlat.new()
			style.content_margin_left = 0
			style.content_margin_right = room
			style.bg_color = Color(1, 1, 1, 0.14 if state != &"normal" else (0.1 if active else 0.0))
			style.border_width_bottom = TAB_UNDERLINE if active else UiTokens.BORDER_THIN
			style.border_color = Palette.ACCENT if active else Palette.PANEL_BORDER
			style.set_corner_radius_all(UiTokens.RADIUS_M)
			style.corner_radius_bottom_left = 0
			style.corner_radius_bottom_right = 0
			tab.add_theme_stylebox_override(state, style)
		tab.add_theme_stylebox_override(&"focus", _focus_box(UiTokens.RADIUS_M))
		var ink: Color = Palette.TEXT if active else _t["sub"]
		for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
			tab.add_theme_color_override(color_name, ink)


## Conversations of a Mensajes section: Solicitudes holds the requests; Chats holds the
## rest (and the requests too while the stage hides Solicitudes).
func _section_conversations(section: StringName) -> Array[Dictionary]:
	var requests_shown: bool = _sections.has(&"requests")
	var list: Array[Dictionary] = []
	for conversation in get_conversations():
		var is_request: bool = conversation["request"] and requests_shown
		if (section == &"requests") == is_request:
			list.append(conversation)
	return list


## Bottom bar of a known client's chat: the relationship in text and "Ofrecer servicios"
## (a retry with an old client, or the first message to a new one).
func _build_outreach_bar() -> void:
	_outreach_bar = PanelContainer.new()
	_outreach_bar.name = "OutreachBar"
	_outreach_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_outreach_bar.offset_left = 10
	_outreach_bar.offset_right = -10
	_outreach_bar.offset_bottom = -8
	_outreach_bar.offset_top = -8
	_outreach_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_outreach_bar.add_theme_stylebox_override(&"panel", _box(Palette.PANEL, UiTokens.BORDER, Palette.PANEL_BORDER, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_4))
	_outreach_bar.hide()
	add_child(_outreach_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	_outreach_bar.add_child(row)
	_outreach_status = _label("", UiTokens.CAPTION, _t["sub"], false)
	_outreach_status.name = "OutreachStatus"
	_outreach_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outreach_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outreach_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_outreach_status)
	_outreach_send = _pill_button("OutreachSend", "Ofrecer servicios")
	_outreach_send.tooltip_text = "Enviar otra vez una oferta de servicios a este cliente"
	_outreach_send.pressed.connect(func() -> void:
		var client: Dictionary = _client_by_name(_open_sender)
		if not client.is_empty():
			_request_outreach(client["id"], false))
	row.add_child(_outreach_send)


## Action pill button of Mensajes (Enviar, Ofrecer servicios): the one action green.
func _pill_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(112, 52)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.theme_type_variation = &"BoldLabel"
	button.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
	for state in [&"normal", &"hover", &"pressed", &"disabled"]:
		var fill: Color = Palette.BUTTON
		if state == &"hover":
			fill = Palette.BUTTON_HOVER
		elif state == &"pressed":
			fill = Palette.BUTTON_PRESSED
		elif state == &"disabled":
			fill = Color(1, 1, 1, 0.1)
		button.add_theme_stylebox_override(state, _box(fill, 0, fill, 26, UiTokens.SPACE_1, UiTokens.SPACE_4))
	button.add_theme_stylebox_override(&"focus", _focus_box(26, UiTokens.SPACE_1, UiTokens.SPACE_4))
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(color_name, Palette.TEXT)
	button.add_theme_color_override(&"font_disabled_color", _t["sub"])
	return button


## Asks to offer services to a client (once while it waits). From Redactar the thread
## opens, so the player sees the message and, later, the answer.
func _request_outreach(client_id: StringName, open_thread: bool) -> void:
	var client: Dictionary = _client_by_id(client_id)
	if client.is_empty() or client["pending"]:
		return
	outreach_requested.emit(client_id)
	if open_thread:
		open_conversation(client["name"])


## The outreach bar replaces the disabled composer in the chat of a client the domain
## listed (and gives way to the reply options when there are some).
func _refresh_outreach(in_chat: bool, reply_target: StringName) -> void:
	if _outreach_bar == null:
		return
	var client: Dictionary = _client_by_name(_open_sender) if in_chat and reply_target == &"" else {}
	_outreach_bar.visible = not client.is_empty()
	if client.is_empty():
		return
	_composer.visible = false
	_outreach_status.text = client["status_text"]
	_outreach_send.disabled = client["pending"]   # no waiting text (comment of 2/12)
	_outreach_send.text = "Ofrecer servicios"
	_chat_scroll.offset_bottom = -100


## Up to 3 reply options at the bottom of the conversation (no free typing).
func _build_reply_panel() -> void:
	_reply_panel = PanelContainer.new()
	_reply_panel.name = "Replies"
	_reply_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_reply_panel.offset_left = 10
	_reply_panel.offset_right = -10
	_reply_panel.offset_bottom = -8
	_reply_panel.offset_top = -8
	_reply_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN   # grows up from the bottom edge
	if mode == &"crews":
		_reply_panel.add_theme_stylebox_override(&"panel", _box(Color(1, 1, 1), UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_3))
	else:
		_reply_panel.add_theme_stylebox_override(&"panel", _box(Palette.PANEL, UiTokens.BORDER, Palette.PANEL_BORDER, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_3))
	add_child(_reply_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	_reply_panel.add_child(column)
	_reply_title = _label("Elige tu respuesta", UiTokens.CAPTION, _t["muted"], true)
	column.add_child(_reply_title)
	_reply_buttons = VBoxContainer.new()
	_reply_buttons.name = "ReplyButtons"
	_reply_buttons.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	column.add_child(_reply_buttons)


## The newest message in the open conversation that has reply options. In Mensajes a
## chosen option leaves at once: there is no visible "Enviando…" (comment of 2/12).
func _reply_target() -> StringName:
	var best: StringName = &""
	var best_seq: int = -1
	for message in _messages:
		if mode == &"chateo" and _replies.get(message["id"], {}).get("pending", -1) >= 0:
			continue
		if message["sender"] == _open_sender and _replies.has(message["id"]) and message["seq"] > best_seq:
			best = message["id"]
			best_seq = message["seq"]
	return best


func _refresh_replies(in_chat: bool) -> void:
	_clear(_reply_buttons)
	var target: StringName = _reply_target() if in_chat else &""
	_reply_panel.visible = target != &""
	_composer.visible = in_chat and target == &""
	_refresh_outreach(in_chat, target)
	if target == &"":
		if _outreach_bar == null or not _outreach_bar.visible:
			_chat_scroll.offset_bottom = -78
		return
	var entry: Dictionary = _replies[target]
	var options: PackedStringArray = entry["options"]
	var pending: int = entry.get("pending", -1)
	_reply_title.text = "Enviando…" if pending >= 0 else "Elige tu respuesta"
	var crews: bool = mode == &"crews"
	for i in options.size():
		var button := Button.new()
		button.name = "Reply%d" % i
		button.text = options[i]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 + UiTokens.SPACE_5)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = pending >= 0
		var chosen: bool = pending == i
		var fill: Color
		var ink: Color
		if crews:
			fill = Color(0.93, 0.93, 1.0) if not chosen else CREWS
			ink = CREWS if not chosen else Color.WHITE
		else:
			fill = Color(1, 1, 1, 0.08) if not chosen else Palette.BUTTON
			ink = Palette.TEXT
		var radius: int = 12 if crews else 24
		for state in [&"normal", &"hover", &"pressed", &"disabled"]:
			var bg: Color = fill
			if state == &"hover":
				bg = fill.lightened(0.08) if not crews else Color(0.86, 0.86, 1.0)
			elif state == &"disabled" and not chosen:
				bg = Color(fill, fill.a * 0.5)
			button.add_theme_stylebox_override(state, _box(bg, 3 if crews else 1, Palette.OUTLINE if crews else Palette.PANEL_BORDER, radius, UiTokens.SPACE_2, UiTokens.SPACE_4))
		button.add_theme_stylebox_override(&"focus", FocusRing.ring(radius, true) if crews else _focus_box(radius, UiTokens.SPACE_2, UiTokens.SPACE_4))
		for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_disabled_color"]:
			button.add_theme_color_override(color_name, ink if not (color_name == &"font_disabled_color" and not chosen) else Color(ink, 0.5))
		button.add_theme_font_size_override(&"font_size", UiTokens.CAPTION)
		button.pressed.connect(_on_reply_pressed.bind(target, i))
		_reply_buttons.add_child(button)
	_chat_scroll.offset_bottom = -(56.0 + options.size() * 66.0 + 24.0)


func _on_reply_pressed(message_id: StringName, index: int) -> void:
	if not _replies.has(message_id) or _replies[message_id].get("pending", -1) >= 0:
		return
	_replies[message_id]["pending"] = index
	_refresh_replies(true)
	reply_requested.emit(message_id, index)


func _make_scroll(node_name: String, top: float) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = top
	add_child(scroll)
	return scroll


## Column inside a scroll; everything in it must fit the width (no horizontal cut).
func _make_column(scroll: ScrollContainer, node_name: String, separation: int, side_margin: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, side_margin)
	margin.add_theme_constant_override(&"margin_top", UiTokens.SPACE_4 if side_margin > 0 else 0)
	margin.add_theme_constant_override(&"margin_bottom", UiTokens.SPACE_3)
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
	_composer.offset_top = -70
	_composer.offset_left = 12
	_composer.offset_right = -12
	_composer.offset_bottom = -8
	if mode == &"crews":
		_composer.add_theme_stylebox_override(&"panel", _box(Color(1, 1, 1), UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_M, UiTokens.SPACE_2, UiTokens.SPACE_4))
	else:
		_composer.add_theme_stylebox_override(&"panel", _box(Palette.PANEL, UiTokens.BORDER, Palette.PANEL_BORDER, 30, UiTokens.SPACE_2, UiTokens.SPACE_4))
	add_child(_composer)
	var hint := _label("Iniciar una publicación (desactivado)" if mode == &"crews" else "Responder no está disponible", UiTokens.CAPTION, _t["muted"], false)
	hint.name = "ComposerHint"
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_composer.add_child(hint)


# --- View: content --------------------------------------------------------------------

func _rebuild() -> void:
	var kept_focus: Array = _remember_focus()
	var in_chat: bool = not _open_sender.is_empty() and _has_sender(_open_sender)
	if not in_chat:
		_open_sender = ""
	var hosted: bool = _contracts_open or _team_open or _meetings_open   # a hosted view covers the list
	_back.visible = in_chat or hosted
	_scroll.visible = not in_chat and not hosted
	if _contracts_view != null:
		_contracts_view.visible = _contracts_open
	if _team_view != null:
		_team_view.visible = _team_open
	if _meetings_view != null:
		_meetings_view.visible = _meetings_open
	_chat_scroll.visible = in_chat
	if _wallpaper != null:
		_wallpaper.visible = in_chat
	var unread: int = get_unread_total()
	_badge.visible = unread > 0 and not in_chat and not hosted
	_badge_label.text = str(unread)
	var chats: int = (_client_groups() if mode == &"chateo" else get_conversations()).size()
	var noun: String = "chat" if chats == 1 else "chats"
	if mode == &"crews":
		if in_chat:
			_title.text = _open_sender
			# A client who sent a change request (#189) is not part of the team.
			var client: bool = _changes.any(func(change: Dictionary) -> bool: return change["client"] == _open_sender)
			_subtitle.text = "%s · %s" % [_presence(_open_sender)[0], "Cliente" if client else "Tu equipo"]
		else:
			_title.text = "Crews"
			_subtitle.text = "Estado: No molestar (nadie lo respeta)"
		if _tabs != null:
			_tabs.visible = not in_chat and not hosted
	else:
		var client: Dictionary = _client_by_name(_open_sender) if in_chat else {}
		_title.text = _open_sender if in_chat else "Mensajes"
		if in_chat:
			_subtitle.text = client["relationship_text"] if not client.is_empty() else "en línea"
		else:
			_subtitle.text = "Clientes · %d %s" % [chats, noun]
		if _section_bar != null:
			_section_bar.visible = not in_chat and not hosted
		_refresh_sections()
	_set_header_height(float(HEADER_H) if in_chat or hosted else float(_t["header_h"]))   # no empty band without tabs
	if _contracts_open:
		_title.text = "Contratos"
		_subtitle.text = _contracts_text()
	if _team_open:
		_title.text = "Equipo"
		_subtitle.text = TeamView.summary_text(_team_state)
	if _meetings_open:
		_title.text = "Reuniones de hoy"
		_subtitle.text = MeetingsView.summary_text(_meetings_state)
	_logo.queue_redraw()
	_clear(_list)
	_clear(_chat)
	_rows.clear()
	_compose_rows.clear()
	_project_rows.clear()
	_contracts_summary = null
	_contracts_near = null
	_team_summary = null
	_meetings_summary = null
	if in_chat:
		_build_chat()
	else:
		_build_list()
	_refresh_replies(in_chat)
	_animate_new(_chat if in_chat else _list)
	# Mensajes: a thread opens on its newest message and follows new ones (the answer to
	# an outreach and its offer arrive at the bottom).
	var chat_key: String = "%s:%d" % [_open_sender, _chat.get_child_count()] if in_chat else ""
	if mode == &"chateo" and in_chat and chat_key != _chat_key:
		_scroll_chat_to_end.call_deferred()
	_chat_key = chat_key
	_restore_focus(kept_focus)


## The focused control under a rebuilt container, as [container, path]; [] if focus is
## elsewhere. Rebuilding frees every row, so without this the player would lose the
## keyboard or gamepad position on each new message or clock tick (A16-003).
func _remember_focus() -> Array:
	var viewport: Viewport = get_viewport()
	var focused: Control = viewport.gui_get_focus_owner() if viewport != null else null
	if focused == null:
		return []
	for container: Control in [_list, _chat, _reply_buttons]:
		if container.is_ancestor_of(focused):
			return [container, _focus_path(focused, container)]
	return []


func _restore_focus(kept: Array) -> void:
	if kept.is_empty():
		return
	var target: Control = _find_by_focus_path(kept[0], kept[0], kept[1])
	if target != null and target.is_visible_in_tree():
		target.grab_focus()


## Stable address of a control inside [param container]: names, with `focus_key` meta
## replacing names that change on each rebuild and the child index for engine-made ones.
func _focus_path(control: Node, container: Node) -> String:
	var parts := PackedStringArray()
	var node: Node = control
	while node != null and node != container:
		var key: String = str(node.get_meta(&"focus_key", node.name))
		parts.append("#%d" % node.get_index() if key.begins_with("@") else key)
		node = node.get_parent()
	parts.reverse()
	return "/".join(parts)


func _find_by_focus_path(node: Node, container: Node, path: String) -> Control:
	for child in node.get_children():
		if child is Control and (child as Control).focus_mode != Control.FOCUS_NONE and _focus_path(child, container) == path:
			return child
		var found: Control = _find_by_focus_path(child, container, path)
		if found != null:
			return found
	return null


func _scroll_chat_to_end() -> void:
	# The column has its final height after a frame; a connection (not an await) dies
	# with the app if it is freed first.
	if is_inside_tree() and not get_tree().process_frame.is_connected(_scroll_now):
		get_tree().process_frame.connect(_scroll_now, CONNECT_ONE_SHOT)


func _scroll_now() -> void:
	_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)


func _set_header_height(h: float) -> void:
	_header.custom_minimum_size.y = h
	_header.offset_bottom = h   # anchored top-wide: set the offset, not the size
	_scroll.offset_top = h
	_chat_scroll.offset_top = h
	if _wallpaper != null:
		_wallpaper.offset_top = h
	if _contracts_view != null:
		_contracts_view.offset_top = h
	if _team_view != null:
		_team_view.offset_top = h
	if _meetings_view != null:
		_meetings_view.offset_top = h


# --- Contracts view (hosted) ------------------------------------------------------

func _build_contracts_view() -> void:
	_contracts_view = CONTRACTS_VIEW.instantiate()
	_contracts_view.ink = _t["text"]
	_contracts_view.focus_fallback = _back
	_contracts_view.hide()
	add_child(_contracts_view)
	_contracts_view.offset_top = _t["header_h"]
	_contracts_view.accept_requested.connect(func(id: StringName) -> void: offer_accept_requested.emit(id))
	_contracts_view.reject_requested.connect(func(id: StringName) -> void: offer_reject_requested.emit(id))
	_contracts_view.delivery_requested.connect(func(id: StringName) -> void: delivery_requested.emit(id))
	_contracts_view.cancel_requested.connect(func(id: StringName) -> void: cancel_requested.emit(id))
	_contracts_view.recovery_requested.connect(func(id: StringName) -> void: recovery_requested.emit(id))


## The team view, hosted like the contracts view (#138).
func _build_team_view() -> void:
	_team_view = TEAM_VIEW.instantiate()
	_team_view.focus_fallback = _back
	_team_view.hide()
	add_child(_team_view)
	_team_view.offset_top = _header.offset_bottom
	_team_view.hire_requested.connect(func(id: StringName) -> void: hire_requested.emit(id))
	_team_view.assign_requested.connect(func(id: StringName, project: StringName) -> void: assign_requested.emit(id, project))
	_team_view.fire_requested.connect(func(id: StringName) -> void: fire_requested.emit(id))
	_team_view.tool_change_requested.connect(func(id: StringName, level: int) -> void: tool_change_requested.emit(id, level))
	_team_view.policy_value_requested.connect(func(id: StringName, value: int) -> void: policy_value_requested.emit(id, value))
	_team_view.policy_toggle_requested.connect(func(id: StringName, on: bool) -> void: policy_toggle_requested.emit(id, on))


## The daily meetings, hosted like the contracts and the team views (#203).
func _build_meetings_view() -> void:
	_meetings_view = MEETINGS_VIEW.instantiate()
	_meetings_view.focus_fallback = _back
	_meetings_view.hide()
	add_child(_meetings_view)
	_meetings_view.offset_top = _header.offset_bottom
	_meetings_view.attend_requested.connect(func(id: StringName) -> void: meeting_attend_requested.emit(id))
	_meetings_view.skip_requested.connect(func(id: StringName) -> void: meeting_skip_requested.emit(id))
	_meetings_view.delegate_requested.connect(func(id: StringName) -> void: meeting_delegate_requested.emit(id))


## Pinned row with the meetings of the day, only while there are some.
func _meetings_row() -> Button:
	var crews: bool = mode == &"crews"
	var row := Button.new()
	row.name = "MeetingsRow"
	row.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 * 2 + UiTokens.SPACE_3)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.tooltip_text = "Atender, saltar o delegar las reuniones diarias"
	for state in [&"normal", &"hover", &"pressed"]:
		var bg := Color(1, 1, 1)
		if state == &"hover":
			bg = Color(0.93, 0.93, 1.0)
		elif state == &"pressed":
			bg = Color(0.86, 0.86, 0.98)
		var style := _box(bg, UiTokens.BORDER, Palette.OUTLINE, 14 if crews else 0, 0, 0)
		style.border_width_left = 10
		row.add_theme_stylebox_override(state, style)
	row.add_theme_stylebox_override(&"focus", FocusRing.inside(row.get_theme_stylebox(&"normal") as StyleBoxFlat))
	row.pressed.connect(open_meetings)
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 22
	hbox.offset_right = -16
	hbox.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(44, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_calendar_icon.bind(icon))
	hbox.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", -2)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	texts.add_child(_label("Reuniones de hoy", UiTokens.BODY, _t["text"], true))
	_meetings_summary = _label(MeetingsView.summary_text(_meetings_state), UiTokens.CAPTION, _t["muted"], false)
	_meetings_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(_meetings_summary)
	return row


## A calendar page with a red header and a dot on today.
func _draw_calendar_icon(icon: Control) -> void:
	var page := Rect2(3, 4, 38, 40)
	icon.draw_style_box(_box(Color.WHITE, UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_S, 0, 0), page)
	icon.draw_rect(Rect2(page.position + Vector2(3, 3), Vector2(page.size.x - 6, 9)), Palette.STRESS_CRITICAL)
	for i in 2:
		icon.draw_line(Vector2(14 + i * 16, 1), Vector2(14 + i * 16, 9), Palette.OUTLINE, 3.0)
	for r in 2:
		for c in 3:
			icon.draw_rect(Rect2(10 + c * 9, 20 + r * 9, 6, 6), CREWS if (r == 1 and c == 1) else Color(0.75, 0.74, 0.82))


## Pinned row on top of the chats: the way in to the team view (Crews violet).
func _team_row() -> Button:
	var crews: bool = mode == &"crews"
	var row := Button.new()
	row.name = "TeamRow"
	row.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 * 2 + UiTokens.SPACE_3)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.tooltip_text = "Candidatos, empleados y herramientas"
	for state in [&"normal", &"hover", &"pressed"]:
		var bg: Color = CREWS
		if state == &"hover":
			bg = bg.lightened(0.15)
		elif state == &"pressed":
			bg = bg.darkened(0.15)
		row.add_theme_stylebox_override(state, _box(bg, UiTokens.BORDER, Palette.OUTLINE, 14 if crews else 0, 0, 0))
	row.add_theme_stylebox_override(&"focus", FocusRing.inside(row.get_theme_stylebox(&"normal") as StyleBoxFlat) if crews else _focus_box(0))
	row.pressed.connect(open_team)
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 18
	hbox.offset_right = -16
	hbox.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(44, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_team_icon.bind(icon))
	hbox.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", -2)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	texts.add_child(_label("Equipo", UiTokens.BODY, Color.WHITE, true))
	_team_summary = _label(TeamView.summary_text(_team_state), UiTokens.CAPTION, Color.WHITE, false)
	_team_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(_team_summary)
	return row


## Three heads, the one in front larger.
func _draw_team_icon(icon: Control) -> void:
	for k in [[Vector2(10, 18), 7.0], [Vector2(34, 18), 7.0], [Vector2(22, 16), 9.0]]:
		var at: Vector2 = k[0]
		var r: float = k[1]
		var body := Rect2(at + Vector2(-r - 3, r + 4), Vector2(r * 2 + 6, r + 6))
		icon.draw_style_box(_box(Color.WHITE, UiTokens.BORDER, Palette.OUTLINE, int(r), 0, 0), body)
		icon.draw_circle(at, r + 2.5, Palette.OUTLINE, true, -1.0, true)
		icon.draw_circle(at, r, Color.WHITE, true, -1.0, true)


func _contracts_text() -> String:
	var projects: int = _contract_projects.size()
	var offers: int = _contract_offers.size()
	return "%d %s · %d %s" % [projects, "proyecto" if projects == 1 else "proyectos", offers, "oferta" if offers == 1 else "ofertas"]


## Pinned row on top of the chats: the way in to the contracts view.
func _contracts_row() -> Button:
	var crews: bool = mode == &"crews"
	var row := Button.new()
	row.name = "ContractsRow"
	row.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 * 2 + UiTokens.SPACE_3)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.tooltip_text = "Ver ofertas y proyectos"
	for state in [&"normal", &"hover", &"pressed"]:
		var bg: Color = Palette.BRAND_YELLOW
		if state == &"hover":
			bg = bg.lightened(0.25)
		elif state == &"pressed":
			bg = bg.darkened(0.12)
		row.add_theme_stylebox_override(state, _box(bg, UiTokens.BORDER, Palette.OUTLINE, 14 if crews else 0, 0, 0))
	row.add_theme_stylebox_override(&"focus", FocusRing.inside(row.get_theme_stylebox(&"normal") as StyleBoxFlat))
	row.pressed.connect(open_contracts)
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 18
	hbox.offset_right = -16
	hbox.add_theme_constant_override(&"separation", UiTokens.SPACE_4)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(44, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_contract_icon.bind(icon))
	hbox.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", -2)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	texts.add_child(_label("Contratos", UiTokens.BODY, Palette.OUTLINE, true))
	_contracts_summary = _label("", UiTokens.CAPTION, Palette.OUTLINE, false)
	_contracts_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(_contracts_summary)
	var near := PanelContainer.new()
	near.name = "NearTag"
	near.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	near.mouse_filter = Control.MOUSE_FILTER_IGNORE
	near.add_theme_stylebox_override(&"panel", _box(Palette.OUTLINE, UiTokens.BORDER_THIN, Palette.OUTLINE, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2))
	near.add_child(_label("Vence pronto", UiTokens.CAPTION, Palette.BRAND_YELLOW, true))
	hbox.add_child(near)
	_contracts_near = near
	_refresh_contracts_row()
	return row


func _refresh_contracts_row() -> void:
	if _contracts_summary == null:
		return
	_contracts_summary.text = _contracts_text()
	_contracts_near.visible = _contract_projects.any(func(entry: Dictionary) -> bool: return entry.get("near", false))


## A sheet of paper with a signature.
func _draw_contract_icon(icon: Control) -> void:
	icon.draw_style_box(_box(Color.WHITE, UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_S, 0, 0), Rect2(4, 1, 36, 46))
	for i in 3:
		icon.draw_line(Vector2(11, 12 + i * 8), Vector2(33 if i < 2 else 24, 12 + i * 8), Color(0.55, 0.53, 0.62), 3.0)
	icon.draw_polyline(PackedVector2Array([Vector2(12, 40), Vector2(17, 34), Vector2(20, 40), Vector2(26, 33), Vector2(32, 39)]), CREWS, 2.5, true)


func _build_list() -> void:
	var messages: bool = mode == &"chateo"
	if messages and _section == &"compose":
		_build_compose()
		return
	if messages and _section == &"requests":
		_build_requests()
		return
	if messages and not _section_hint.is_empty():
		var hint := _note(_section_hint)
		hint.get_child(0).name = "SectionHint"
		_list.add_child(hint)
	if not _reputation.is_empty():
		_list.add_child(_reputation_row())
	if _has_meetings and not _meetings_state.get("meetings", []).is_empty():
		_list.add_child(_meetings_row())
	if _has_team:
		_list.add_child(_team_row())
	if _has_contracts and not messages:   # Mensajes: no Contratos item (comment of 2/12)
		_list.add_child(_contracts_row())
	var conversations: Array[Dictionary] = _client_groups() if messages else get_conversations()
	if conversations.is_empty():
		var art := Control.new()
		art.name = "EmptyArt"
		art.custom_minimum_size = Vector2(0, 170)
		art.draw.connect(_draw_empty_art.bind(art))
		_list.add_child(art)
		var text: String = "Tu equipo está en silencio. Sospechoso."
		if messages:
			text = "Ningún cliente te escribe. Todavía." + (" Prueba en Redactar." if _sections.has(&"compose") else "")
		var empty := _label(text, UiTokens.BODY, _t["muted"], false)
		empty.name = "Empty"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(empty)
	for conversation in conversations:
		_list.add_child(_client_group(conversation) if messages else _conversation_row(conversation))


## Chats of Mensajes: the conversations of the section plus the clients that only have
## projects (no messages yet), at the end.
func _client_groups() -> Array[Dictionary]:
	var list: Array[Dictionary] = _section_conversations(&"chats")
	var listed: Dictionary = {}
	for conversation in list:
		listed[conversation["sender"]] = true
	for project in _projects:
		var client: String = project["client"]
		if not listed.has(client):
			listed[client] = true
			list.append({"sender": client, "last_body": "Sin mensajes todavía", "unread": 0, "count": 0, "offers": 0,
				"last_seq": -1, "request": false})
	return list


## A client's chat row with its projects nested under it (state and deadline).
func _client_group(conversation: Dictionary) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.name = "Client%d" % _rows.size()
	group.set_meta(&"focus_key", "Client_%s" % conversation["sender"])
	group.add_theme_constant_override(&"separation", 0)
	var row: Button = _conversation_row(conversation)
	group.add_child(row)
	var count: int = 0
	for project in _projects:
		if project["client"] == conversation["sender"]:
			group.add_child(_project_row(project))
			count += 1
	group.set_meta(&"anim_key", "%s:%d" % [row.get_meta(&"anim_key"), count])
	row.remove_meta(&"anim_key")
	return group


## One project under its client: brief, deadline and state, as received (#135 states).
func _project_row(project: Dictionary) -> Button:
	var row := Button.new()
	row.name = "Project_%s" % project["id"]
	_project_rows[project["id"]] = row
	row.custom_minimum_size = Vector2(0, PROJECT_ROW_MIN_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.focus_mode = Control.FOCUS_ALL
	row.tooltip_text = "Ver el proyecto en Contratos" if _contracts_view != null else "Abrir el chat del cliente"
	for state in [&"normal", &"hover", &"pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0.18) if state == &"normal" else Color(1, 1, 1, 0.08 if state == &"hover" else 0.12)
		style.border_width_bottom = 2
		style.border_color = _t["row_border"]
		row.add_theme_stylebox_override(state, style)
	row.add_theme_stylebox_override(&"focus", _focus_box(UiTokens.RADIUS_M))
	row.pressed.connect(_open_project.bind(project["id"], project["client"]))
	row.draw.connect(func() -> void:   # tree connector from the client's avatar
		var x: float = 45.0
		var mid: float = row.size.y * 0.5
		row.draw_line(Vector2(x, 0), Vector2(x, mid), Palette.TEXT_MUTED, 2.0, true)
		row.draw_line(Vector2(x, mid), Vector2(x + 16, mid), Palette.TEXT_MUTED, 2.0, true)
		row.draw_circle(Vector2(x + 20, mid), 4.0, Palette.TEXT_MUTED, true, -1.0, true))
	# The name gets the whole width (up to two lines); deadline, state and "Vence pronto"
	# go on the line below, so a long state never cuts the name.
	var texts := VBoxContainer.new()
	texts.name = "Texts"
	texts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texts.offset_left = 74
	texts.offset_right = -16
	texts.offset_top = PROJECT_ROW_PAD
	texts.offset_bottom = -PROJECT_ROW_PAD
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var summary := _label(project["summary"], UiTokens.CAPTION, _t["text"], true)
	summary.name = "Summary"
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.max_lines_visible = 2
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # only past two lines
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(summary)
	var meta := HFlowContainer.new()   # wraps instead of overlapping on a narrow phone
	meta.name = "Meta"
	meta.add_theme_constant_override(&"h_separation", UiTokens.SPACE_2)
	meta.add_theme_constant_override(&"v_separation", UiTokens.SPACE_1)
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(meta)
	var deadline := _label(ContractCard.date_text(project["state"], project["deadline"]), UiTokens.CAPTION, _t["muted"], false)
	deadline.name = "Deadline"
	deadline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta.add_child(deadline)
	var state: StringName = project["state"]
	var chip := PanelContainer.new()
	chip.name = "State"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override(&"panel", _box(ContractCard.STATE_COLORS.get(state, ContractCard.FINISHED_COLOR), UiTokens.BORDER_THIN, Palette.PANEL_BORDER, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2))
	chip.add_child(_label(ContractCard.STATE_TEXT.get(state, String(state)), UiTokens.CAPTION, Palette.TEXT, true))
	meta.add_child(chip)
	if project.get("near", false):   # told by the text, not by a color
		var near := _label("Vence pronto", UiTokens.CAPTION, Palette.TEXT, true)
		near.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meta.add_child(near)
	# A Button does not grow with its children: follow the texts' height.
	var fit := func() -> void:
		row.custom_minimum_size.y = maxf(PROJECT_ROW_MIN_H, texts.get_combined_minimum_size().y + PROJECT_ROW_PAD * 2)
	texts.minimum_size_changed.connect(fit)
	fit.call()
	return row


## A nested project opens the contracts view on its card (#135) when this app hosts it;
## otherwise the client's chat.
func _open_project(project_id: StringName, client: String) -> void:
	if _contracts_view == null:
		open_conversation(client)
		return
	open_contracts()
	_contracts_view.show_card(ContractCard.CONTRACT, project_id)


## Redactar: the clients the domain listed (OQ-08 contacts, who always worked with you
## before), with the relationship in text and "Enviar" (a placeholder offer of services;
## the domain decides the answer). The same client is also reached from its chat.
func _build_compose() -> void:
	_list.add_child(_note("Escríbele a un cliente y ofrécele tus servicios. Él decide si le interesa."))
	var clients: Array = get_compose_clients()
	if clients.is_empty():
		var empty := _label("No tienes a quién escribirle. Todavía.", UiTokens.BODY, _t["muted"], false)
		empty.name = "ComposeEmpty"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(empty)
	for client in clients:
		_list.add_child(_compose_row(client))


## Clients listed in Redactar: every client the domain listed (GDD-D8 supersedes the
## comment of 2/12 that left out clients with a conversation: a contact always has one).
func get_compose_clients() -> Array:
	return _clients.duplicate()


func _compose_row(client: Dictionary) -> PanelContainer:
	var client_id: StringName = client["id"]
	var pending: bool = client["pending"]
	var row := PanelContainer.new()
	row.name = "Compose_%s" % client_id
	_compose_rows[client_id] = row
	row.set_meta(&"anim_key", "compose:%s" % client_id)
	var style := StyleBoxFlat.new()
	style.bg_color = _t["row"]
	style.border_width_bottom = 2
	style.border_color = _t["row_border"]
	style.content_margin_left = UiTokens.SPACE_4
	style.content_margin_right = UiTokens.SPACE_4
	style.content_margin_top = UiTokens.SPACE_3
	style.content_margin_bottom = UiTokens.SPACE_3
	row.add_theme_stylebox_override(&"panel", style)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	row.add_child(hbox)
	hbox.add_child(_avatar(client["name"], 52))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	hbox.add_child(texts)
	var name_label := _label(client["name"], UiTokens.BODY, _t["text"], true)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name_label)
	var status := _label(client["status_text"], UiTokens.CAPTION, _t["muted"], false)
	status.name = "Status"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(status)
	var send := _pill_button("Send", "Enviar")   # no waiting text (comment of 2/12)
	send.tooltip_text = "Enviar una oferta de servicios a %s" % client["name"]
	send.disabled = pending
	send.pressed.connect(_request_outreach.bind(client_id, true))
	hbox.add_child(send)
	return row


## Solicitudes de mensajes: clients who wrote first asking for a project.
func _build_requests() -> void:
	_list.add_child(_note("Clientes que te escriben primero pidiendo un proyecto. Ya no ruegas."))
	var conversations: Array[Dictionary] = _section_conversations(&"requests")
	if conversations.is_empty():
		var empty := _label("Nadie te ha escrito primero. Todavía.", UiTokens.BODY, _t["muted"], false)
		empty.name = "RequestsEmpty"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(empty)
	for conversation in conversations:
		_list.add_child(_conversation_row(conversation))


## A muted explanatory line at the top of a Mensajes list.
func _note(text: String) -> MarginContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_4)
	margin.add_theme_constant_override(&"margin_top", UiTokens.SPACE_3)
	margin.add_theme_constant_override(&"margin_bottom", UiTokens.SPACE_3)
	var label := _label(text, UiTokens.CAPTION, _t["sub"], false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	margin.add_child(label)
	return margin


func _build_chat() -> void:
	var items: Array[Dictionary] = []
	for item in _items():
		if item["sender"] == _open_sender:
			items.append(item)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seq"] < b["seq"])
	var first_bubble: bool = true
	var shown_day: int = -1
	for item in items:
		if item["day"] >= 0 and item["day"] != shown_day:   # one separator per game day
			shown_day = item["day"]
			_chat.add_child(_day_pill(shown_day))
		if item["kind"] == &"offer":
			_chat.add_child(_offer_card(item["data"]))
			first_bubble = true
		elif item["kind"] == &"change":
			_chat.add_child(_change_card(item["data"]))
			first_bubble = true
		elif mode == &"crews":
			_chat.add_child(_post(item["data"]))
		elif item["data"].get("from_player", false):
			_chat.add_child(_out_bubble(item["data"]))
			first_bubble = true
		else:
			_chat.add_child(_bubble(item["data"], first_bubble))
			first_bubble = false
	# Mensajes shows no waiting state: the answer simply arrives later (comment of 2/12).


## Separator between the days of a thread.
func _day_pill(day: int) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = "DayPill%d" % day
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override(&"panel", _box(Color(0, 0, 0, 0.06) if mode == &"crews" else Color(1, 1, 1, 0.12), 0, Palette.OUTLINE, UiTokens.RADIUS_M, UiTokens.SPACE_1, UiTokens.SPACE_4))
	pill.add_child(_label(day_label(day), UiTokens.CAPTION, _t["muted"], true))
	return pill


## "Día 3" for a game day; empty when the day is unknown (nothing is made up).
static func day_label(day: int) -> String:
	return "Día %d" % day if day >= 0 else ""


func _message_day_text(message: Dictionary) -> String:
	return day_label(int(message.get("day", -1)))


## Crews: a message as a corporate post (author, text, "+1", "Visto por n").
func _post(message: Dictionary) -> PanelContainer:
	var post := PanelContainer.new()
	post.name = "Line_%s" % message["id"]
	post.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	post.set_meta(&"anim_key", "post:%s" % message["id"])
	var mine: bool = message.get("from_player", false)
	var style := _box(Color(0.93, 0.93, 1.0) if mine else Color(1, 1, 1), UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_4)
	style.border_width_left = 7
	style.border_color = CREWS if mine else Palette.OUTLINE
	post.add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	post.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	box.add_child(top)
	var author: String = "Tú" if mine else str(message.get("author", message["sender"]))
	top.add_child(_avatar(author, 36, not mine))
	var who := _label(author, UiTokens.CAPTION, CREWS if mine else _t["text"], true)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(who)
	top.add_child(_label(_message_day_text(message), UiTokens.CAPTION, _t["muted"], false))
	var text := _label(message["body"], UiTokens.BODY, _t["text"], false)
	text.name = "Bubble_%s" % message["id"]
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var reactions := HBoxContainer.new()
	reactions.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	box.add_child(reactions)
	_add_reactions(reactions, message["id"], 3 if not mine else 2, true)
	reactions.add_child(_label(("Visto por %d" % (5 + absi(String(message["sender"]).hash()) % 30)) if not mine else "Enviado", UiTokens.CAPTION, _t["muted"], false))
	return post


## Chateo: the player's own reply, right-aligned, light green, tail on the right,
## with the client's automatic emote reaction under it.
func _out_bubble(message: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.name = "Line_%s" % message["id"]
	line.add_theme_constant_override(&"separation", 0)
	line.set_meta(&"anim_key", "bubble:%s" % message["id"])
	var left_gap := Control.new()
	left_gap.custom_minimum_size = Vector2(56, 0)
	line.add_child(left_gap)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	line.add_child(stack)
	var bubble := _chat_bubble(message, OUT_BUBBLE, Palette.TEXT, _message_day_text(message), Palette.TEXT_MUTED, true, true)
	stack.add_child(bubble)
	var reactions := HBoxContainer.new()
	reactions.alignment = BoxContainer.ALIGNMENT_END
	stack.add_child(reactions)
	_add_reactions(reactions, message["id"], 1, false)
	var right_gap := Control.new()   # room for the tail
	right_gap.custom_minimum_size = Vector2(14, 0)
	line.add_child(right_gap)
	return line


## Chateo: a client bubble; the first one of a group has the tail.
func _bubble(message: Dictionary, first: bool) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.name = "Line_%s" % message["id"]
	line.add_theme_constant_override(&"separation", 0)
	line.set_meta(&"anim_key", "bubble:%s" % message["id"])
	var left_gap := Control.new()   # room for the tail
	left_gap.custom_minimum_size = Vector2(14, 0)
	line.add_child(left_gap)
	line.add_child(_chat_bubble(message, IN_BUBBLE, Palette.TEXT, _message_day_text(message), Palette.TEXT_MUTED, first, false))
	var right_gap := Control.new()   # incoming bubbles never reach the right edge
	right_gap.custom_minimum_size = Vector2(56, 0)
	line.add_child(right_gap)
	return line


## One bubble. The tail is drawn on the bubble itself (over its border), so the
## bubble and its tail read as a single shape with no seam.
func _chat_bubble(message: Dictionary, fill: Color, ink: Color, time_text: String, time_color: Color, tail: bool, right: bool) -> PanelContainer:
	var bubble := PanelContainer.new()
	bubble.name = "Bubble_%s" % message["id"]
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := _box(fill, 0, fill, UiTokens.RADIUS_L, UiTokens.SPACE_3, UiTokens.SPACE_4)   # no dark outline (shared palette of 2/12)
	if tail:
		if right:
			style.corner_radius_top_right = 0
		else:
			style.corner_radius_top_left = 0
	bubble.add_theme_stylebox_override(&"panel", style)
	if tail:
		bubble.draw.connect(func() -> void:
			var w: float = bubble.size.x
			var tip: Vector2 = Vector2(w + 13.0, 1.5) if right else Vector2(-13.0, 1.5)
			var base: Vector2 = Vector2(w - 8.0, 1.5) if right else Vector2(8.0, 1.5)
			var low: Vector2 = Vector2(w - 1.5, 17.0) if right else Vector2(1.5, 17.0)
			_smooth_polygon(bubble, PackedVector2Array([tip, base, low + Vector2(-2.0 if right else 2.0, 0)]), fill))
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 0)
	bubble.add_child(box)
	var text := _label(message["body"], UiTokens.BODY, ink, false)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	if message.has("delivery_note"):   # #189: what the answer is about (NPC-005)
		box.add_child(_delivery_note(message))
	var time := _label(time_text, UiTokens.CAPTION, time_color, false)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(time)
	return bubble


## The facts of a delivery under the client's answer: project, lateness and quality,
## as the domain sent them (#189). Text, not only color.
func _delivery_note(message: Dictionary) -> PanelContainer:
	var delivery: Dictionary = message.get("delivery", {})
	var bad: bool = not String(delivery.get("late", "")).is_empty() or delivery.get("low_quality", false)
	var note := PanelContainer.new()
	note.name = "DeliveryNote"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Told by its text (shared palette of 2/12): a quiet panel inside the bubble.
	var style := _box(Color(1, 1, 1, 0.06), UiTokens.BORDER_THIN, Palette.TEXT_MUTED if bad else Palette.PANEL_BORDER, UiTokens.RADIUS_M, UiTokens.SPACE_2, UiTokens.SPACE_3)
	note.add_theme_stylebox_override(&"panel", style)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(lines)
	var first: bool = true
	for line in message["delivery_note"]:
		var label := _label(line, UiTokens.CAPTION, Palette.TEXT, not first)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(label)
		first = false
	return note


# --- Automatic emote reactions (decorative satire) -------------------------------

const EMOTES: Array[StringName] = [&"laugh", &"heart", &"thumbs", &"wow", &"fire"]


## Adds [param kinds] emote pills to [param row], picked from the message id so the
## same message always gets the same reactions. With [param counts] each pill shows
## how many people reacted (Crews); otherwise just the emote (a client, Chateo).
## They pop in a moment after the message appears (only the first time).
func _add_reactions(row: HBoxContainer, message_id: StringName, kinds: int, counts: bool) -> void:
	row.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	var seed_value: int = absi(String(message_id).hash())
	var key: String = "react:%s" % message_id
	var animate: bool = not reduce_motion and not _seen.has(key) and is_inside_tree()
	_seen[key] = true
	for i in kinds:
		var kind: StringName = EMOTES[(seed_value + i * 2) % EMOTES.size()]
		var pill := PanelContainer.new()
		pill.name = "Reaction%d" % i
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var light: bool = mode == &"crews"
		pill.add_theme_stylebox_override(&"panel", _box(Color(0.93, 0.93, 1.0) if light else Color(1, 1, 1, 0.08), 2 if light else 0,
			CREWS if light else Palette.PANEL_BORDER, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2))
		var inner := HBoxContainer.new()
		inner.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(inner)
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(19, 19)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.draw.connect(_draw_emote.bind(icon, kind))
		inner.add_child(icon)
		if counts:
			inner.add_child(_label(str(1 + (seed_value >> (i * 3)) % 9), UiTokens.CAPTION, CREWS, true))
		row.add_child(pill)
		if animate:
			pill.modulate.a = 0.0
			pill.scale = Vector2(0.4, 0.4)
			pill.resized.connect(func() -> void: pill.pivot_offset = pill.size * 0.5, CONNECT_ONE_SHOT)
			var tween := create_tween()
			tween.tween_interval(0.5 + i * 0.15)
			tween.set_parallel(true)
			tween.tween_property(pill, "modulate:a", 1.0, 0.15)
			tween.tween_property(pill, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Small drawn emotes (no emoji font needed): laugh, heart, thumbs, wow, fire.
func _draw_emote(icon: Control, kind: StringName) -> void:
	var c: Vector2 = icon.size * 0.5
	var r: float = icon.size.y * 0.42   # leaves room for the outline inside the pill
	var face := Color(1.0, 0.8, 0.2)
	match kind:
		&"laugh", &"wow":
			icon.draw_circle(c, r + 1.0, Palette.OUTLINE, true, -1.0, true)
			icon.draw_circle(c, r - 0.5, face, true, -1.0, true)
			if kind == &"laugh":
				icon.draw_arc(c + Vector2(-r * 0.38, -r * 0.2), r * 0.18, PI, TAU, 8, Palette.OUTLINE, 1.6, true)
				icon.draw_arc(c + Vector2(r * 0.38, -r * 0.2), r * 0.18, PI, TAU, 8, Palette.OUTLINE, 1.6, true)
				_smooth_polygon(icon, PackedVector2Array([c + Vector2(-r * 0.5, r * 0.12), c + Vector2(r * 0.5, r * 0.12), c + Vector2(0, r * 0.62)]), Color(0.55, 0.15, 0.15))
				icon.draw_circle(c + Vector2(-r * 0.85, 0), r * 0.16, Color(0.4, 0.75, 1.0), true, -1.0, true)   # tear
			else:
				icon.draw_circle(c + Vector2(-r * 0.35, -r * 0.2), r * 0.13, Palette.OUTLINE, true, -1.0, true)
				icon.draw_circle(c + Vector2(r * 0.35, -r * 0.2), r * 0.13, Palette.OUTLINE, true, -1.0, true)
				icon.draw_circle(c + Vector2(0, r * 0.38), r * 0.22, Palette.OUTLINE, true, -1.0, true)
		&"heart":
			var hc := Color(0.94, 0.23, 0.33)
			icon.draw_circle(c + Vector2(-r * 0.42, -r * 0.2), r * 0.48, hc, true, -1.0, true)
			icon.draw_circle(c + Vector2(r * 0.42, -r * 0.2), r * 0.48, hc, true, -1.0, true)
			_smooth_polygon(icon, PackedVector2Array([c + Vector2(-r * 0.88, 0), c + Vector2(r * 0.88, 0), c + Vector2(0, r * 0.95)]), hc)
			icon.draw_circle(c + Vector2(-r * 0.5, -r * 0.35), r * 0.14, Color(1, 1, 1, 0.7), true, -1.0, true)
		&"thumbs":
			var k: float = icon.size.y / 18.0
			var hand := PackedVector2Array([Vector2(6, 8), Vector2(9, 2), Vector2(11, 1), Vector2(12, 3), Vector2(11, 7), Vector2(16, 7),
				Vector2(17, 9), Vector2(15, 17), Vector2(6, 17)])
			for i in hand.size():
				hand[i] *= k
			icon.draw_rect(Rect2(Vector2(1, 8) * k, Vector2(4, 9) * k), Color(0.36, 0.37, 0.78))
			_smooth_polygon(icon, hand, face)
			var closed := PackedVector2Array(hand)
			closed.append(hand[0])
			icon.draw_polyline(closed, Palette.OUTLINE, 1.4, true)
		&"fire":
			var outer := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.55, -r * 0.2), c + Vector2(r * 0.8, r * 0.4), c + Vector2(r * 0.5, r * 0.95),
				c + Vector2(-r * 0.5, r * 0.95), c + Vector2(-r * 0.8, r * 0.4), c + Vector2(-r * 0.4, -r * 0.1)])
			_smooth_polygon(icon, outer, Color(1.0, 0.45, 0.12))
			_smooth_polygon(icon, PackedVector2Array([c + Vector2(0, -r * 0.2), c + Vector2(r * 0.4, r * 0.5), c + Vector2(0, r * 0.9), c + Vector2(-r * 0.4, r * 0.5)]), Color(1.0, 0.85, 0.25))


func _conversation_row(conversation: Dictionary) -> Button:
	var sender: String = conversation["sender"]
	var unread: int = conversation["unread"]
	var crews: bool = mode == &"crews"
	var row := Button.new()
	row.name = "Chat%d" % _rows.size()
	row.set_meta(&"focus_key", "Chat_%s" % sender)   # the index shifts when the order changes
	_rows[sender] = row
	row.set_meta(&"anim_key", "chat:%s:%d:%d" % [sender, conversation["count"], conversation["offers"]])
	row.custom_minimum_size = Vector2(0, 84 if crews else 92)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	row.focus_mode = Control.FOCUS_ALL
	row.tooltip_text = sender
	for state in [&"normal", &"hover", &"pressed"]:
		var style: StyleBoxFlat
		if crews:   # outlined white cards, violet stripe when unread
			style = _box(_t["row_unread"] if unread > 0 else _t["row"], UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, 0, 0)
			if state != &"normal":
				style.bg_color = Color(0.9, 0.9, 1.0) if state == &"hover" else Color(0.85, 0.85, 0.98)
			if unread > 0:
				style.border_width_left = 8
				style.border_color = Palette.OUTLINE
		else:   # flat rows with a divider line
			style = StyleBoxFlat.new()
			style.bg_color = _t["row_unread"] if unread > 0 else _t["row"]
			if state != &"normal":
				style.bg_color = Color(1, 1, 1, 0.08 if state == &"hover" else 0.12)
			style.border_width_bottom = 2
			style.border_color = _t["row_border"]
		row.add_theme_stylebox_override(state, style)
	row.add_theme_stylebox_override(&"focus", FocusRing.inside(row.get_theme_stylebox(&"normal") as StyleBoxFlat) if crews else _focus_box(0))
	row.pressed.connect(open_conversation.bind(sender))
	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.offset_left = 14 if crews else 16
	hbox.offset_right = -12 if crews else -16
	hbox.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	hbox.add_child(_avatar(sender, 52 if crews else 58, crews))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	var name_label := _label(sender, 22 if crews else 23, _t["text"], unread > 0 or not crews)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name_label)
	var preview_text: String = conversation["last_body"]
	if crews and unread > 0:
		preview_text = "@Tú " + preview_text   # everyone mentions you
	var preview := _label(preview_text, UiTokens.CAPTION, _t["text"] if unread > 0 else _t["muted"], false)
	preview.name = "Preview"
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(preview)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override(&"separation", UiTokens.SPACE_1)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(side)
	if not crews and conversation.get("last_day", -1) >= 0:   # no known day, no time label
		var time := _label(day_label(conversation["last_day"]), UiTokens.CAPTION, Palette.BUTTON if unread > 0 else _t["muted"], unread > 0)
		time.name = "Time"
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		side.add_child(time)
	var marks := HBoxContainer.new()
	marks.alignment = BoxContainer.ALIGNMENT_END
	marks.add_theme_constant_override(&"separation", UiTokens.SPACE_2)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(marks)
	if conversation["offers"] > 0 and unread == 0:   # hidden while unread (comment of 2/12)
		var tag := PanelContainer.new()
		tag.name = "OfferTag"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_stylebox_override(&"panel", _box(Color(1, 1, 1, 0.08), UiTokens.BORDER_THIN, Palette.TEXT_MUTED, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2))
		tag.add_child(_label("Oferta", UiTokens.CAPTION, Palette.TEXT_MUTED, true))
		marks.add_child(tag)
	if conversation.get("changes", 0) > 0:
		var change_tag := PanelContainer.new()
		change_tag.name = "ChangeTag"
		change_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		change_tag.add_theme_stylebox_override(&"panel", _box(Color(1, 1, 1, 0.08) if not crews else Palette.PANEL_BORDER, UiTokens.BORDER_THIN, Palette.TEXT_MUTED, UiTokens.RADIUS_S, UiTokens.SPACE_1, UiTokens.SPACE_2))
		change_tag.add_child(_label("Cambio", UiTokens.CAPTION, Palette.TEXT_MUTED if not crews else Palette.TEXT, true))
		marks.add_child(change_tag)
	if unread > 0:
		var badge := PanelContainer.new()
		badge.name = "Badge"
		badge.custom_minimum_size = Vector2(32, 32)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override(&"panel", _box(_t["badge"], 3 if crews else 0, Palette.OUTLINE, UiTokens.RADIUS_L, 0, UiTokens.SPACE_2))
		var count := _label(str(unread), UiTokens.CAPTION, _t["badge_text"], true)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_child(count)
		marks.add_child(badge)
	return row


## Change request card inside the client's conversation (Crews, #189).
func _change_card(change: Dictionary) -> PanelContainer:
	var card := ChangeRequestCard.new()
	card.show_entry(change)
	card.name = "Change_%s" % change["id"]
	card.set_meta(&"anim_key", "change:%s" % change["id"])
	card.accept_pressed.connect(_on_change_pressed.bind(&"accept"))
	card.negotiate_pressed.connect(_on_change_pressed.bind(&"negotiate"))
	card.reject_pressed.connect(_on_change_pressed.bind(&"reject"))
	return card


func _on_change_pressed(request_id: StringName, action: StringName) -> void:
	for change in _changes:
		if change["id"] == request_id:
			if change["state"] != &"pending" or change["pending"] != &"":
				return
			change["pending"] = action
	_rebuild()
	change_request_requested.emit(request_id, action)


## Pinned line on top of the chats with the aggregated reputation (#189, GDD p. 13:
## "indicador informativo"). Data only: it is not a button.
func _reputation_row() -> PanelContainer:
	var row := PanelContainer.new()
	row.name = "ReputationRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override(&"panel", _box(Color(1, 1, 1), UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, UiTokens.SPACE_2, UiTokens.SPACE_4))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override(&"separation", UiTokens.SPACE_3)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hbox)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(36, 36)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(_draw_star_icon.bind(icon))
	hbox.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(texts)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(top)
	var title := _label("Reputación general", UiTokens.BODY, _t["text"], true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(title)
	var value := _label(get_reputation_text(), UiTokens.BODY, CREWS, true)
	value.name = "ReputationValue"
	top.add_child(value)
	var note := _label("Solo informativa: cada cliente decide por su relación contigo.", UiTokens.CAPTION, _t["muted"], false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(note)
	return row


## A five-pointed star.
func _draw_star_icon(icon: Control) -> void:
	var c: Vector2 = icon.size * 0.5
	var points := PackedVector2Array()
	for i in 10:
		var r: float = 16.0 if i % 2 == 0 else 7.0
		var a: float = -PI * 0.5 + i * PI / 5.0
		points.append(c + Vector2(cos(a), sin(a)) * r)
	_smooth_polygon(icon, points, Palette.BRAND_YELLOW)
	var closed := PackedVector2Array(points)
	closed.append(points[0])
	icon.draw_polyline(closed, Palette.OUTLINE, 2.5, true)


## Offer card shown inside the client's conversation (Chateo).
func _offer_card(offer: Dictionary) -> PanelContainer:
	var card := ContractCard.new()
	card.quiet_pending = true   # disabled while it waits, no "Enviando…" (comment of 2/12)
	card.show_entry(ContractCard.OFFER, offer)
	card.name = "Offer_%s" % offer["id"]
	card.set_meta(&"anim_key", "offer:%s" % offer["id"])
	card.accept_pressed.connect(_on_offer_pressed.bind(true))
	card.reject_pressed.connect(_on_offer_pressed.bind(false))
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
	label.add_theme_font_size_override(&"font_size", FontSizes.bold(font_size) if bold else font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	return label


## Round avatar with the initial; [param presence] adds the Crews status dot.
func _avatar(sender: String, diameter: int, presence: bool = false) -> PanelContainer:
	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = Vector2(diameter, diameter)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mode == &"chateo":   # one muted plate for every client (shared palette of 2/12)
		avatar.add_theme_stylebox_override(&"panel", _box(Palette.PANEL_BORDER, 0, Palette.PANEL_BORDER, diameter >> 1, 0, 0))
	else:
		var color: Color = AVATAR_COLORS[absi(sender.hash()) % AVATAR_COLORS.size()]
		avatar.add_theme_stylebox_override(&"panel", _box(color, UiTokens.BORDER, Palette.OUTLINE, diameter >> 1, 0, 0))
	var letter := _label(sender.left(1).to_upper(), int(diameter * 0.46), Palette.TEXT, true)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar.add_child(letter)
	if presence:
		var dot_color: Color = _presence(sender)[1]
		avatar.draw.connect(func() -> void:
			var at := Vector2(diameter - 7.0, diameter - 7.0)
			avatar.draw_circle(at, 9.0, Palette.OUTLINE, true, -1.0, true)
			avatar.draw_circle(at, 6.5, dot_color, true, -1.0, true))
	return avatar


func _draw_back_chevron() -> void:
	var c: Vector2 = _back.size * 0.5 + Vector2(-2, 0)
	var ink: Color = Palette.OUTLINE if mode == &"crews" else Palette.TEXT
	_back.draw_polyline(PackedVector2Array([c + Vector2(6, -11), c + Vector2(-6, 0), c + Vector2(6, 11)]), ink, 5.0, true)


## App logo on the list; the contact's face inside a conversation.
func _draw_header_logo() -> void:
	var c: Vector2 = _logo.size * 0.5
	if not _open_sender.is_empty():
		if mode == &"chateo":
			_logo.draw_circle(c, c.x, Palette.PANEL_BORDER, true, -1.0, true)
		else:
			var color: Color = AVATAR_COLORS[absi(_open_sender.hash()) % AVATAR_COLORS.size()]
			_logo.draw_circle(c, c.x, Palette.OUTLINE, true, -1.0, true)
			_logo.draw_circle(c, c.x - UiTokens.BORDER - 1, color, true, -1.0, true)
		var font: Font = get_theme_font(&"font", &"BoldLabel")
		var letter: String = _open_sender.left(1).to_upper()
		var w: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_logo.draw_string(font, c + Vector2(-w * 0.5, 8), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		if mode == &"crews":
			_logo.draw_circle(c + Vector2(17, 17), 8.0, Palette.OUTLINE, true, -1.0, true)
			_logo.draw_circle(c + Vector2(17, 17), 5.5, _presence(_open_sender)[1], true, -1.0, true)
		return
	_logo.draw_style_box(_box(_accent(), UiTokens.BORDER, Palette.OUTLINE, UiTokens.RADIUS_L, 0, 0), Rect2(Vector2(2, 2), _logo.size - Vector2(4, 4)))
	if mode == &"chateo":   # speech bubble with three dots
		_logo.draw_style_box(_box(Color.WHITE, 0, Color.WHITE, UiTokens.RADIUS_M, 0, 0), Rect2(c - Vector2(15, 11), Vector2(30, 20)))
		_smooth_polygon(_logo, PackedVector2Array([c + Vector2(-8, 8), c + Vector2(-2, 8), c + Vector2(-10, 15)]), Color.WHITE)
		for k in 3:
			_logo.draw_circle(c + Vector2(-7 + k * 7, -1), 2.4, CHATEO, true, -1.0, true)
	else:
		_logo.draw_arc(c, 10.0, PI * 0.3, PI * 1.7, 24, Color.WHITE, 5.0, true)
		_logo.draw_circle(c + Vector2(14, -14), 7.0, Color.WHITE, true, -1.0, true)   # "Do not disturb", the icon's satire
		_logo.draw_circle(c + Vector2(14, -14), 5.0, Palette.STRESS_CRITICAL, true, -1.0, true)


## Chateo's chat wallpaper: faint doodles (bubbles, dots, little code brackets).
func _draw_wallpaper() -> void:
	var ink := Color(1, 1, 1, 0.05)
	var font: Font = get_theme_font(&"font", &"BoldLabel")
	var y: float = 20.0
	var row: int = 0
	while y < _wallpaper.size.y:
		var x: float = 18.0 + (row % 2) * 40.0
		var k: int = row
		while x < _wallpaper.size.x:
			match k % 3:
				0:
					_wallpaper.draw_arc(Vector2(x, y), 12.0, 0, TAU, 16, ink, 3.0, true)
				1:
					_wallpaper.draw_string(font, Vector2(x - 10, y + 8), "{ }", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
				2:
					_wallpaper.draw_rect(Rect2(x - 12, y - 8, 24, 16), ink, false, 3.0)
			x += 80.0
			k += 1
		y += 70.0
		row += 1


## Empty inbox: the app plate asleep with floating Zs.
func _draw_empty_art(art: Control) -> void:
	var c := Vector2(art.size.x * 0.5, 90)
	art.draw_style_box(_box(_accent(), 5, Palette.OUTLINE, 30, 0, 0), Rect2(c - Vector2(56, 56), Vector2(112, 112)))
	art.draw_arc(c + Vector2(0, 4), 26.0, PI * 0.3, PI * 1.7, 32, Color(1, 1, 1, 0.9), 11.0, true)
	var font: Font = get_theme_font(&"font", &"BoldLabel")
	for i in 3:
		var size_px: int = 22 + i * 8
		var at := c + Vector2(58 + i * 16, -30 - i * 20)
		art.draw_string_outline(font, at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Palette.OUTLINE)
		art.draw_string(font, at, "Z", HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, _accent().lightened(0.35))


## Fades in items that were not on screen before, staggered.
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


func _box(bg: Color, border: int, border_color: Color, radius: int = 16, pad_v: int = 8, pad_h: int = -1) -> StyleBoxFlat:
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


## Focus of Mensajes: a thin light border, no yellow, no glow, same size.
func _focus_box(radius: int, pad_v: int = 0, pad_h: int = 0) -> StyleBoxFlat:
	return _box(Color(0, 0, 0, 0), FOCUS_BORDER, Palette.TEXT_MUTED, radius, pad_v, pad_h)


func _one_line(text: String) -> String:
	return text.replace("\n", " ")


func _focus_later(control: Variant) -> void:
	if is_instance_valid(control) and control is Control and control.is_visible_in_tree():
		(control as Control).grab_focus()


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


## Polygon with a soft edge: Godot does not antialias filled polygons, so a 1.2 px
## antialiased outline of the same color hides the jagged pixels.
static func _smooth_polygon(target: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	target.draw_colored_polygon(points, color)
	var closed := PackedVector2Array(points)
	closed.append(points[0])
	target.draw_polyline(closed, color, 1.2, true)
