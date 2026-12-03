extends Node
## Simulated Enterprise policies and daily meetings for the phone playground and tests
## (#203). It imitates what R1 would forward from R2's rules (#124, #162) and answers the
## intents as if the domain had accepted them. NOT the rules: its "policy check" only
## compares payment and difficulty so the playground can show an offer being taken, and
## a delegated meeting simply becomes "delegated". Discard it when R2's rules exist.

## Emitted for every call or intent, for on-screen logs.
signal logged(description: String)

## Policies replayed on bind: id -> [value, enabled]. Placeholder values, not balance.
@export var seed_policies: Dictionary[StringName, Array] = {
	&"min_profit": [500, true], &"viable_deadline": [2, false],
	&"max_difficulty": [3, true], &"station_reserve": [0, false],
}
## Seconds before the stub answers an intent, so the pending state can be seen.
@export var answer_delay: float = 0.0

var _phone: Node = null
var _policies: Dictionary[StringName, Array] = {}
var _next_meeting: int = 1
var _next_project: int = 1


func bind_phone(phone: Node) -> void:
	_phone = phone
	_policies = seed_policies.duplicate(true)
	for policy_id in _policies:
		phone.set_policy(policy_id, _policies[policy_id][0], _policies[policy_id][1])
	# A coordination employee on the payroll, so a meeting can be delegated in Enterprise.
	phone.show_station(&"s9", "Sala de coordinación", 0, false)
	phone.show_employee(&"e90", "Mateo Cárdenas", &"coordination", &"intermediate", 300, &"s9", &"", &"in_meeting",
		{&"productivity": 40, &"social": 88, &"discipline": 60, &"scrolltok": 45})
	phone.policy_value_requested.connect(_on_value)
	phone.policy_toggle_requested.connect(_on_toggle)
	phone.meeting_attend_requested.connect(_on_meeting.bind("meeting_attend_requested", &"attended"))
	phone.meeting_skip_requested.connect(_on_meeting.bind("meeting_skip_requested", &"skipped"))
	phone.meeting_delegate_requested.connect(_on_meeting.bind("meeting_delegate_requested", &"delegated"))
	mark_offers()


## Marks which offers the (fake) policies would take.
func mark_offers() -> void:
	for offer in _phone.get_contract_offers():
		_phone.set_offer_policy_match(offer["id"], _matches(offer))


## The "acquisition employee" takes every offer that matches and is still open. An offer
## the player already answered (pending or removed) is never taken.
func apply_policies() -> void:
	var taken: int = 0
	for offer in _phone.get_contract_offers():
		if offer["pending"] or not _matches(offer):
			continue
		_phone.remove_contract_offer(offer["id"])
		var project_id := StringName("pp%d" % _next_project)
		_next_project += 1
		_phone.show_contract(project_id, offer["client"], offer["summary"], offer["payment"], offer["deadline"],
			offer["work_required"], 0, offer["expected_quality"], offer["difficulty"], &"active")
		taken += 1
	logged.emit("(stub) las políticas tomaron %d oferta(s)" % taken)


## A new morning: one pending daily meeting per active project (ASE-023).
func new_meetings() -> void:
	for meeting in _phone.get_daily_meetings():
		_phone.remove_daily_meeting(meeting["id"])
	for contract in _phone.get_contracts():
		if contract["state"] == &"active":
			_phone.show_daily_meeting(StringName("m%d" % _next_meeting), contract["id"])
			_next_meeting += 1
	logged.emit("(stub) reuniones diarias: %d" % _phone.get_daily_meetings().size())


func _matches(offer: Dictionary) -> bool:
	if _policies[&"min_profit"][1] and offer["payment"] < _policies[&"min_profit"][0]:
		return false
	if _policies[&"max_difficulty"][1] and (offer["difficulty"] < 0 or offer["difficulty"] > _policies[&"max_difficulty"][0]):
		return false
	return _policies[&"min_profit"][1] or _policies[&"max_difficulty"][1]


func _on_value(policy_id: StringName, value: int) -> void:
	logged.emit("policy_value_requested(&\"%s\", %d)" % [policy_id, value])
	await _wait()
	_policies[policy_id][0] = value
	_phone.set_policy(policy_id, value, _policies[policy_id][1])
	mark_offers()


func _on_toggle(policy_id: StringName, enabled: bool) -> void:
	logged.emit("policy_toggle_requested(&\"%s\", %s)" % [policy_id, enabled])
	await _wait()
	_policies[policy_id][1] = enabled
	_phone.set_policy(policy_id, _policies[policy_id][0], enabled)
	mark_offers()


func _on_meeting(meeting_id: StringName, intent: String, state: StringName) -> void:
	logged.emit("%s(&\"%s\")" % [intent, meeting_id])
	await _wait()
	_phone.set_daily_meeting_state(meeting_id, state)


func _wait() -> void:
	if answer_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(answer_delay).timeout
