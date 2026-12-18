class_name OfferLedger
extends RefCounted
## What OfferBoard must remember across a reload of the same day (T-511): the next
## offer index of each day, so generated ids never collide with saved offers, and the
## last day each client answered an outreach (one answer per client and day, OQ-08).
##
## It also keeps today's client of the day and the state of the street encounter, so
## a reload or a stage change (which builds a new board) neither loses the client nor
## lets them offer twice (CON-007, T-526).
##
## The save section is optional: SaveService leaves a fresh ledger in place when a
## save (v1.0.0) has no such section, so it starts empty. The two client keys are
## optional inside the section too: a section without them (T-511 saves) loads with
## no client and no encounter.

const SAVE_KEY_INDEX: String = "next_index"
const SAVE_KEY_OUTREACH: String = "outreach"
const SAVE_KEY_CLIENT_OF_DAY: String = "client_of_day"
const SAVE_KEY_STREET: String = "street_encounter"
const WARNING_PREFIX: String = "OfferLedger"

var _next_index_by_day: Dictionary[int, int] = {}
var _outreach_days: Dictionary[StringName, int] = {}
var _client_of_day: Dictionary = {}
var _street: Dictionary = {}


## Reserves [param count] offer indexes on [param day] and returns the first. Older
## days are dropped: offer ids only need to be unique within their day.
func take_indexes(day: int, count: int) -> int:
	var start: int = int(_next_index_by_day.get(day, 0))
	for old_day: int in _next_index_by_day.keys():
		if old_day < day:
			_next_index_by_day.erase(old_day)
	_next_index_by_day[day] = start + count
	return start


func answered_outreach_on(client_id: StringName, day: int) -> bool:
	return _outreach_days.get(client_id, 0) == day


func record_outreach(client_id: StringName, day: int) -> void:
	_outreach_days[client_id] = day


## The last client of the day the board published: {client_id, display_name, day,
## start_hour, end_hour}, or {} before any.
func get_client_of_day() -> Dictionary:
	return _client_of_day.duplicate()


func set_client_of_day(client: Dictionary) -> void:
	_client_of_day = client.duplicate()


## What happened with the street client on [param day]: {day, offer_id, done}, or {}
## when nothing was recorded for that day. [code]done[/code] means the encounter ended
## (offer accepted or declined) and the client must not come back that day.
func get_street_encounter(day: int) -> Dictionary:
	return _street.duplicate() if int(_street.get("day", 0)) == day else {}


func record_street_encounter(day: int, offer_id: StringName, done: bool) -> void:
	_street = {"day": day, "offer_id": offer_id, "done": done}


## The client keys are written only once there is something to keep, so a ledger
## nothing touched saves exactly what a v1.0.0 build would.
func to_save() -> Dictionary:
	var data := {SAVE_KEY_INDEX: _next_index_by_day.duplicate(), SAVE_KEY_OUTREACH: _outreach_days.duplicate()}
	if not _client_of_day.is_empty():
		data[SAVE_KEY_CLIENT_OF_DAY] = _client_of_day.duplicate()
	if not _street.is_empty():
		data[SAVE_KEY_STREET] = _street.duplicate()
	return data


## The index and outreach keys are required, like every save section; they hold
## day >= 1 and index >= 0 values. The client keys are optional and fall back to
## empty when absent or malformed, so a v1.0.0 or T-511 save still loads.
func from_save(data: Dictionary) -> bool:
	var indexes: Dictionary[int, int] = {}
	var outreach: Dictionary[StringName, int] = {}
	var saved_indexes: Variant = data.get(SAVE_KEY_INDEX)
	var saved_outreach: Variant = data.get(SAVE_KEY_OUTREACH)
	if not saved_indexes is Dictionary or not saved_outreach is Dictionary:
		return _reject("expected '%s' and '%s' dictionaries" % [SAVE_KEY_INDEX, SAVE_KEY_OUTREACH])
	for day: Variant in saved_indexes:
		var index: Variant = saved_indexes[day]
		if typeof(day) != TYPE_INT or typeof(index) != TYPE_INT or day < 1 or index < 0:
			return _reject("offer indexes must be int day >= 1 -> int >= 0")
		indexes[day] = index
	for client_id: Variant in saved_outreach:
		var day: Variant = saved_outreach[client_id]
		if typeof(client_id) != TYPE_STRING_NAME or client_id == &"" or typeof(day) != TYPE_INT or day < 1:
			return _reject("outreach days must be StringName -> int day >= 1")
		outreach[client_id] = day
	_next_index_by_day = indexes
	_outreach_days = outreach
	_client_of_day = _read_client_of_day(data.get(SAVE_KEY_CLIENT_OF_DAY))
	_street = _read_street(data.get(SAVE_KEY_STREET))
	return true


func _read_client_of_day(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var client: Dictionary = raw
	var client_id := StringName(str(client.get("client_id", "")))
	var day := int(client.get("day", 0))
	var start_hour := int(client.get("start_hour", -1))
	var end_hour := int(client.get("end_hour", -1))
	if client_id == &"" or day < 1 or start_hour < 0 or end_hour > 24 or start_hour >= end_hour:
		return {}
	return {
		"client_id": client_id,
		"display_name": str(client.get("display_name", "")),
		"day": day,
		"start_hour": start_hour,
		"end_hour": end_hour,
	}


func _read_street(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var street: Dictionary = raw
	var day := int(street.get("day", 0))
	if day < 1:
		return {}
	return {"day": day, "offer_id": StringName(str(street.get("offer_id", ""))), "done": bool(street.get("done", false))}


func _reject(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false
