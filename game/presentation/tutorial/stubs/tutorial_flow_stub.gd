extends Node
## STUB of what R1 owns: WHEN each help shows and when its step is done (#110), and
## the registry of helps already done, saved with the game (#154). It only exists so
## the playground and the tests can drive tutorial_help.tscn like the real game will.
## Discard it when R1 wires the real triggers; the rules below are the issue texts
## (#142, #181, #182, TUT-002..TUT-011), not balance.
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
## The step of this help was completed by its action (registry of #154).
signal step_completed(help_id: StringName)
## Something R1 must ask another module to do when a step completes
## (e.g. step 2 -> the intro offer arrives by Crews, #181).
signal follow_up_requested(action: StringName)

## Fact recorded when a help is closed for good, usable in "show_on".
const CLOSED_PREFIX: String = "closed:"
## Company stages in order; the events stage_startup / stage_enterprise unlock them.
const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]

## One rule per help. show_on: any of these events queues it. complete_any: any of
## these facts completes it. complete_all: all of them complete it. hide_on: events
## that hide it without marking it (it shows again with its next show_on). follow_up:
## action requested when the step completes. requires: facts needed before the rule
## counts at all (negotiation after the tale). min_stage: company stage needed (hiring in
## Startup, policies in Enterprise, TUT-011). context: the catalog's trigger_context (what to
## highlight). Order = priority when several are queued by the same event.
const RULES: Array[Dictionary] = [
	{"id": &"step_01_movement_phone", "context": &"quick_access",
		"show_on": [&"game_started"], "complete_any": [&"phone_opened"]},
	{"id": &"step_02_linkedout_crews", "context": &"phone_home",
		"show_on": [&"phone_opened"], "complete_all": [&"profile_created", &"crews_opened"],
		"follow_up": &"send_intro_offer_by_crews"},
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
	{"id": &"step_05_bars_shop_rest", "context": &"hud_bars",
		"show_on": [&"closed:step_04_complete_deliver"], "complete_any": [&"item_bought", &"rested"]},
	{"id": &"tip_bars_polarity", "context": &"hud_bars_detail",
		"show_on": [&"closed:step_05_bars_shop_rest"]},
	{"id": &"step_06_sleep_days", "context": &"bed",
		"show_on": [&"closed:step_05_bars_shop_rest", &"evening"],
		"complete_any": [&"tale_cinematic_finished"], "hide_on": [&"slept"]},
	{"id": &"step_07_first_meeting", "context": &"el_aserrador",
		"show_on": [&"meeting_started"], "requires": [&"tale_cinematic_finished"],
		"complete_any": [&"meeting_finished"]},
	{"id": &"step_08_startup_hiring", "context": &"startup_office", "min_stage": &"startup",
		"show_on": [&"stage_startup"], "complete_any": [&"employee_assigned"]},
	{"id": &"tip_team_supervision", "context": &"personnel_view", "min_stage": &"startup",
		"show_on": [&"personnel_opened"], "hide_on": [&"phone_closed"]},
	{"id": &"step_09_enterprise_policies", "context": &"enterprise_policies", "min_stage": &"enterprise",
		"show_on": [&"stage_enterprise"], "complete_any": [&"policies_opened", &"delegated"]},
	{"id": &"tip_quick_access_use", "context": &"quick_access_use",
		"show_on": [&"item_obtained"], "complete_any": [&"item_used"]},
	{"id": &"tip_leisure_time", "context": &"scrolltok_feed",
		"show_on": [&"scrolltok_opened"], "hide_on": [&"phone_closed"]},
	{"id": &"tip_shower_elucubracion", "context": &"shower",
		"show_on": [&"shower_used"]},
]

var _done: Dictionary[StringName, bool] = {}
var _completed: Dictionary[StringName, bool] = {}
## Fact -> order of its last occurrence, so a fact from before a rule was unlocked
## does not complete it (an assignment in Freelancer does not end step 8).
var _facts: Dictionary[StringName, int] = {}
var _seq: int = 0
var _queue: Array[StringName] = []
var _showing: StringName = &""


## R1 event: something happened in the game (see RULES). Unknown events are kept as facts.
func notify_event(event: StringName) -> void:
	var pending: Array[StringName] = [event]
	while not pending.is_empty():
		var current: StringName = pending.pop_front()
		_facts[current] = _seq
		_seq += 1
		for closed_id in _complete_satisfied():
			pending.append(StringName(CLOSED_PREFIX + closed_id))
		for rule: Dictionary in RULES:
			var id: StringName = rule.id
			if _done.has(id) or id == _showing or _queue.has(id):
				continue
			if (rule.show_on as Array).has(current) and _is_unlocked(rule):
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


## Steps completed by their action (not just closed).
func is_completed(help_id: StringName) -> bool:
	return _completed.has(help_id)


func get_showing() -> StringName:
	return _showing


func has_fact(event: StringName) -> bool:
	return _facts.has(event)


## What R1 would put in the save (#154).
func to_save() -> Dictionary:
	return {"done": get_done().map(func(id: StringName) -> String: return String(id)),
		"completed": _completed.keys().map(func(id: StringName) -> String: return String(id)),
		"facts": _facts.duplicate()}


## Restores the registry from a save: done helps never show again.
func load_save(data: Dictionary) -> void:
	_done.clear()
	_completed.clear()
	_facts.clear()
	_queue.clear()
	_showing = &""
	for id: Variant in data.get("done", []):
		_done[StringName(str(id))] = true
	for id: Variant in data.get("completed", []):
		_completed[StringName(str(id))] = true
		_done[StringName(str(id))] = true
	var facts: Variant = data.get("facts", {})
	if facts is Dictionary:
		for fact: Variant in facts:
			_facts[StringName(str(fact))] = int(facts[fact])
	_seq = 0
	for order: int in _facts.values():
		_seq = maxi(_seq, order + 1)


## Completes every step whose facts are met, even if its help was dismissed before
## (the step still counts for the registry). Returns the helps closed just now.
func _complete_satisfied() -> Array[StringName]:
	var closed: Array[StringName] = []
	for rule: Dictionary in RULES:
		var id: StringName = rule.id
		if _completed.has(id) or not _is_unlocked(rule) or not _is_complete(rule):
			continue
		_completed[id] = true
		if not _done.has(id):
			_done[id] = true
			closed.append(id)
		_queue.erase(id)
		complete_requested.emit(id)
		step_completed.emit(id)
		if rule.has("follow_up"):
			follow_up_requested.emit(rule.follow_up)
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
	var since: int = _unlocked_at(rule)
	for fact: StringName in rule.get("complete_any", []):
		if _facts.get(fact, -1) > since:
			return true
	var all_of: Array = rule.get("complete_all", [])
	if all_of.is_empty():
		return false
	for fact: StringName in all_of:
		if _facts.get(fact, -1) <= since:
			return false
	return true


## Order of the fact that unlocked the rule (-1 if it was never locked).
func _unlocked_at(rule: Dictionary) -> int:
	var since: int = -1
	for fact: StringName in rule.get("requires", []):
		since = maxi(since, _facts.get(fact, -1))
	var needed: StringName = rule.get("min_stage", &"freelancer")
	if needed != &"freelancer":
		since = maxi(since, _facts.get(StringName("stage_" + needed), -1))
	return since


## Current company stage, from the facts (so it is kept in the save).
func get_stage() -> StringName:
	if _facts.has(&"stage_enterprise"):
		return &"enterprise"
	if _facts.has(&"stage_startup"):
		return &"startup"
	return &"freelancer"


func _is_unlocked(rule: Dictionary) -> bool:
	for fact: StringName in rule.get("requires", []):
		if not _facts.has(fact):
			return false
	var needed: StringName = rule.get("min_stage", &"freelancer")
	return STAGES.find(get_stage()) >= STAGES.find(needed)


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
