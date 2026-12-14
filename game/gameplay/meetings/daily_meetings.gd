class_name DailyMeetings
extends RefCounted
## Daily project meetings for one save game (#162, ASE-023..ASE-025).
##
## From Startup, the 09:00 clock reading publishes one pending meeting per active
## project and the 13:00 reading expires the ones still pending. Freelancer
## publishes none. Each meeting belongs to exactly one project.
##
## The player can attend or skip a pending meeting. In Enterprise it can also be
## delegated to a coordination employee: each phrase hits with a probability
## equal to that employee's social skill, read from
## `employee["attributes"].get(&"social", 0.5)`. A skipped or expired meeting
## lowers the project quality by 3 and the client esteem by 1, once, and never
## improves anything.
##
## The module owns the schedule and the attendance state. It does not read input,
## draw the meeting, or own the contract catalog. Attending only marks the
## meeting; the app runs the normal meeting with [AserradorMeeting]. Delegation
## resolves that meeting here, so its daily phrase deltas commit without the
## player.

## Emitted at the 09:00 reading with the meetings of [param day] still pending.
signal meetings_generated(day: int, meetings: Array)

## Emitted after an accepted attendance state change.
signal meeting_changed(meeting_id: StringName, state: StringName)

## Emitted after a delegated meeting resolved and its phrase deltas were applied.
signal meeting_delegated(
	meeting_id: StringName,
	employee_id: StringName,
	result: StringName,
	hits: int,
	misses: int,
)

const STAGE_FREELANCER: StringName = &"freelancer"
const STAGE_STARTUP: StringName = &"startup"
const STAGE_ENTERPRISE: StringName = &"enterprise"
const STAGES: Array[StringName] = [STAGE_FREELANCER, STAGE_STARTUP, STAGE_ENTERPRISE]

const STATE_PENDING: StringName = &"pending"
const STATE_ATTENDED: StringName = &"attended"
const STATE_SKIPPED: StringName = &"skipped"
const STATE_DELEGATED: StringName = &"delegated"
const STATE_EXPIRED: StringName = &"expired"

const DEFAULT_PHRASE_BANK: AserradorPhraseBankData = preload(
	"res://game/content/aserrador/aserrador_phrases.tres"
)
const DEFAULT_CONFIG: Dictionary = {
	"open_hour": 9,
	"due_hour": 13,
	"skip_quality_delta": -3.0,
	"skip_esteem_delta": -1.0,
}
const WARNING_PREFIX: String = "DailyMeetings"
const EMPTY_ID: StringName = &""
const FIRST_DAY: int = 1
const OPEN_HOUR := 9
const DUE_HOUR := 13
const LAST_HOUR: int = 23
const DEFAULT_SOCIAL: float = 0.5
const DELEGATED_CONTEXT: StringName = AserradorRules.CONTEXT_DAILY
const QUALITY_CONDITION: StringName = &"quality"

const SAVE_FIELDS: Dictionary[String, int] = {
	"stage": TYPE_STRING_NAME,
	"generated_day": TYPE_INT,
	"expired_day": TYPE_INT,
	"meetings": TYPE_ARRAY,
}
const SAVE_MEETING_FIELDS: Dictionary[String, int] = {
	"id": TYPE_STRING_NAME,
	"project_id": TYPE_STRING_NAME,
	"client_id": TYPE_STRING_NAME,
	"day": TYPE_INT,
	"state": TYPE_STRING_NAME,
}
const SAVE_STATES: Array[StringName] = [
	STATE_PENDING, STATE_ATTENDED, STATE_SKIPPED, STATE_DELEGATED, STATE_EXPIRED,
]

var _contracts: ContractsState = null
var _company: Object = null
var _phrase_bank: AserradorPhraseBankData = null
var _config: Dictionary = {}
var _is_configured: bool = false
var _stage: StringName = STAGE_FREELANCER
var _meetings: Dictionary[StringName, DailyMeeting] = {}
var _order: Array[StringName] = []
var _generated_day: int = 0
var _expired_day: int = 0


## [param company] is the injected `CompanyState` (or a test double exposing
## `get_employees()`). [param phrase_bank] defaults to the approved content bank.
func _init(
	contracts: ContractsState,
	company: Object,
	phrase_bank: AserradorPhraseBankData = DEFAULT_PHRASE_BANK,
	config: Dictionary = {},
) -> void:
	_contracts = contracts
	_company = company
	_phrase_bank = phrase_bank
	_config = DEFAULT_CONFIG.duplicate(true)
	_config.merge(config, true)
	_is_configured = _validate_config()


## True when the injected config passed validation.
func is_configured() -> bool:
	return _is_configured


func get_stage() -> StringName:
	return _stage


## Moves the board to one of the three stages. Delegation needs Enterprise;
## Freelancer publishes no daily meetings.
func set_stage(stage: StringName) -> bool:
	if not STAGES.has(stage):
		push_warning("%s: unknown stage '%s'" % [WARNING_PREFIX, stage])
		return false
	_stage = stage
	return true


## Processes the clock reading of [param hour] on [param day].
##
## At 09:00 it publishes one pending meeting per active project (none in
## Freelancer) and at 13:00 it expires the pending ones. Repeating an hour
## changes nothing, and a jump past both readings does both once. Starting a new
## day expires any pending meeting left from the previous one first.
func advance_hour(day: int, hour: int) -> void:
	if not _is_configured:
		push_warning("%s: cannot schedule with an invalid config" % WARNING_PREFIX)
		return
	if day < FIRST_DAY or hour < 0 or hour > LAST_HOUR:
		push_warning("%s: invalid clock reading day %d hour %d" % [WARNING_PREFIX, day, hour])
		return
	if hour >= int(_config["open_hour"]) and _generated_day != day:
		if _generated_day > 0:
			expire_before(day)
		_meetings.clear()
		_order.clear()
		_generated_day = day
		_expired_day = 0
		if _stage == STAGE_STARTUP or _stage == STAGE_ENTERPRISE:
			_publish_day(day)
		meetings_generated.emit(day, get_pending_meetings())
	if hour >= int(_config["due_hour"]) and _expired_day != day:
		_expired_day = day
		expire_pending()


## Meetings published for the current day, in project order.
func get_meetings() -> Array[DailyMeeting]:
	var result: Array[DailyMeeting] = []
	for meeting_id: StringName in _order:
		result.append(_meetings[meeting_id])
	return result


## Pending meetings in project order.
func get_pending_meetings() -> Array[DailyMeeting]:
	var result: Array[DailyMeeting] = []
	for meeting_id: StringName in _order:
		var meeting: DailyMeeting = _meetings[meeting_id]
		if meeting.get_state() == STATE_PENDING:
			result.append(meeting)
	return result


func get_meeting(meeting_id: StringName) -> DailyMeeting:
	return _meetings.get(meeting_id)


## Marks a pending meeting as attended. Returns false when the meeting does not
## exist or is no longer pending: with no pending event, no meeting starts.
func attend(meeting_id: StringName) -> bool:
	var meeting: DailyMeeting = _require_pending(meeting_id)
	if meeting == null:
		return false
	_set_state(meeting, STATE_ATTENDED)
	return true


## One in-person meeting covers the office's pending agenda. If all projects
## finished before the team sat down, the staff can still hold their daily; that
## meeting is a detached object. Nothing is recorded until [method attend_team],
## so a gathering that never starts leaves the board as it was.
func team_meeting(day: int, hour: int) -> DailyMeeting:
	if _stage == STAGE_FREELANCER or hour < int(_config["open_hour"]) or hour >= int(_config["due_hour"]):
		return null
	advance_hour(day, hour)
	if is_team_meeting_done(day):
		return null
	var agenda := _team_agenda(day)
	if not agenda.is_empty():
		return agenda[0]
	return DailyMeeting.new(_team_meeting_id(day), EMPTY_ID, EMPTY_ID, day)


## Projects whose daily is still pending on [param day] and that a team meeting
## would cover, in project order. The one table meeting applies to all of them.
func get_team_project_ids(day: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for meeting: DailyMeeting in _team_agenda(day):
		ids.append(meeting.get_project_id())
	return ids


## True when the team daily of [param day] has nothing left to do: a meeting was
## attended and no project is waiting. Attending one project from Crews leaves
## the table daily open for the others.
func is_team_meeting_done(day: int) -> bool:
	var attended := false
	for meeting: DailyMeeting in get_meetings():
		if meeting.get_day() == day and meeting.get_state() == STATE_ATTENDED:
			attended = true
	return attended and _team_agenda(day).is_empty()


## Marks the team daily attended: every pending meeting of [param day], or, when
## no project was waiting, one synthetic meeting that records that the staff met.
func attend_team(day: int) -> void:
	var attended := false
	for meeting: DailyMeeting in get_pending_meetings():
		if meeting.get_day() == day:
			attended = attend(meeting.get_id()) or attended
	var id := _team_meeting_id(day)
	if attended or _meetings.has(id):
		return
	var synthetic := DailyMeeting.new(id, EMPTY_ID, EMPTY_ID, day)
	_meetings[id] = synthetic
	_order.append(id)
	_set_state(synthetic, STATE_ATTENDED)


## Skips a pending meeting: the project loses [code]skip_quality_delta[/code] and
## its client loses [code]skip_esteem_delta[/code], once. Nothing improves.
func skip(meeting_id: StringName) -> bool:
	var meeting: DailyMeeting = _require_pending(meeting_id)
	if meeting == null:
		return false
	_apply_absence(meeting)
	_set_state(meeting, STATE_SKIPPED)
	return true


## Publishes the active projects for [param day] without consuming that day's
## 09:00 reading. A meeting of a later day stays pending through the sleep that
## begins it. Already listed projects are left as they are.
func schedule_for_day(day: int) -> void:
	if not _is_configured or day < FIRST_DAY:
		push_warning("%s: cannot schedule day %d" % [WARNING_PREFIX, day])
		return
	if _stage != STAGE_STARTUP and _stage != STAGE_ENTERPRISE:
		return
	var listed: Dictionary[StringName, bool] = {}
	for meeting: DailyMeeting in get_meetings():
		if meeting.get_day() == day:
			listed[meeting.get_project_id()] = true
	var added := false
	for project_id: StringName in _contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE):
		if listed.has(project_id):
			continue
		var meeting_id := StringName("daily_%d_%s" % [day, project_id])
		if _meetings.has(meeting_id):
			continue
		var meeting := DailyMeeting.new(
			meeting_id, project_id, _contracts.get_client_id(project_id), day
		)
		_meetings[meeting_id] = meeting
		_order.append(meeting_id)
		added = true
	if added:
		meetings_generated.emit(day, get_pending_meetings())


## Expires every pending meeting once, applying the skip consequences. Returns
## how many meetings expired.
func expire_pending() -> int:
	var expired: int = 0
	for meeting_id: StringName in _order:
		var meeting: DailyMeeting = _meetings[meeting_id]
		if meeting.get_state() != STATE_PENDING:
			continue
		_apply_absence(meeting)
		_set_state(meeting, STATE_EXPIRED)
		expired += 1
	return expired


## Expires pending meetings from before [param day]. A meeting of [param day]
## stays pending, so the sleep that starts that morning does not charge it.
func expire_before(day: int) -> int:
	var expired := 0
	for meeting_id: StringName in _order:
		var meeting: DailyMeeting = _meetings[meeting_id]
		if meeting.get_state() != STATE_PENDING or meeting.get_day() >= day:
			continue
		_apply_absence(meeting)
		_set_state(meeting, STATE_EXPIRED)
		expired += 1
	return expired


## Delegates a pending meeting to [param employee_id] in Enterprise.
##
## Each daily phrase hits with a probability equal to the employee social skill
## (`attributes.social`, default 0.5, clamped to 0..1). The delegated meeting is
## resolved through [AserradorMeeting], so its phrase deltas commit to that one
## project. Returns the typed outcome, or null when the stage is not Enterprise,
## the meeting is not pending, the employee is unknown, or the daily bank cannot
## run the meeting.
func delegate(meeting_id: StringName, employee_id: StringName, seed: int = 0) -> DelegateOutcome:
	var meeting: DailyMeeting = _require_pending(meeting_id)
	if meeting == null:
		return null
	if _stage != STAGE_ENTERPRISE:
		push_warning("%s: only Enterprise delegates daily meetings" % WARNING_PREFIX)
		return null
	var employee: Dictionary = _find_employee(employee_id)
	if employee.is_empty():
		push_warning("%s: unknown employee '%s'" % [WARNING_PREFIX, employee_id])
		return null
	if _phrase_bank == null:
		push_warning("%s: delegation needs the daily phrase bank" % WARNING_PREFIX)
		return null
	var session: AserradorMeeting = AserradorMeeting.new(_contracts, _phrase_bank)
	var session_id: StringName = StringName("delegated:%s" % meeting_id)
	if not session.start(session_id, meeting.get_project_id(), DELEGATED_CONTEXT, seed):
		return null
	var social: float = _social_of(employee)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(seed) * 1000003 + meeting.get_day() * 7919 + String(meeting_id).hash()
	var hits: int = 0
	for index: int in session.get_phrase_count():
		var hit: bool = rng.randf() < social
		session.resolve_phrase(index, hit)
		if hit:
			hits += 1
	var result: StringName = session.close()
	var misses: int = session.get_phrase_count() - hits
	_set_state(meeting, STATE_DELEGATED)
	meeting_delegated.emit(meeting_id, employee_id, result, hits, misses)
	return DelegateOutcome.new(meeting_id, employee_id, result, hits, misses)


# --- Save (core_save.md) ---


## Save provider: the stage, the days already published and expired, and the
## meetings of the current day with their state.
func to_save() -> Dictionary:
	var meetings: Array[Dictionary] = []
	for meeting: DailyMeeting in get_meetings():
		meetings.append({
			"id": meeting.get_id(),
			"project_id": meeting.get_project_id(),
			"client_id": meeting.get_client_id(),
			"day": meeting.get_day(),
			"state": meeting.get_state(),
		})
	return {
		"stage": _stage,
		"generated_day": _generated_day,
		"expired_day": _expired_day,
		"meetings": meetings,
	}


## Replaces the board with [param data] from `to_save()`. Applies no absence and
## emits nothing, so a load never charges a skipped meeting twice. A meeting left
## pending is still expired by the next clock reading. Returns false and changes
## nothing for malformed data.
func from_save(data: Dictionary) -> bool:
	if not _has_fields(data, SAVE_FIELDS):
		return _reject_save("wrong fields")
	var generated_day: int = data["generated_day"]
	var expired_day: int = data["expired_day"]
	if not STAGES.has(data["stage"]) or generated_day < 0 or (expired_day != 0 and expired_day != generated_day):
		return _reject_save("stage or days out of range")
	var meetings: Dictionary[StringName, DailyMeeting] = {}
	var order: Array[StringName] = []
	for record: Variant in data["meetings"]:
		if not _has_fields(record, SAVE_MEETING_FIELDS):
			return _reject_save("invalid meeting %s" % [record])
		var meeting_id: StringName = record["id"]
		var state: StringName = record["state"]
		var meeting_day: int = int(record["day"])
		var team_meeting_id := StringName("daily_team_%d" % meeting_day)
		if meeting_id == EMPTY_ID or (record["project_id"] == EMPTY_ID and meeting_id != team_meeting_id) or meetings.has(meeting_id):
			return _reject_save("meeting '%s' has no id, no project or a repeated id" % meeting_id)
		var scheduled_ahead: bool = meeting_day == generated_day + 1
		if (meeting_day != generated_day and not scheduled_ahead) or not SAVE_STATES.has(state):
			return _reject_save("meeting '%s' has another day or an unknown state" % meeting_id)
		if state == STATE_PENDING and meeting_day == generated_day and expired_day == generated_day:
			return _reject_save("meeting '%s' is pending after its due hour" % meeting_id)
		var meeting: DailyMeeting = DailyMeeting.new(
			meeting_id, record["project_id"], record["client_id"], record["day"]
		)
		meeting._set_state(state)
		meetings[meeting_id] = meeting
		order.append(meeting_id)
	_stage = data["stage"]
	_generated_day = generated_day
	_expired_day = expired_day
	_meetings = meetings
	_order = order
	return true


static func _has_fields(record: Variant, fields: Dictionary[String, int]) -> bool:
	if not (record is Dictionary) or record.size() != fields.size():
		return false
	for key: String in fields:
		if not record.has(key) or typeof(record[key]) != fields[key]:
			return false
	return true


func _reject_save(reason: String) -> bool:
	push_warning("%s: save section rejected: %s" % [WARNING_PREFIX, reason])
	return false


func _publish_day(day: int) -> void:
	for project_id: StringName in _contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE):
		var meeting_id: StringName = StringName("daily_%d_%s" % [day, project_id])
		var meeting: DailyMeeting = DailyMeeting.new(
			meeting_id,
			project_id,
			_contracts.get_client_id(project_id),
			day,
		)
		_meetings[meeting_id] = meeting
		_order.append(meeting_id)


func _team_agenda(day: int) -> Array[DailyMeeting]:
	var agenda: Array[DailyMeeting] = []
	for meeting: DailyMeeting in get_pending_meetings():
		var status := _contracts.get_status(meeting.get_project_id())
		if meeting.get_day() == day and status in [
			ContractsState.STATUS_ACTIVE, ContractsState.STATUS_READY, ContractsState.STATUS_LATE,
		]:
			agenda.append(meeting)
	return agenda


func _team_meeting_id(day: int) -> StringName:
	return StringName("daily_team_%d" % day)


func _require_pending(meeting_id: StringName) -> DailyMeeting:
	var meeting: DailyMeeting = _meetings.get(meeting_id)
	if meeting == null:
		return null
	if meeting.get_state() != STATE_PENDING:
		return null
	return meeting


func _apply_absence(meeting: DailyMeeting) -> void:
	var project_id: StringName = meeting.get_project_id()
	if project_id == EMPTY_ID:
		return
	_contracts.apply_negotiated_change(
		project_id, QUALITY_CONDITION, float(_config["skip_quality_delta"])
	)
	var client_id: StringName = _contracts.get_client_id(project_id)
	if client_id != EMPTY_ID:
		_contracts.get_clients().adjust_esteem(client_id, float(_config["skip_esteem_delta"]))


func _set_state(meeting: DailyMeeting, state: StringName) -> void:
	meeting._set_state(state)
	meeting_changed.emit(meeting.get_id(), state)


func _find_employee(employee_id: StringName) -> Dictionary:
	if _company == null or not _company.has_method(&"get_employees"):
		return {}
	for entry: Variant in _company.get_employees():
		if entry is Dictionary and StringName(entry.get("id", EMPTY_ID)) == employee_id:
			return entry
	return {}


## Reads `attributes.social`. CompanyState publishes it on the 0–100 scale;
## a value already inside 0–1 is a probability and stays as it is.
static func _social_of(employee: Dictionary) -> float:
	var attributes: Dictionary = employee.get("attributes", {})
	var value: Variant = attributes.get(&"social", attributes.get("social", DEFAULT_SOCIAL))
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return DEFAULT_SOCIAL
	var social: float = float(value)
	if not is_finite(social):
		return DEFAULT_SOCIAL
	if social > 1.0:
		social /= 100.0
	return clampf(social, 0.0, 1.0)


func _validate_config() -> bool:
	if _contracts == null:
		push_warning("%s: the board needs contracts" % WARNING_PREFIX)
		return false
	var open_hour: int = int(_config["open_hour"])
	var due_hour: int = int(_config["due_hour"])
	if open_hour < 0 or due_hour > LAST_HOUR or open_hour >= due_hour:
		push_warning("%s: open and due hours must be a valid range" % WARNING_PREFIX)
		return false
	if float(_config["skip_quality_delta"]) > 0.0:
		push_warning("%s: skip_quality_delta cannot be positive" % WARNING_PREFIX)
		return false
	if float(_config["skip_esteem_delta"]) > 0.0:
		push_warning("%s: skip_esteem_delta cannot be positive" % WARNING_PREFIX)
		return false
	return true


## One daily meeting of one project.
class DailyMeeting extends RefCounted:
	var _id: StringName
	var _project_id: StringName
	var _client_id: StringName
	var _day: int
	var _state: StringName

	func _init(
		meeting_id: StringName,
		project_id: StringName,
		client_id: StringName,
		day: int,
	) -> void:
		_id = meeting_id
		_project_id = project_id
		_client_id = client_id
		_day = day
		_state = STATE_PENDING

	func get_id() -> StringName:
		return _id

	func get_project_id() -> StringName:
		return _project_id

	func get_client_id() -> StringName:
		return _client_id

	func get_day() -> int:
		return _day

	func get_state() -> StringName:
		return _state

	func is_pending() -> bool:
		return _state == STATE_PENDING

	func _set_state(state: StringName) -> void:
		_state = state


## Result of a delegated meeting.
class DelegateOutcome extends RefCounted:
	var _meeting_id: StringName
	var _employee_id: StringName
	var _result: StringName
	var _hits: int
	var _misses: int

	func _init(
		meeting_id: StringName,
		employee_id: StringName,
		result: StringName,
		hits: int,
		misses: int,
	) -> void:
		_meeting_id = meeting_id
		_employee_id = employee_id
		_result = result
		_hits = hits
		_misses = misses

	func get_meeting_id() -> StringName:
		return _meeting_id

	func get_employee_id() -> StringName:
		return _employee_id

	func get_result() -> StringName:
		return _result

	func get_hits() -> int:
		return _hits

	func get_misses() -> int:
		return _misses
