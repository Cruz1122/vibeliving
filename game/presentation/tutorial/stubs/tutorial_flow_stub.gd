extends Node
## STUB of what R1 owns: WHEN each help shows and when its step is done (#110), and
## the registry of helps already done, saved with the game (#154). It only exists so
## the playground and the tests can drive tutorial_help.tscn like the real game will.
## Discard it when R1 wires the real triggers; the rules below are the issue texts
## (#142, TUT-002..TUT-005), not balance.
##
## Use: R1 code calls notify_event(&"phone_opened") etc.; this stub answers with
## show_requested / complete_requested, which the playground forwards to the view.
## The view reports back with on_help_closed() (help_dismissed / help_completed)
## and on_help_hidden() (help_hidden), so the next queued help can show.

## Show this help now (only one at a time; the rest wait in a queue).
signal show_requested(help_id: StringName, context: StringName)
## The action of this help happened: mark it done (on screen or not).
signal complete_requested(help_id: StringName)
## Hide the current help without marking it (e.g. the player went to sleep).
signal hide_requested(help_id: StringName)

## Fact recorded when a help is closed for good, usable in "show_on".
const CLOSED_PREFIX: String = "closed:"

## One rule per help. show_on: any of these events queues it. complete_any: any of
## these facts completes it. complete_all: all of them complete it. hide_on: events
## that hide it without marking it. context: the catalog's trigger_context (what to
## highlight). Order = priority when several are queued by the same event.
const RULES: Array[Dictionary] = [
	{"id": &"step_01_movement_phone", "context": &"quick_access",
		"show_on": [&"game_started"], "complete_any": [&"phone_opened"]},
	{"id": &"tip_pause_and_close", "context": &"pause_close",
		"show_on": [&"phone_opened"], "complete_any": [&"phone_closed"]},
	{"id": &"tip_contracts_balance", "context": &"contracts_view",
		"show_on": [&"offer_received"], "complete_any": [&"contract_accepted"]},
	{"id": &"tip_world_interact", "context": &"world_interact",
		"show_on": [&"interact_prompt_shown"], "complete_any": [&"interacted"]},
	{"id": &"step_03_contract_laptop", "context": &"laptop_vibecoding",
		"show_on": [&"contract_accepted"], "complete_any": [&"first_attempt"]},
	{"id": &"step_04_complete_deliver", "context": &"contract_delivery",
		"show_on": [&"first_attempt"], "complete_any": [&"contract_delivered"]},
	{"id": &"tip_quick_access_use", "context": &"quick_access_use",
		"show_on": [&"item_obtained"], "complete_any": [&"item_used"]},
	{"id": &"step_06_sleep_days", "context": &"bed",
		"show_on": [&"contract_delivered"], "complete_any": [&"slept"]},
]

var _done: Dictionary[StringName, bool] = {}
var _facts: Dictionary[StringName, bool] = {}
var _queue: Array[StringName] = []
var _showing: StringName = &""


## R1 event: something happened in the game (see RULES). Unknown events are kept as facts.
func notify_event(event: StringName) -> void:
	var pending: Array[StringName] = [event]
	while not pending.is_empty():
		var current: StringName = pending.pop_front()
		_facts[current] = true
		for closed_id in _complete_satisfied():
			pending.append(StringName(CLOSED_PREFIX + closed_id))
		for rule: Dictionary in RULES:
			var id: StringName = rule.id
			if _done.has(id) or id == _showing or _queue.has(id):
				continue
			if (rule.show_on as Array).has(current):
				_queue.append(id)
		_hide_if_asked(current)
	_show_next()


## The view closed a help for good (help_dismissed or help_completed).
func on_help_closed(help_id: StringName) -> void:
	if _done.has(help_id):
		return
	_done[help_id] = true
	_queue.erase(help_id)
	notify_event(StringName(CLOSED_PREFIX + help_id))


## The view hid a help (help_hidden): the next queued one may show.
func on_help_hidden(help_id: StringName) -> void:
	if help_id == _showing:
		_showing = &""
	_show_next()


func is_done(help_id: StringName) -> bool:
	return _done.has(help_id)


func get_done() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_done.keys())
	return ids


func get_showing() -> StringName:
	return _showing


func has_fact(event: StringName) -> bool:
	return _facts.has(event)


## What R1 would put in the save (#154).
func to_save() -> Dictionary:
	return {"done": get_done().map(func(id: StringName) -> String: return String(id)),
		"facts": _facts.keys().map(func(id: StringName) -> String: return String(id))}


## Restores the registry from a save: done helps never show again.
func load_save(data: Dictionary) -> void:
	_done.clear()
	_facts.clear()
	_queue.clear()
	_showing = &""
	for id: Variant in data.get("done", []):
		_done[StringName(str(id))] = true
	for fact: Variant in data.get("facts", []):
		_facts[StringName(str(fact))] = true


func _complete_satisfied() -> Array[StringName]:
	var closed: Array[StringName] = []
	for rule: Dictionary in RULES:
		var id: StringName = rule.id
		if _done.has(id) or not _is_complete(rule):
			continue
		_done[id] = true
		_queue.erase(id)
		closed.append(id)
		complete_requested.emit(id)
	return closed


func _hide_if_asked(event: StringName) -> void:
	if _showing == &"" or _done.has(_showing):
		return
	for rule: Dictionary in RULES:
		if rule.id == _showing and (rule.get("hide_on", []) as Array).has(event):
			var hidden: StringName = _showing
			_showing = &""
			# Not done: it may show again with its next show_on event.
			hide_requested.emit(hidden)
			return


func _is_complete(rule: Dictionary) -> bool:
	for fact: StringName in rule.get("complete_any", []):
		if _facts.has(fact):
			return true
	var all_of: Array = rule.get("complete_all", [])
	if all_of.is_empty():
		return false
	for fact: StringName in all_of:
		if not _facts.has(fact):
			return false
	return true


func _show_next() -> void:
	if _showing != &"":
		return  # Waits for on_help_hidden(), so a "done" badge is not cut short.
	while not _queue.is_empty():
		var id: StringName = _queue.pop_front()
		if _done.has(id):
			continue
		_showing = id
		show_requested.emit(id, _context_of(id))
		return


func _context_of(help_id: StringName) -> StringName:
	for rule: Dictionary in RULES:
		if rule.id == help_id:
			return rule.context
	return &""
