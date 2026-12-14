class_name OfferLedger
extends RefCounted
## What OfferBoard must remember across a reload of the same day (T-511): the next
## offer index of each day, so generated ids never collide with saved offers, and the
## last day each client answered an outreach (one answer per client and day, OQ-08).
##
## The save section is optional: SaveService leaves a fresh ledger in place when a
## save (v1.0.0) has no such section, so it starts empty.

const SAVE_KEY_INDEX: String = "next_index"
const SAVE_KEY_OUTREACH: String = "outreach"
const WARNING_PREFIX: String = "OfferLedger"

var _next_index_by_day: Dictionary[int, int] = {}
var _outreach_days: Dictionary[StringName, int] = {}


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


func to_save() -> Dictionary:
	return {SAVE_KEY_INDEX: _next_index_by_day.duplicate(), SAVE_KEY_OUTREACH: _outreach_days.duplicate()}


## Both keys are required, like every save section; they hold day >= 1 and
## index >= 0 values.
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
	return true


func _reject(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false
