extends Node
## Simulated phone state for playgrounds and tests. It imitates what R1 would send
## to the phone (docs/contracts/presentation_phone.md, #12; Chateo change in #106)
## and echoes the intents back as if the domain had accepted them. It holds NO
## domain rules: no stress or dopamine, no contract logic. Discard it when R2's
## real state exists.

## Emitted for every intent received, for on-screen logs.
signal intent_received(description: String)

## Crews: messages from the player's own team (satire). [sender, body] pairs.
## Placeholder texts, not content.
@export var seed_messages: Array[PackedStringArray] = [
	PackedStringArray(["Tu jefe", "¿Tienes 5 minutos? Es una reunión de 2 horas para planear la reunión."]),
	PackedStringArray(["Laura de QA", "Recordatorio amistoso: llena el timesheet. (Recordatorio 14 de 14)"]),
]
## Chateo: client messages. [client, body] pairs. Placeholder texts.
@export var seed_chat_messages: Array[PackedStringArray] = [
	PackedStringArray(["Cliente S.A.", "Necesito una app como Uber pero para paseadores de gatos."]),
	PackedStringArray(["Panadería La Miga", "¡Hola! Te escribo por lo de la página web."]),
]
## Offers replayed on bind, shown in the client's Chateo conversation:
## [client, summary, payment, deadline]. Placeholder values, not balance.
@export var seed_offers: Array[PackedStringArray] = [
	PackedStringArray(["Panadería La Miga", "Una landing page con carrito para vender pan de bono.", "1200", "Hoy, 18:00"]),
]
## Five placeholder song titles (GCD: Stopify has five songs). Not R5 content.
@export var stopify_tracks: PackedStringArray = [
	"Relleno 1 - Lo-fi para deadlines",
	"Relleno 2 - Merge conflict (acústico)",
	"Relleno 3 - Café frío",
	"Relleno 4 - 404 corazón no encontrado",
	"Relleno 5 - Deploy un viernes",
]
## Placeholder reply options (R5 writes the real ones; R2 decides when and what
## they do). The stub gives them to the first team and the first client message.
@export var crews_reply_options: PackedStringArray = ["Claro, ahí estaré.", "¿No podía ser un correo?", "*Finge que se le cayó el internet*"]
@export var chat_reply_options: PackedStringArray = ["¡Hola! Cuéntame más.", "Te escribo en un rato.", "Mi tarifa acaba de subir."]
@export var status_time: String = "09:41"
## Seconds before the stub "domain" answers an accept / reject (0 = at once), so the
## pending state of the card can be seen in the playground.
@export var answer_delay: float = 0.0

var muted: bool = false
var scrolltok_active: bool = false
var stopify_track: int = -1
var stopify_playing: bool = false
var profile_sent: bool = false
var _phone: Node = null
var _next_id: int = 1
var _next_chat: int = 1
var _next_offer: int = 1
var _next_reply: int = 1
var _offered: Dictionary = {}   # message id -> [conversation, options, is_chat]


## Replays the stub state into [param phone] and connects its intents.
func bind_phone(phone: Node) -> void:
	_phone = phone
	phone.set_status_time(status_time)
	phone.set_muted(muted)
	for i in seed_messages.size():
		var message_id: StringName = push_message(seed_messages[i][0], seed_messages[i][1])
		if i == 0:
			offer_replies(message_id, seed_messages[i][0], crews_reply_options, false)
	for i in seed_chat_messages.size():
		var chat_id: StringName = push_chat_message(seed_chat_messages[i][0], seed_chat_messages[i][1])
		if i == 0:
			offer_replies(chat_id, seed_chat_messages[i][0], chat_reply_options, true)
	for offer in seed_offers:
		push_offer(offer[0], offer[1], int(offer[2]), offer[3])
	phone.mute_requested.connect(_on_mute_requested)
	phone.crews_message_opened.connect(_on_message_opened)
	phone.chat_message_opened.connect(_on_chat_opened)
	phone.crews_reply_chosen.connect(_on_reply_chosen)
	phone.chat_reply_chosen.connect(_on_reply_chosen)
	phone.contract_accept_requested.connect(_on_offer_answered.bind(true))
	phone.contract_reject_requested.connect(_on_offer_answered.bind(false))
	phone.phone_close_requested.connect(func() -> void: intent_received.emit("phone_close_requested()"))
	phone.set_stopify_tracks(stopify_tracks)
	phone.set_stopify_state(stopify_track, stopify_playing)
	phone.set_scrolltok_active(scrolltok_active)
	phone.scrolltok_start_requested.connect(_on_scrolltok.bind(true))
	phone.scrolltok_stop_requested.connect(_on_scrolltok.bind(false))
	phone.stopify_play_requested.connect(_on_play)
	phone.stopify_pause_requested.connect(_on_pause)
	phone.set_linkedout_profile_sent(profile_sent)
	phone.linkedout_profile_submitted.connect(_on_profile_submitted)


## Sends a new unread Crews (team) message, like R1 forwarding one from R2.
func push_message(sender: String, body: String) -> StringName:
	var message_id := StringName("m%d" % _next_id)
	_next_id += 1
	_phone.add_crews_message(message_id, sender, body, true)
	return message_id


## Sends a new unread client message to Chateo.
func push_chat_message(client: String, body: String) -> StringName:
	var message_id := StringName("c%d" % _next_chat)
	_next_chat += 1
	_phone.add_chat_message(message_id, client, body, true)
	return message_id


## Sends a new contract offer (it appears in the client's Chateo conversation).
func push_offer(client: String, summary: String, payment: int, deadline: String) -> StringName:
	var offer_id := StringName("o%d" % _next_offer)
	_next_offer += 1
	_phone.show_contract_offer(offer_id, client, summary, payment, deadline)
	return offer_id


## Gives up to 3 reply options to a message, like R1 forwarding them from R2 / R5.
func offer_replies(message_id: StringName, conversation: String, options: PackedStringArray, is_chat: bool) -> void:
	_offered[message_id] = [conversation, options, is_chat]
	_phone.set_reply_options(message_id, options)


## Changes the muted state from the "domain" side.
func set_muted(value: bool) -> void:
	muted = value
	_phone.set_muted(muted)


func _on_mute_requested(value: bool) -> void:
	intent_received.emit("mute_requested(%s)" % value)
	set_muted(value)  # The stub accepts every request.


func _on_profile_submitted(display_name := "", headline := "") -> void:
	intent_received.emit("linkedout_profile_submitted(%s, %s)" % [display_name, headline])
	profile_sent = true  # The stub accepts it; there is no reward (GCD).
	_phone.set_linkedout_profile_sent(true)


func _on_message_opened(message_id: StringName) -> void:
	intent_received.emit("crews_message_opened(&\"%s\")" % message_id)
	_phone.set_crews_message_read(message_id, true)


func _on_chat_opened(message_id: StringName) -> void:
	intent_received.emit("chat_message_opened(&\"%s\")" % message_id)
	_phone.set_chat_message_read(message_id, true)


## Stops ScrollTok or the music from the "domain" side.
func set_scrolltok_active(value: bool) -> void:
	scrolltok_active = value
	_phone.set_scrolltok_active(value)


func set_stopify_state(track: int, playing: bool) -> void:
	stopify_track = track
	stopify_playing = playing
	_phone.set_stopify_state(track, playing)


func _on_scrolltok(start: bool) -> void:
	intent_received.emit("scrolltok_%s_requested()" % ("start" if start else "stop"))
	set_scrolltok_active(start)  # No effects: dopamine is R2's.


func _on_play(track_index: int) -> void:
	intent_received.emit("stopify_play_requested(%d)" % track_index)
	set_stopify_state(track_index, true)  # No audio: R1 plays it once R5 clears the licence.


func _on_pause() -> void:
	intent_received.emit("stopify_pause_requested()")
	set_stopify_state(stopify_track, false)


func _on_reply_chosen(message_id: StringName, option_index: int) -> void:
	var entry: Array = _offered.get(message_id, [])
	intent_received.emit("%s_reply_chosen(&\"%s\", %d)" % ["chat" if entry.size() > 0 and entry[2] else "crews", message_id, option_index])
	if entry.is_empty():
		return
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
	var reply_id := StringName("r%d" % _next_reply)
	_next_reply += 1
	var text: String = entry[1][option_index]
	if entry[2]:
		_phone.add_chat_message(reply_id, entry[0], text, false, true)
	else:
		_phone.add_crews_message(reply_id, entry[0], text, false, true)
	_phone.set_reply_options(message_id, PackedStringArray())   # the stub accepts it; no effects
	_offered.erase(message_id)


func _on_offer_answered(offer_id: StringName, accepted: bool) -> void:
	var verb: String = "accept" if accepted else "reject"
	intent_received.emit("contract_%s_requested(&\"%s\")" % [verb, offer_id])
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
	_phone.remove_contract_offer(offer_id)  # The stub accepts every answer; no rules.
