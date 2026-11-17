extends Node
## Simulated phone state for playgrounds and tests. It imitates what R1 would send
## to the phone (docs/contracts/presentation_phone.md, #12) and echoes the intents
## back as if the domain had accepted them. It holds NO domain rules: no stress or
## dopamine, no contract logic. Discard it when R2's real state exists.

## Emitted for every intent received, for on-screen logs.
signal intent_received(description: String)

## Messages replayed on bind: [sender, body] pairs. # Placeholder texts, not content.
@export var seed_messages: Array[PackedStringArray] = [
	PackedStringArray(["ACME Recobros", "¿Tienes un minuto? Es urgente (no lo es)."]),
	PackedStringArray(["Cliente S.A.", "Necesito una app como Uber pero para paseadores de gatos."]),
]
@export var status_time: String = "09:41"

var muted: bool = false
var profile_sent: bool = false
var _phone: Node = null
var _next_id: int = 1


## Replays the stub state into [param phone] and connects its intents.
func bind_phone(phone: Node) -> void:
	_phone = phone
	phone.set_status_time(status_time)
	phone.set_muted(muted)
	for pair in seed_messages:
		push_message(pair[0], pair[1])
	phone.mute_requested.connect(_on_mute_requested)
	phone.crews_message_opened.connect(_on_message_opened)
	phone.phone_close_requested.connect(func() -> void: intent_received.emit("phone_close_requested()"))
	phone.scrolltok_stop_requested.connect(func() -> void: intent_received.emit("scrolltok_stop_requested()"))
	phone.set_linkedout_profile_sent(profile_sent)
	phone.linkedout_profile_submitted.connect(_on_profile_submitted)


## Sends a new unread Crews message, like R1 forwarding one from R2.
func push_message(sender: String, body: String) -> StringName:
	var message_id := StringName("m%d" % _next_id)
	_next_id += 1
	_phone.add_crews_message(message_id, sender, body, true)
	return message_id


## Changes the muted state from the "domain" side.
func set_muted(value: bool) -> void:
	muted = value
	_phone.set_muted(muted)


func _on_mute_requested(value: bool) -> void:
	intent_received.emit("mute_requested(%s)" % value)
	set_muted(value)  # The stub accepts every request.


func _on_profile_submitted() -> void:
	intent_received.emit("linkedout_profile_submitted()")
	profile_sent = true  # The stub accepts it; there is no reward (GCD).
	_phone.set_linkedout_profile_sent(true)


func _on_message_opened(message_id: StringName) -> void:
	intent_received.emit("crews_message_opened(&\"%s\")" % message_id)
	_phone.set_crews_message_read(message_id, true)
