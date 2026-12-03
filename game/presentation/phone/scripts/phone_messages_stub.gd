extends Node
## Simulated clients for Mensajes in the phone playground and tests (#176). It imitates
## what R1 would forward from R2: the clients the player can write to with their
## relationship, the client's answer to an outreach (with or without an offer) and the
## message requests of clients who write first. Every chance, delay and text here is a
## PLACEHOLDER: the real rules (reply chance, acceptance by relationship, when a request
## arrives, the offer) belong to R2, and the texts to R5. Discard it when R2 has them.
## Comment of 2/12 ("expansión temporal"): a client never answers right after the
## outreach. Each answer waits its own random delay (seeded), and its offer comes a while
## later, so several answers can arrive together or interleaved and the player has to
## check the chats. The view accepts a message at any moment; nothing here assumes an
## immediate reply.

## Emitted for every call or intent, for on-screen logs.
signal logged(description: String)
## Emitted after the stub sent an offer, so the other stubs can complete it.
signal offer_sent(offer_id: StringName)

## Clients listed for Redactar: [name, relationship (-1 = no history), worked before].
## Placeholder names and values, not content nor balance.
const SEED_CLIENTS := [
	["Panadería La Miga", 72, true],
	["Cliente S.A.", 28, true],
	["Tía Marta", -1, false],
	["Gimnasio Músculo Fino", -1, false],
	["Ferretería El Tornillo", 55, true],
]
## Clients that write first (message requests). Placeholder names.
const REQUEST_CLIENTS: PackedStringArray = ["Startup Disruptiva", "Veterinaria Patitas", "Colegio Los Pinos", "Inmobiliaria Techo Ya"]
## [summary, payment, deadline, work, quality, difficulty]. Placeholders, not balance.
const FAKE_OFFERS := [
	["Una landing page que \"se vea como Apple pero barata\".", 900, "En 2 días", 20, 70, 1],
	["Dashboard de ventas con gráficas que suban siempre.", 2400, "Viernes, 17:00", 35, 75, 2],
	["App para pedir domicilios a la tienda de la esquina.", 1500, "En 4 días", 30, 60, 2],
	["Rediseño del logo, pero que sea igual al de antes.", 400, "Mañana", 10, 80, 1],
]

## Seconds a client takes to answer an outreach: a random value in this range per
## answer (stand-in for minutes of game time). # PROVISIONAL (R2: when a client answers)
@export var reply_delay_min: float = 4.0
@export var reply_delay_max: float = 25.0
## Seconds between an interested answer and its offer. # PROVISIONAL (R2)
@export var offer_delay_min: float = 0.0
@export var offer_delay_max: float = 6.0
## Chance that a client without history takes the offer of services. # PROVISIONAL (R2/R5)
@export_range(0.0, 1.0) var new_client_interest: float = 0.35
## Chance with relationship 0 and with relationship 100; in between it is linear.
## # PROVISIONAL (R2/R5: GDD tabla 21, "cliente con buena estima: mayor probabilidad")
@export_range(0.0, 1.0) var interest_at_zero: float = 0.1
@export_range(0.0, 1.0) var interest_at_full: float = 0.9
## Seconds between message requests while the stage allows them (0 = only on demand).
## # PROVISIONAL (R2/R5)
@export var request_interval: float = 0.0
## Stages in which clients write first. # PROVISIONAL (R2: same as the Solicitudes tab)
@export var request_stages: Array[StringName] = [&"startup", &"enterprise"]
## Placeholder answers. # PROVISIONAL (R5: texts)
@export var interested_replies: PackedStringArray = [
	"¡Justo estaba buscando a alguien! Te paso lo que necesito.",
	"Hmm, puede ser. Te mando la propuesta y me dices.",
	"¿Tú otra vez? Bueno, sí, tengo algo.",
]
@export var uninterested_replies: PackedStringArray = [
	"Gracias, pero mi sobrino sabe de computadores.",
	"Ahora no, estamos \"reestructurando\". Te escribo (no te escribo).",
	"Visto.",
	"Ya tenemos a alguien que lo hace con IA gratis.",
]
@export var request_bodies: PackedStringArray = [
	"Hola, nos hablaron de ti. ¿Haces apps? Tenemos un proyecto.",
	"Buenas, necesitamos un dashboard para ayer. ¿Te interesa?",
	"Hola, ¿tienes agenda? Te mando los detalles.",
]
## Seed of the stub's dice (0 = random each run).
@export var rng_seed: int = 0

var _phone: Node = null
var _rng := RandomNumberGenerator.new()
var _next_message: int = 1
var _next_offer: int = 1
var _next_request: int = 0
var _offer_clients: Dictionary[StringName, StringName] = {}   # offer id -> client id
var _timer: Timer = null
var _last_delays: Array[float] = []   # answer delays drawn so far (tests)


func bind_phone(phone: Node) -> void:
	_phone = phone
	if rng_seed != 0:
		_rng.seed = rng_seed
	for i in SEED_CLIENTS.size():
		var client: Array = SEED_CLIENTS[i]
		phone.show_client(StringName("k%d" % (i + 1)), client[0], client[1], client[2])
	phone.outreach_requested.connect(_on_outreach)
	phone.contract_accept_requested.connect(_on_accepted)
	if request_interval > 0.0 and is_inside_tree():
		_timer = Timer.new()
		_timer.wait_time = request_interval
		_timer.timeout.connect(push_request)
		add_child(_timer)
		_timer.start()


## Answer delays drawn so far, in outreach order (tests and logs).
func get_last_delays() -> Array[float]:
	return _last_delays.duplicate()


## Chance that [param client_id] takes the offer of services. # PROVISIONAL (R2)
func interest_chance(client_id: StringName) -> float:
	var client: Dictionary = _client(client_id)
	if client.is_empty() or client["relationship"] < 0:
		return new_client_interest
	return lerpf(interest_at_zero, interest_at_full, clampf(client["relationship"] / 100.0, 0.0, 1.0))


## A client writes first asking for a project (only in [member request_stages]). Returns
## the message id, or `&""` when the stage does not allow it.
func push_request() -> StringName:
	if _phone == null or not request_stages.has(_phone.get_team()["stage"]):
		logged.emit("(stub) sin solicitudes en esta etapa")
		return &""
	var client_name: String = REQUEST_CLIENTS[_next_request % REQUEST_CLIENTS.size()]
	_next_request += 1
	var client_id := StringName("rk%d" % _next_request)
	_phone.show_client(client_id, client_name, -1, false)
	var message_id := StringName("mq%d" % _next_message)
	_next_message += 1
	_phone.add_message_request(message_id, client_id, _pick(request_bodies))
	_send_offer(client_id)
	logged.emit("(stub) add_message_request(&\"%s\", &\"%s\") + oferta" % [message_id, client_id])
	return message_id


func _on_outreach(client_id: StringName) -> void:
	var delay: float = _rng.randf_range(reply_delay_min, maxf(reply_delay_min, reply_delay_max))
	_last_delays.append(delay)
	logged.emit("outreach_requested(&\"%s\") · responde en %.1f s" % [client_id, delay])
	await _wait(delay)
	if not _phone_alive() or _client(client_id).is_empty():
		return
	var interested: bool = _rng.randf() < interest_chance(client_id)
	var message_id := StringName("ma%d" % _next_message)
	_next_message += 1
	_phone.add_client_reply(message_id, client_id, _pick(interested_replies if interested else uninterested_replies))
	logged.emit("(stub) add_client_reply(&\"%s\", &\"%s\") · %s" % [message_id, client_id, "con oferta" if interested else "sin oferta"])
	if not interested:
		return
	await _wait(_rng.randf_range(offer_delay_min, maxf(offer_delay_min, offer_delay_max)))
	if _phone_alive() and not _client(client_id).is_empty():
		_send_offer(client_id)


func _wait(seconds: float) -> void:
	if seconds > 0.0 and is_inside_tree():
		await get_tree().create_timer(seconds).timeout


func _phone_alive() -> bool:
	return _phone != null and is_instance_valid(_phone) and is_inside_tree()


func _send_offer(client_id: StringName) -> void:
	var offer: Array = FAKE_OFFERS[_rng.randi() % FAKE_OFFERS.size()]
	var offer_id := StringName("mo%d" % _next_offer)
	_next_offer += 1
	_offer_clients[offer_id] = client_id
	_phone.show_contract_offer(offer_id, _client(client_id)["name"], offer[0], offer[1], offer[2], offer[3], offer[4], offer[5])
	offer_sent.emit(offer_id)


## An accepted offer makes the client an old client (the relationship stays as it was:
## changing it is R2's rule).
func _on_accepted(offer_id: StringName) -> void:
	var client: Dictionary = _client(_offer_clients.get(offer_id, &""))
	if client.is_empty() or client["worked_before"]:
		return
	_phone.show_client(client["id"], client["name"], client["relationship"], true)


func _client(client_id: StringName) -> Dictionary:
	for client in _phone.get_clients():
		if client["id"] == client_id:
			return client
	return {}


func _pick(texts: PackedStringArray) -> String:
	return texts[_rng.randi() % texts.size()] if not texts.is_empty() else "—"
