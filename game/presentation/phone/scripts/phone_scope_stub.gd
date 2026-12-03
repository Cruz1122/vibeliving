extends Node
## Simulated change requests, client answers after a delivery and aggregated reputation
## for the phone playground and tests (#189). It imitates what R1 would forward from R2
## (#163 change requests, #164 change of requirements) and answers the intents as if the
## domain had decided. NO domain rules: it does not add work, price or esteem, and it
## does not decide when a request arrives or how a negotiation ends. Discard it when
## R2's rules exist.

## Emitted for every call or intent, for on-screen logs.
signal logged(description: String)

## Terms the stub sends with each request, as OQ-12 proposes them (work added when
## accepted, price added when a negotiation is won, esteem lost when rejected).
## # PROVISIONAL (R2/R5: OQ-12)
@export var work_percent: int = 20
@export var price_percent: int = 25
@export var esteem_cost: int = 3
## Seconds before the stub answers an intent, so the pending state can be seen.
@export var answer_delay: float = 0.0

## Placeholder client lines, not content.
const REQUEST_BODIES: PackedStringArray = [
	"¿Le podemos poner un modo oscuro? Y un chat. Y que funcione sin internet.",
	"El jefe vio la app de la competencia: quiere todo lo que tiene esa, para el viernes.",
	"Pequeño cambio: ahora el dashboard también tiene que hacer la contabilidad.",
]
const DEMO_PROJECT: StringName = &"p_demo"

var _phone: Node = null
var _next_request: int = 0
var _next_reply: int = 0
var _reputation: int = 64


func bind_phone(phone: Node) -> void:
	_phone = phone
	phone.set_reputation(_reputation)
	phone.change_request_accept_requested.connect(_on_answer.bind("change_request_accept_requested", &"accepted"))
	phone.change_request_negotiate_requested.connect(_on_answer.bind("change_request_negotiate_requested", &"negotiating"))
	phone.change_request_reject_requested.connect(_on_answer.bind("change_request_reject_requested", &"rejected"))


## The "domain" sends a change request for the first active project (a demo project is
## shown first if there is none).
func push_change_request() -> StringName:
	var contract: Dictionary = _project([&"active"])
	_next_request += 1
	var request_id := StringName("cr%d" % _next_request)
	_phone.show_change_request(request_id, contract["id"], REQUEST_BODIES[(_next_request - 1) % REQUEST_BODIES.size()],
		work_percent, price_percent, esteem_cost)
	logged.emit("(stub) show_change_request(&\"%s\", &\"%s\")" % [request_id, contract["id"]])
	return request_id


## The "domain" delivers the first open project and the client answers. [param late_label]
## empty = on time; [param low_quality] marks a quality below what the client expected.
func deliver(late_label: String, quality: int, low_quality: bool) -> StringName:
	var contract: Dictionary = _project([&"ready", &"late", &"active"])
	_phone.set_contract_state(contract["id"], &"delivered")
	_next_reply += 1
	var message_id := StringName("dr%d" % _next_reply)
	_phone.add_delivery_reply(message_id, contract["id"], "", late_label, quality, low_quality)
	logged.emit("(stub) add_delivery_reply(&\"%s\", &\"%s\", tarde «%s», calidad %d%s)" % [message_id, contract["id"], late_label, quality, ", baja" if low_quality else ""])
	return message_id


## The "domain" recomputes the aggregated reputation (a placeholder walk, not a rule).
func change_reputation() -> void:
	_reputation = (_reputation + 17) % 101
	_phone.set_reputation(_reputation)
	logged.emit("(stub) set_reputation(%d)" % _reputation)


func _on_answer(request_id: StringName, intent: String, state: StringName) -> void:
	logged.emit("%s(&\"%s\")" % [intent, request_id])
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
	_phone.set_change_request_state(request_id, state)


## First project in one of [param states]; a demo one when there is none, so every
## button works on a fresh playground.
func _project(states: Array) -> Dictionary:
	for contract in _phone.get_contracts():
		if states.has(contract["state"]):
			return contract
	_phone.show_contract(DEMO_PROJECT, "Gimnasio Músculo Fino", "App para reservar máquinas que nadie usa.", 800, "Mañana, 12:00", 40, 18, 70, 2, states[0])
	logged.emit("(stub) show_contract(&\"%s\", …, &\"%s\")" % [DEMO_PROJECT, states[0]])
	for contract in _phone.get_contracts():
		if contract["id"] == DEMO_PROJECT:
			return contract
	return {}
