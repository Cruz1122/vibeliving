extends Control
## Playground for the phone: drives it through the phone state stub (contract #12)
## and logs every intent. Not used by phone.tscn.

const MAX_LOG_LINES := 7
## Crews (team, satire). Placeholder texts, not content.
const FAKE_SENDERS: PackedStringArray = ["Tu jefe", "Laura de QA", "Pedro de Producto", "Recursos Humanos"]
const FAKE_BODIES: PackedStringArray = [
	"¿Me pasas un estado rápido? En 4 líneas. En un PowerPoint.",
	"Moví la daily a las 7:00 a. m. para que todos puedan asistir.",
	"Nueva prioridad: todo es prioridad.",
	"Recuerda que hoy es el día de la diversión obligatoria.",
]
## Mensajes (clients). Placeholder texts.
const FAKE_CLIENTS: PackedStringArray = ["Cliente S.A.", "Tía Marta", "Startup Disruptiva"]
const FAKE_CLIENT_BODIES: PackedStringArray = [
	"¿Ya está la app? Te escribí hace 3 minutos.",
	"Mijo, ¿la página puede tener música de fondo?",
	"Cambio de alcance: ahora también es una red social.",
]
## [client, summary, payment, deadline]. Placeholder values, not balance.
const FAKE_OFFERS := [
	["Gimnasio Músculo Fino", "App para reservar máquinas que nadie usa.", 800, "Mañana, 12:00"],
	["Startup Disruptiva", "Un clon de red social, pero con blockchain y gatos.", 15000, "En 3 días"],
	["Tía Marta", "Una página para su tienda de arepas. Paga en arepas.", 0, "Cuando puedas"],
]

var _log_lines: PackedStringArray = []
var _count: int = 0
var _offer_count: int = 0
var _chat_count: int = 0

@onready var _phone: Control = %Phone
@onready var _stub: Node = $PhoneStateStub
@onready var _contracts: Node = $ContractsStub
@onready var _team: Node = $TeamStub
@onready var _enterprise: Node = $EnterpriseStub
@onready var _messages: Node = $MessagesStub
@onready var _scope: Node = $ScopeStub
@onready var _log: Label = %IntentLog


func _ready() -> void:
	_stub.intent_received.connect(_log_intent)
	_stub.bind_phone(_phone)
	_contracts.logged.connect(_log_intent)
	_contracts.bind_phone(_phone)
	_team.logged.connect(_log_intent)
	_team.bind_phone(_phone)
	%OpenTeam.pressed.connect(func() -> void: _phone.open_team())
	%NextStage.pressed.connect(func() -> void: _team.next_stage())
	%NewCandidates.pressed.connect(func() -> void: _team.new_candidates())
	%NewStation.pressed.connect(func() -> void: _team.add_station())
	_enterprise.logged.connect(_log_intent)
	_enterprise.bind_phone(_phone)
	_messages.logged.connect(_log_intent)
	_messages.offer_sent.connect(func(_id: StringName) -> void:
		_contracts.complete_offers()
		_enterprise.mark_offers())
	_messages.bind_phone(_phone)
	%NewRequest.pressed.connect(func() -> void: _messages.push_request())
	%OpenMeetings.pressed.connect(func() -> void: _phone.open_meetings())
	%NewMeetings.pressed.connect(func() -> void: _enterprise.new_meetings())
	%ApplyPolicies.pressed.connect(func() -> void: _enterprise.apply_policies())
	%OpenContracts.pressed.connect(func() -> void: _phone.open_contracts())
	%FinishWork.pressed.connect(func() -> void: _contracts.finish_work())
	%FewHours.pressed.connect(func() -> void: _contracts.few_hours(_phone.deadline_warning_hours))
	%MakeLate.pressed.connect(func() -> void: _contracts.make_late())
	%ClearFinished.pressed.connect(func() -> void: _contracts.clear_finished())
	%NewMessage.pressed.connect(_on_new_message)
	%NewOffer.pressed.connect(_on_new_offer)
	%DomainStop.pressed.connect(_on_domain_stop)
	%NewChat.pressed.connect(_on_new_chat)
	%DomainMute.pressed.connect(func() -> void: _stub.set_muted(not _stub.muted))
	%OpenCrews.pressed.connect(func() -> void: _phone.open_app(&"crews"))
	%ReadAll.pressed.connect(_on_read_all)
	# #189: change requests in Crews, the client's answer after a delivery, reputation.
	_scope.logged.connect(_log_intent)
	_scope.bind_phone(_phone)
	%ChangeRequest.pressed.connect(func() -> void:
		_scope.push_change_request()
		_phone.open_app(_phone.change_request_app))
	%LateDelivery.pressed.connect(func() -> void:
		_scope.deliver("1 día", 72, false)
		_phone.open_app(&"chateo"))
	%LowDelivery.pressed.connect(func() -> void:
		_scope.deliver("", 41, true)
		_phone.open_app(&"chateo"))
	%Reputation.pressed.connect(func() -> void:
		_scope.change_reputation()
		_phone.open_app(&"crews"))


func _on_new_message() -> void:
	var i: int = _count % FAKE_SENDERS.size()
	_count += 1
	var message_id: StringName = _stub.push_message(FAKE_SENDERS[i], FAKE_BODIES[i])
	_stub.offer_replies(message_id, FAKE_SENDERS[i], _stub.crews_reply_options, false)
	_log_intent("(stub) add_crews_message(&\"%s\") + 3 opciones" % message_id)


func _on_new_chat() -> void:
	var i: int = _chat_count % FAKE_CLIENTS.size()
	_chat_count += 1
	var message_id: StringName = _stub.push_chat_message(FAKE_CLIENTS[i], FAKE_CLIENT_BODIES[i])
	_stub.offer_replies(message_id, FAKE_CLIENTS[i], _stub.chat_reply_options, true)
	_log_intent("(stub) add_chat_message(&\"%s\") + 3 opciones" % message_id)


func _on_new_offer() -> void:
	var offer: Array = FAKE_OFFERS[_offer_count % FAKE_OFFERS.size()]
	_offer_count += 1
	var offer_id: StringName = _stub.push_offer(offer[0], offer[1], offer[2], offer[3])
	_contracts.complete_offers()
	_enterprise.mark_offers()
	_log_intent("(stub) show_contract_offer(&\"%s\")" % offer_id)


func _on_domain_stop() -> void:
	_stub.set_scrolltok_active(false)
	_stub.set_stopify_state(_stub.stopify_track, false)
	_log_intent("(stub) set_scrolltok_active(false), set_stopify_state(%d, false)" % _stub.stopify_track)


func _on_read_all() -> void:
	for message in _phone.get_crews_messages():
		if message["unread"]:
			_phone.crews_message_opened.emit(message["id"])
	for message in _phone.get_chat_messages():
		if message["unread"]:
			_phone.chat_message_opened.emit(message["id"])


func _log_intent(text: String) -> void:
	_log_lines.append(text)
	if _log_lines.size() > MAX_LOG_LINES:
		_log_lines = _log_lines.slice(_log_lines.size() - MAX_LOG_LINES)
	_log.text = "\n".join(_log_lines)
