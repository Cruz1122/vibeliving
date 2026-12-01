extends Node
## Simulated contracts for the phone playground and tests (#135). It imitates what R1
## would forward from R2 (#116) and answers the intents as if the domain had accepted
## them. NO domain rules: no payments, esteem or clock. Discard it when R2's contracts
## exist. It works next to _stubs/phone_state_stub, which removes answered offers.

## Emitted for every call or intent, for on-screen logs.
signal logged(description: String)

## Placeholder work, expected quality and difficulty for the offers of the other stub.
## Not balance.
@export var placeholder_terms: Array[Vector3i] = [Vector3i(20, 70, 1), Vector3i(30, 80, 2), Vector3i(45, 60, 3)]
## Seconds before the stub answers an intent, so the pending state can be seen.
@export var answer_delay: float = 0.0

var _phone: Node = null
var _next_id: int = 1
var _known: Dictionary[StringName, Dictionary] = {}   # offers seen; the other stub may remove them first


func bind_phone(phone: Node) -> void:
	_phone = phone
	complete_offers()
	phone.contract_accept_requested.connect(_on_accept)
	phone.delivery_requested.connect(_on_answered.bind("delivery_requested", &"delivered"))
	phone.contract_cancel_requested.connect(_on_answered.bind("contract_cancel_requested", &"cancelled"))


## Gives the offers the data that phone_state_stub does not send.
func complete_offers() -> void:
	var offers: Array = _phone.get_contract_offers()
	for i in offers.size():
		var offer: Dictionary = offers[i]
		if offer["work_required"] < 0 and not offer["pending"]:
			var terms: Vector3i = placeholder_terms[i % placeholder_terms.size()]
			_phone.show_contract_offer(offer["id"], offer["client"], offer["summary"], offer["payment"], offer["deadline"], terms.x, terms.y, terms.z)
	for offer in _phone.get_contract_offers():
		_known[offer["id"]] = offer


## The "domain" finishes the work of the first active project.
func finish_work() -> void:
	var contract: Dictionary = _first([&"active"])
	if contract.is_empty():
		logged.emit("(stub) no hay proyectos activos")
		return
	_show(contract["id"], contract, contract["work_required"], &"ready")
	logged.emit("(stub) show_contract(&\"%s\", …, &\"ready\")" % contract["id"])


## The "clock" says that the first open project has few hours left.
func few_hours(hours: float) -> void:
	var contract: Dictionary = _first([&"active", &"ready"])
	if contract.is_empty():
		logged.emit("(stub) no hay proyectos abiertos")
		return
	_phone.set_contract_hours_left(contract["id"], hours)
	logged.emit("(stub) set_contract_hours_left(&\"%s\", %.1f)" % [contract["id"], hours])


## The "domain" says that the first open project missed its deadline.
func make_late() -> void:
	var contract: Dictionary = _first([&"active", &"ready"])
	if contract.is_empty():
		logged.emit("(stub) no hay proyectos abiertos")
		return
	_phone.set_contract_state(contract["id"], &"late")
	logged.emit("(stub) set_contract_state(&\"%s\", &\"late\")" % contract["id"])


## The "domain" forgets the finished projects.
func clear_finished() -> void:
	for contract in _phone.get_contracts():
		if [&"delivered", &"cancelled", &"lost"].has(contract["state"]):
			_phone.remove_contract(contract["id"])
			logged.emit("(stub) remove_contract(&\"%s\")" % contract["id"])


func _on_accept(offer_id: StringName) -> void:
	var offer: Dictionary = _known.get(offer_id, {})
	if offer.is_empty():
		return
	await _wait()
	var contract_id := StringName("p%d" % _next_id)
	_next_id += 1
	_show(contract_id, offer, 0, &"active")
	logged.emit("(stub) show_contract(&\"%s\", …, &\"active\")" % contract_id)


func _on_answered(contract_id: StringName, intent: String, state: StringName) -> void:
	logged.emit("%s(&\"%s\")" % [intent, contract_id])
	await _wait()
	_phone.set_contract_state(contract_id, state)


func _show(contract_id: StringName, from: Dictionary, work_done: int, state: StringName) -> void:
	_phone.show_contract(contract_id, from["client"], from["summary"], from["payment"], from["deadline"],
		from["work_required"], work_done, from["expected_quality"], from["difficulty"], state)


func _first(states: Array) -> Dictionary:
	for contract in _phone.get_contracts():
		if states.has(contract["state"]):
			return contract
	return {}


func _wait() -> void:
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
