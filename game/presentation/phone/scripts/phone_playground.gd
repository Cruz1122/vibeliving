extends Control
## Playground for the phone: drives it through the phone state stub (contract #12)
## and logs every intent. Not used by phone.tscn.

const MAX_LOG_LINES := 10
const FAKE_SENDERS: PackedStringArray = ["Cliente S.A.", "ACME Recobros", "Tu jefe imaginario", "Reclutador"]
## [client, summary, payment, deadline]. Placeholder values, not balance.
const FAKE_OFFERS := [
	["Gimnasio Músculo Fino", "App para reservar máquinas que nadie usa.", 800, "Mañana, 12:00"],
	["Startup Disruptiva", "Un clon de red social, pero con blockchain y gatos.", 15000, "En 3 días"],
	["Tía Marta", "Una página para su tienda de arepas. Paga en arepas.", 0, "Cuando puedas"],
]
const FAKE_BODIES: PackedStringArray = [
	"¿Ya está la app? Te escribí hace 3 minutos.",
	"Cambio de alcance: ahora también es una red social.",
	"¿Puedes hacer que el botón sea más azul pero verde?",
	"Vi tu perfil de LinkedOut (mentira).",
]

var _log_lines: PackedStringArray = []
var _count: int = 0
var _offer_count: int = 0

@onready var _phone: Control = %Phone
@onready var _stub: Node = $PhoneStateStub
@onready var _log: Label = %IntentLog


func _ready() -> void:
	_stub.intent_received.connect(_log_intent)
	_stub.bind_phone(_phone)
	%NewMessage.pressed.connect(_on_new_message)
	%NewOffer.pressed.connect(_on_new_offer)
	%DomainStop.pressed.connect(_on_domain_stop)
	%DomainMute.pressed.connect(func() -> void: _stub.set_muted(not _stub.muted))
	%OpenCrews.pressed.connect(func() -> void: _phone.open_app(&"crews"))
	%ReadAll.pressed.connect(_on_read_all)


func _on_new_message() -> void:
	var i: int = _count % FAKE_SENDERS.size()
	_count += 1
	var message_id: StringName = _stub.push_message(FAKE_SENDERS[i], FAKE_BODIES[i])
	_log_intent("(stub) add_crews_message(&\"%s\")" % message_id)


func _on_new_offer() -> void:
	var offer: Array = FAKE_OFFERS[_offer_count % FAKE_OFFERS.size()]
	_offer_count += 1
	var offer_id: StringName = _stub.push_offer(offer[0], offer[1], offer[2], offer[3])
	_log_intent("(stub) show_contract_offer(&\"%s\")" % offer_id)


func _on_domain_stop() -> void:
	_stub.set_scrolltok_active(false)
	_stub.set_stopify_state(_stub.stopify_track, false)
	_log_intent("(stub) set_scrolltok_active(false), set_stopify_state(%d, false)" % _stub.stopify_track)


func _on_read_all() -> void:
	for message in _phone.get_crews_messages():
		if message["unread"]:
			_phone.crews_message_opened.emit(message["id"])


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
