extends Control
## Playground for the phone: drives it through the phone state stub (contract #12)
## and logs every intent. Not used by phone.tscn.

const MAX_LOG_LINES := 10
const FAKE_SENDERS: PackedStringArray = ["Cliente S.A.", "ACME Recobros", "Tu jefe imaginario", "Reclutador"]
const FAKE_BODIES: PackedStringArray = [
	"¿Ya está la app? Te escribí hace 3 minutos.",
	"Cambio de alcance: ahora también es una red social.",
	"¿Puedes hacer que el botón sea más azul pero verde?",
	"Vi tu perfil de LinkedOut (mentira).",
]

var _log_lines: PackedStringArray = []
var _count: int = 0

@onready var _phone: Control = %Phone
@onready var _stub: Node = $PhoneStateStub
@onready var _log: Label = %IntentLog


func _ready() -> void:
	_stub.intent_received.connect(_log_intent)
	_stub.bind_phone(_phone)
	%NewMessage.pressed.connect(_on_new_message)
	%DomainMute.pressed.connect(func() -> void: _stub.set_muted(not _stub.muted))
	%OpenCrews.pressed.connect(func() -> void: _phone.open_app(&"crews"))
	%ReadAll.pressed.connect(_on_read_all)


func _on_new_message() -> void:
	var i: int = _count % FAKE_SENDERS.size()
	_count += 1
	var message_id: StringName = _stub.push_message(FAKE_SENDERS[i], FAKE_BODIES[i])
	_log_intent("(stub) add_crews_message(&\"%s\")" % message_id)


func _on_read_all() -> void:
	for message in _phone.get_crews_messages():
		if message["unread"]:
			_phone.crews_message_opened.emit(message["id"])


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
