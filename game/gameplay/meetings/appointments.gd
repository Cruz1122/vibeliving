class_name Appointments
extends RefCounted
## Acquisition appointments for one save. Not daily meetings.
##
## Accepting an offer schedules the meeting on a later day at 09:00. The cap is
## the stage at accept time: 3 freelancer, 3 startup, 5 enterprise. Sleep that
## ends the appointment day loses a meeting that is still scheduled.

const STATE_SCHEDULED: StringName = &"scheduled"
const STATE_IN_PROGRESS: StringName = &"in_progress"
const STATE_RESOLVED: StringName = &"resolved"
const STATE_LOST: StringName = &"lost"
const HOUR: int = 9
## Appointment contexts: an acquisition meeting opens the project; a recovery
## meeting resolves a late project (CON-021, OQ-10).
const CONTEXT_ACQUISITION: StringName = &"acquisition"
const CONTEXT_RECOVERY: StringName = &"recovery"
const CONTEXTS: Array[StringName] = [CONTEXT_ACQUISITION, CONTEXT_RECOVERY]
const CAPS: Dictionary = {
	&"freelancer": 3,
	&"startup": 3,
	&"enterprise": 5,
}

var _items: Dictionary[StringName, Dictionary] = {}
var _order: Array[StringName] = []
var _interrupted_on_load: Array[StringName] = []


func schedule(contract_id: StringName, accept_day: int, stage: StringName) -> int:
	if contract_id == &"" or accept_day < 1 or _items.has(contract_id):
		return -1
	var cap := int(CAPS.get(stage, 1))
	var day := accept_day + 1
	while _occupants(day) >= cap:
		day += 1
	_items[contract_id] = {
		"day": day,
		"state": STATE_SCHEDULED,
		"next_phrase": 0,
		"hits": [],
		"context": CONTEXT_ACQUISITION,
	}
	_order.append(contract_id)
	return day


## Books a recovery meeting for a late project on [param day], without the
## acquisition cap. A project that was already worked carries its resolved
## acquisition appointment, and a recovery meeting that was missed is lost; both
## give way to the new booking. Returns the booked day, or -1 for an empty id, a
## past day or a contract whose appointment is still scheduled or running.
func schedule_recovery(contract_id: StringName, day: int) -> int:
	if contract_id == &"" or day < 1:
		return -1
	if _items.has(contract_id):
		if get_state(contract_id) not in [STATE_RESOLVED, STATE_LOST]:
			return -1
		_order.erase(contract_id)
	_items[contract_id] = {
		"day": day,
		"state": STATE_SCHEDULED,
		"next_phrase": 0,
		"hits": [],
		"context": CONTEXT_RECOVERY,
	}
	_order.append(contract_id)
	return day


## Drops an appointment that is still scheduled so its slot can be booked again.
## A running or finished meeting stays on record.
func cancel(contract_id: StringName) -> bool:
	if get_state(contract_id) != STATE_SCHEDULED:
		return false
	_items.erase(contract_id)
	_order.erase(contract_id)
	return true


func get_day(contract_id: StringName) -> int:
	var item: Dictionary = _items.get(contract_id, {})
	return int(item.get("day", -1))


func get_state(contract_id: StringName) -> StringName:
	var item: Dictionary = _items.get(contract_id, {})
	return item.get("state", &"")


## Meeting context of the appointment: acquisition (the default, also for a
## save written before recovery existed) or recovery.
func get_context(contract_id: StringName) -> StringName:
	var item: Dictionary = _items.get(contract_id, {})
	return item.get("context", CONTEXT_ACQUISITION)


## Includes resolved and missed appointments: the offer was already accepted.
func has_booked_meeting() -> bool:
	return not _items.is_empty()


func has_scheduled_on(day: int) -> bool:
	for contract_id: StringName in _order:
		var item: Dictionary = _items[contract_id]
		if int(item["day"]) == day and item["state"] == STATE_SCHEDULED:
			return true
	return false


## Appointments whose day just ended and that were never started.
func lose_expired(new_day: int) -> Array[StringName]:
	var lost: Array[StringName] = []
	for contract_id: StringName in _order:
		var item: Dictionary = _items[contract_id]
		if int(item["day"]) == new_day - 1 and item["state"] == STATE_SCHEDULED:
			item["state"] = STATE_LOST
			lost.append(contract_id)
	return lost


func due(day: int, hour: int) -> Array[StringName]:
	var ready: Array[StringName] = []
	if hour < HOUR:
		return ready
	for contract_id: StringName in _order:
		var item: Dictionary = _items[contract_id]
		if int(item["day"]) == day and item["state"] == STATE_SCHEDULED:
			ready.append(contract_id)
	return ready


func begin(contract_id: StringName) -> bool:
	var item: Dictionary = _items.get(contract_id, {})
	if item.is_empty() or item["state"] != STATE_SCHEDULED:
		return false
	for earlier: StringName in _order:
		if earlier == contract_id:
			break
		var other: Dictionary = _items[earlier]
		if int(other["day"]) == int(item["day"]) and other["state"] == STATE_SCHEDULED:
			return false
		if other["state"] == STATE_IN_PROGRESS:
			return false
	item["state"] = STATE_IN_PROGRESS
	return true


func retry(contract_id: StringName) -> void:
	if get_state(contract_id) == STATE_IN_PROGRESS:
		var item := _items[contract_id]
		item["state"] = STATE_SCHEDULED
		item["next_phrase"] = 0
		item["hits"] = []


func retry_interrupted(current_day: int) -> void:
	for contract_id: StringName in _order:
		var interrupted := get_state(contract_id) == STATE_IN_PROGRESS \
				or (_interrupted_on_load.has(contract_id) and get_state(contract_id) == STATE_SCHEDULED)
		if interrupted:
			_items[contract_id]["day"] = maxi(get_day(contract_id), current_day)
			retry(contract_id)
	_interrupted_on_load.clear()


func note_phrase(contract_id: StringName, hit: bool) -> void:
	var item: Dictionary = _items.get(contract_id, {})
	if item.is_empty() or item["state"] != STATE_IN_PROGRESS:
		return
	var hits: Array = item["hits"]
	hits.append(hit)
	item["next_phrase"] = hits.size()


func finish(contract_id: StringName) -> void:
	var item: Dictionary = _items.get(contract_id, {})
	if item.is_empty():
		return
	item["state"] = STATE_RESOLVED


func to_save() -> Dictionary:
	var rows: Array[Dictionary] = []
	for contract_id: StringName in _order:
		var item: Dictionary = _items[contract_id]
		rows.append({
			"contract_id": contract_id,
			"day": int(item["day"]),
			"state": item["state"],
			"next_phrase": int(item["next_phrase"]),
			"hits": item["hits"].duplicate(),
			"context": item.get("context", CONTEXT_ACQUISITION),
		})
	return {"appointments": rows}


func from_save(data: Dictionary) -> bool:
	if data.size() != 1 or typeof(data.get("appointments")) != TYPE_ARRAY:
		push_warning("Appointments: save rejected")
		return false
	var items: Dictionary[StringName, Dictionary] = {}
	var order: Array[StringName] = []
	for row: Variant in data["appointments"]:
		if typeof(row) != TYPE_DICTIONARY:
			return false
		var contract_id: StringName = row.get("contract_id", &"")
		var state: StringName = row.get("state", &"")
		if contract_id == &"" or state not in [STATE_SCHEDULED, STATE_IN_PROGRESS, STATE_RESOLVED, STATE_LOST]:
			return false
		# A save written before recovery existed carries no context; it is an
		# acquisition meeting.
		var context: StringName = row.get("context", CONTEXT_ACQUISITION)
		if context not in CONTEXTS:
			return false
		items[contract_id] = {
			"day": int(row.get("day", -1)),
			"state": state,
			"next_phrase": int(row.get("next_phrase", 0)),
			"hits": row.get("hits", []),
			"context": context,
		}
		order.append(contract_id)
	_items = items
	_order = order
	# A meeting that was running when the game closed never resumes: put it back
	# on the agenda so it cannot hold the later appointments of the day. The
	# session still moves it to the loaded day through retry_interrupted().
	_interrupted_on_load.clear()
	for contract_id: StringName in _order:
		if get_state(contract_id) == STATE_IN_PROGRESS:
			_interrupted_on_load.append(contract_id)
			retry(contract_id)
	return true


func _occupants(day: int) -> int:
	var count := 0
	for item: Dictionary in _items.values():
		if int(item["day"]) == day and item["state"] in [STATE_SCHEDULED, STATE_IN_PROGRESS]:
			count += 1
	return count
