class_name UnexpectedEvents
extends RefCounted
## Unexpected events of one save game (CON-026, OQ-13, R2-27, #164).
##
## Rolls at most one event per day change from the configured first day, using
## the configured chance of the current company stage. The four events of the
## GDD are data: AI outage, employee absence, requirements change and
## connectivity. Each definition carries its own duration and effect values in
## [EventsConfigData].
##
## The module owns only the event schedule and the effect queries. It never
## draws a notice, reads input, uses the network or touches a real connector.
## Composition connects `GameClock.day_changed` / `hour_changed` to
## [method advance_day] / [method advance_hour] and forwards
## [signal event_started] / [signal event_ended] to the HUD.
##
## The injected collaborators are read through their public API only:
## [CompanyProgression] for the stage and its chance, [CompanyState] for
## stations and staff, [ContractsState] for active projects and [GameClock] for
## the timestamp of a start. None of them is modified by this module.

## Emitted once when an event starts. Listeners read the effect queries.
signal event_started(event_id: StringName)
## Emitted once when an event ends, after its duration elapsed.
signal event_ended(event_id: StringName)

const EVENT_AI_OUTAGE: StringName = &"ai_outage"
const EVENT_EMPLOYEE_ABSENCE: StringName = &"employee_absence"
const EVENT_REQUIREMENTS_CHANGE: StringName = &"requirements_change"
const EVENT_CONNECTIVITY: StringName = &"connectivity"
## The four canonical ids, in roll order. The HUD uses the same ids (#189).
const EVENT_IDS: Array[StringName] = [
	EVENT_AI_OUTAGE, EVENT_EMPLOYEE_ABSENCE, EVENT_REQUIREMENTS_CHANGE, EVENT_CONNECTIVITY,
]

const SERVICE_CREWS: StringName = &"crews"
const SERVICE_SCROLLTOK: StringName = &"scrolltok"

const NO_ID: StringName = &""
## No run seed set: `advance_day` keeps the injected RNG as it is.
const NO_SEED: int = -1
## Run seed of a save that predates it (v1.0.0), so such a save rolls the same
## events on every load.
const LEGACY_RUN_SEED: int = 0
## Same stride as `ScopeChanges`, so both modules derive one stream per day.
const RNG_SEED_STRIDE: int = 1000003
const FIRST_DAY: int = 1
const HOURS_PER_DAY: int = 24
## GDD 0-100 bar points per normalized [VitalsState] unit.
const BAR_SCALE: float = 100.0
const WARNING_PREFIX: String = "UnexpectedEvents"

const KEY_DATA: String = "data"
const KEY_REMAINING_HOURS: String = "remaining_hours"
const KEY_REMAINING_DAYS: String = "remaining_days"
const KEY_TARGET: String = "target"
const KEY_DETAIL: String = "detail"
const KEY_START_DAY: String = "start_day"
const KEY_START_HOUR: String = "start_hour"

const SAVE_KEY_LAST_DAY: String = "last_day"
const SAVE_KEY_ACTIVE: String = "active"
## Optional: v1.0.0 sections do not have it.
const SAVE_KEY_RUN_SEED: String = "run_seed"
const SAVE_EVENT_FIELDS: Dictionary[String, int] = {
	"id": TYPE_STRING_NAME,
	KEY_REMAINING_HOURS: TYPE_INT,
	KEY_REMAINING_DAYS: TYPE_INT,
	KEY_TARGET: TYPE_STRING_NAME,
	KEY_DETAIL: TYPE_STRING,
	KEY_START_DAY: TYPE_INT,
	KEY_START_HOUR: TYPE_INT,
}

var _config: EventsConfigData = null
var _clock: GameClock = null
var _progression: CompanyProgression = null
var _company: CompanyState = null
var _contracts: ContractsState = null
var _rng: RandomNumberGenerator = null
var _is_configured: bool = false
## Last day processed, so a replayed day change never rolls twice.
var _last_day: int = 0
## Seed of this run, [constant NO_SEED] until the session sets one. Saved.
var _run_seed: int = NO_SEED
## Active event id -> {data, remaining_hours, remaining_days, target, detail,
## start_day, start_hour}. Dictionary order is start order.
var _active: Dictionary[StringName, Dictionary] = {}


## [param config] is the balance data; [param clock], [param progression],
## [param company] and [param contracts] are injected collaborators. Tests seed
## [param rng] to replay the same rolls.
func _init(
	config: EventsConfigData,
	clock: GameClock,
	progression: CompanyProgression,
	company: CompanyState,
	contracts: ContractsState,
	rng: RandomNumberGenerator,
) -> void:
	_config = config
	_clock = clock
	_progression = progression
	_company = company
	_contracts = contracts
	_rng = rng
	_last_day = clock.get_day() if clock != null else 0
	_is_configured = _dependencies_valid() and _validate_config()


# --- Day and hour input ---


## Processes `GameClock.day_changed(day)`. Ends every hour-based event that still
## has hours left (sleeping or the day change closes them, each emitting
## [signal event_ended] once), ages the day-based events, then rolls the event of
## the new day. Days before the configured first day never roll. A repeated or
## earlier day changes nothing.
##
## With a run seed ([method set_run_seed]) the RNG is reseeded from the run seed
## and the day before the roll, so the same run and day always give the same
## event while two runs differ. Without one, the injected RNG is used as is.
func advance_day(day: int) -> void:
	if day < FIRST_DAY:
		_warn("day must be %d or more, got %d" % [FIRST_DAY, day])
		return
	if day <= _last_day:
		return
	_last_day = day
	_end_hour_events()
	_age_day_events()
	if not _is_configured or day < _config.first_day:
		return
	if _run_seed != NO_SEED:
		_rng.seed = _run_seed * RNG_SEED_STRIDE + day
	_roll_day()


## Processes `GameClock.hour_changed(hour)`. One call is one elapsed game hour,
## so an event of two hours ends on the second call. The hour is validated but
## the duration is counted in ticks, never in wall-clock time.
func advance_hour(hour: int) -> void:
	if hour < 0 or hour >= HOURS_PER_DAY:
		_warn("hour must be 0 to %d, got %d" % [HOURS_PER_DAY - 1, hour])
		return
	_age_hour_events()


# --- Public state ---


## Sets the seed that makes the daily roll vary per run and stay the same per run
## and day. A new game passes a random value; a load restores the saved one.
func set_run_seed(run_seed: int) -> void:
	_run_seed = run_seed if run_seed >= 0 else NO_SEED


func get_run_seed() -> int:
	return _run_seed


## True when the injected config and collaborators passed validation.
func is_configured() -> bool:
	return _is_configured


## First day whose change can roll an event.
func get_first_day() -> int:
	return _config.first_day if _config != null else FIRST_DAY


## Chance used by the next roll: 0.15 in Freelancer, 0.20 from Startup.
func get_daily_chance() -> float:
	if _config == null:
		return 0.0
	if _progression != null and _progression.has_reached(CompanyProgression.STAGE_STARTUP):
		return _config.later_chance
	return _config.freelancer_chance


## Events active now, in start order.
func get_active_events() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_active.keys())
	return ids


func is_event_active(event_id: StringName) -> bool:
	return _active.has(event_id)


## Hours left of an hour-based event, or 0 when it is inactive or day-based.
func get_remaining_hours(event_id: StringName) -> int:
	var record: Dictionary = _active.get(event_id, {})
	return 0 if record.is_empty() else int(record[KEY_REMAINING_HOURS])


## Days left of a day-based event, or 0 when it is inactive or hour-based.
func get_remaining_days(event_id: StringName) -> int:
	var record: Dictionary = _active.get(event_id, {})
	return 0 if record.is_empty() else int(record[KEY_REMAINING_DAYS])


## Stress the start of [param event_id] adds, normalized for [VitalsState]
## (0.05 is 5 points), or 0 when the event is inactive. Read it on
## [signal event_started]; a load restores events without that signal.
func get_start_stress(event_id: StringName) -> float:
	var record: Dictionary = _active.get(event_id, {})
	if record.is_empty():
		return 0.0
	var data: UnexpectedEventData = record[KEY_DATA]
	return data.start_stress_delta / BAR_SCALE


## Domain line for the HUD notice: the absent employee's name, or "".
func get_event_detail(event_id: StringName) -> String:
	var record: Dictionary = _active.get(event_id, {})
	return "" if record.is_empty() else String(record[KEY_DETAIL])


# --- Effects ---


## True while the AI outage is active: every station uses the contingency
## factor and every employee is idle.
func is_ai_outage_active() -> bool:
	return _active.has(EVENT_AI_OUTAGE)


## Work factor of [param station_id] now. It is the station's tool factor,
## except during the AI outage, when every station works at the contingency
## factor (tier 0) taken from the same content data as `CompanyState`.
func get_station_work_factor(station_id: StringName) -> float:
	if _company == null:
		_warn("get_station_work_factor needs a company")
		return 0.0
	var tier: int = _company.get_tool_tier(station_id)
	if tier < 0:
		_warn("unknown station '%s'" % station_id)
		return 0.0
	if is_ai_outage_active():
		tier = CompanyState.CONTINGENCY_TIER
	return CompanyState.TOOL_TIERS[tier].work_factor


## Employee chosen by the current absence, or `&""`.
func get_absent_employee_id() -> StringName:
	var record: Dictionary = _active.get(EVENT_EMPLOYEE_ABSENCE, {})
	return NO_ID if record.is_empty() else StringName(record[KEY_TARGET])


func is_employee_absent(employee_id: StringName) -> bool:
	return employee_id != NO_ID and employee_id == get_absent_employee_id()


## False for the absent employee and for every employee during the AI outage.
func can_employee_work(employee_id: StringName) -> bool:
	if is_employee_absent(employee_id):
		return false
	return not is_ai_outage_active()


## Project affected by the current requirements change, or `&""`.
func get_requirements_project_id() -> StringName:
	var record: Dictionary = _active.get(EVENT_REQUIREMENTS_CHANGE, {})
	return NO_ID if record.is_empty() else StringName(record[KEY_TARGET])


## Temporary quality modifier of [param project_id] now, or 0.0.
func get_project_quality_delta(project_id: StringName) -> float:
	if project_id == NO_ID or project_id != get_requirements_project_id():
		return 0.0
	var record: Dictionary = _active.get(EVENT_REQUIREMENTS_CHANGE, {})
	var data: UnexpectedEventData = record[KEY_DATA]
	return data.quality_delta


func has_extra_requirement(project_id: StringName) -> bool:
	return not is_zero_approx(get_project_quality_delta(project_id))


## Services stopped by the current connectivity event, or an empty array.
func get_blocked_services() -> Array[StringName]:
	var record: Dictionary = _active.get(EVENT_CONNECTIVITY, {})
	if record.is_empty():
		return []
	var data: UnexpectedEventData = record[KEY_DATA]
	var services: Array[StringName] = []
	services.assign(data.blocked_services)
	return services


## False for Crews and ScrollTok while the connectivity event is active.
func is_service_available(service_id: StringName) -> bool:
	return not get_blocked_services().has(service_id)


# --- Forced start (test build, CON-026 acceptance) ---


## Starts [param event_id] now, bypassing the day and the chance roll. It is the
## entry point of the headless test scene and of a debug build; the game itself
## only calls [method advance_day]. Returns false, emitting nothing, for an
## unknown or already active event, or when its target is missing.
func trigger_event(event_id: StringName) -> bool:
	if not _is_configured:
		return _warn("cannot start '%s' with an invalid config" % event_id)
	var data: UnexpectedEventData = _event_data(event_id)
	if data == null:
		return _warn("unknown event '%s'" % event_id)
	if _active.has(event_id):
		return _warn("event '%s' is already active" % event_id)
	if not _can_trigger(event_id):
		return _warn("event '%s' has no employee or active project to affect" % event_id)
	var target: StringName = NO_ID
	var detail: String = ""
	match event_id:
		EVENT_EMPLOYEE_ABSENCE:
			target = _pick_employee()
			detail = _employee_name(target)
		EVENT_REQUIREMENTS_CHANGE:
			target = _pick_active_project()
	if event_id in [EVENT_EMPLOYEE_ABSENCE, EVENT_REQUIREMENTS_CHANGE] and target == NO_ID:
		return _warn("event '%s' could not pick a target" % event_id)
	_active[event_id] = {
		KEY_DATA: data,
		KEY_REMAINING_HOURS: data.duration_hours,
		KEY_REMAINING_DAYS: data.duration_days,
		KEY_TARGET: target,
		KEY_DETAIL: detail,
		KEY_START_DAY: _clock.get_day(),
		KEY_START_HOUR: _clock.get_hour(),
	}
	event_started.emit(event_id)
	return true


# --- Save (core_save.md) ---


## Save provider: the last day processed and every active event in start order.
## Each event is saved by id; its effect values come back from the config.
func to_save() -> Dictionary:
	var active: Array[Dictionary] = []
	for event_id: StringName in _active:
		var record: Dictionary = _active[event_id]
		active.append({
			"id": event_id,
			KEY_REMAINING_HOURS: record[KEY_REMAINING_HOURS],
			KEY_REMAINING_DAYS: record[KEY_REMAINING_DAYS],
			KEY_TARGET: record[KEY_TARGET],
			KEY_DETAIL: record[KEY_DETAIL],
			KEY_START_DAY: record[KEY_START_DAY],
			KEY_START_HOUR: record[KEY_START_HOUR],
		})
	return {SAVE_KEY_LAST_DAY: _last_day, SAVE_KEY_ACTIVE: active, SAVE_KEY_RUN_SEED: _run_seed}


## Replaces the schedule with [param data] from `to_save()`. Emits neither
## start nor end, and the restored last day keeps the saved day from rolling
## again. Returns false and changes nothing for an invalid config, an unknown or
## repeated event, a time left outside its duration or a missing target.
func from_save(data: Dictionary) -> bool:
	if not _is_configured:
		return _warn("save rejected, the module has an invalid config")
	# "run_seed" came after v1.0.0: strip it before the strict field check and
	# fall back to the fixed legacy seed when it is missing.
	var run_seed: Variant = data.get(SAVE_KEY_RUN_SEED, LEGACY_RUN_SEED)
	if data.has(SAVE_KEY_RUN_SEED):
		data = data.duplicate()
		data.erase(SAVE_KEY_RUN_SEED)
	var last_day: Variant = data.get(SAVE_KEY_LAST_DAY)
	var saved: Variant = data.get(SAVE_KEY_ACTIVE)
	if typeof(run_seed) != TYPE_INT or run_seed < NO_SEED:
		return _warn("save rejected, invalid run seed")
	if data.size() != 2 or typeof(last_day) != TYPE_INT or last_day < 0 or not (saved is Array):
		return _warn("save rejected, wrong fields")
	var active: Dictionary[StringName, Dictionary] = {}
	for record: Variant in saved:
		if not _has_save_fields(record):
			return _warn("save rejected, invalid event %s" % [record])
		var event_id: StringName = record["id"]
		var data_entry: UnexpectedEventData = _event_data(event_id)
		if data_entry == null or active.has(event_id):
			return _warn("save rejected, unknown or repeated event '%s'" % event_id)
		if not _is_valid_saved_event(record, data_entry):
			return _warn("save rejected, event '%s' does not match its config" % event_id)
		active[event_id] = {
			KEY_DATA: data_entry,
			KEY_REMAINING_HOURS: record[KEY_REMAINING_HOURS],
			KEY_REMAINING_DAYS: record[KEY_REMAINING_DAYS],
			KEY_TARGET: record[KEY_TARGET],
			KEY_DETAIL: record[KEY_DETAIL],
			KEY_START_DAY: record[KEY_START_DAY],
			KEY_START_HOUR: record[KEY_START_HOUR],
		}
	_last_day = last_day
	_active = active
	_run_seed = run_seed
	return true


static func _has_save_fields(record: Variant) -> bool:
	if not (record is Dictionary) or record.size() != SAVE_EVENT_FIELDS.size():
		return false
	for key: String in SAVE_EVENT_FIELDS:
		if not record.has(key) or typeof(record[key]) != SAVE_EVENT_FIELDS[key]:
			return false
	return true


## An event still active has time left in every dimension it lasts, at most its
## duration, and a target exactly when it affects an employee or a project.
static func _is_valid_saved_event(record: Dictionary, data: UnexpectedEventData) -> bool:
	if not _is_valid_time_left(record[KEY_REMAINING_HOURS], data.duration_hours):
		return false
	if not _is_valid_time_left(record[KEY_REMAINING_DAYS], data.duration_days):
		return false
	var needs_target: bool = data.id in [EVENT_EMPLOYEE_ABSENCE, EVENT_REQUIREMENTS_CHANGE]
	if needs_target == (record[KEY_TARGET] == NO_ID):
		return false
	return (
		record[KEY_START_DAY] >= FIRST_DAY
		and record[KEY_START_HOUR] >= 0
		and record[KEY_START_HOUR] < HOURS_PER_DAY
	)


static func _is_valid_time_left(remaining: int, duration: int) -> bool:
	if duration == 0:
		return remaining == 0
	return remaining >= 1 and remaining <= duration


# --- Rules ---


func _roll_day() -> void:
	if _rng.randf() >= get_daily_chance():
		return
	var eligible: Array[StringName] = _eligible_event_ids()
	if eligible.is_empty():
		return
	var index: int = _rng.randi_range(0, eligible.size() - 1)
	if not trigger_event(eligible[index]):
		_warn("the rolled event '%s' could not start" % eligible[index])


func _eligible_event_ids() -> Array[StringName]:
	var eligible: Array[StringName] = []
	for event_id: StringName in EVENT_IDS:
		if _event_data(event_id) != null and _can_trigger(event_id):
			eligible.append(event_id)
	return eligible


func _can_trigger(event_id: StringName) -> bool:
	match event_id:
		EVENT_EMPLOYEE_ABSENCE:
			return _company != null and not _company.get_employees().is_empty()
		EVENT_REQUIREMENTS_CHANGE:
			return _contracts != null and not _contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE).is_empty()
		_:
			return true


func _age_day_events() -> void:
	for event_id: StringName in get_active_events():
		var record: Dictionary = _active[event_id]
		var remaining: int = int(record[KEY_REMAINING_DAYS])
		if remaining <= 0:
			continue
		remaining -= 1
		record[KEY_REMAINING_DAYS] = remaining
		if remaining == 0:
			_end_event(event_id)


## An hour-based event never carries into the next day: the night ends it.
func _end_hour_events() -> void:
	for event_id: StringName in get_active_events():
		if int(_active[event_id][KEY_REMAINING_HOURS]) > 0:
			_end_event(event_id)


func _age_hour_events() -> void:
	for event_id: StringName in get_active_events():
		var record: Dictionary = _active[event_id]
		var remaining: int = int(record[KEY_REMAINING_HOURS])
		if remaining <= 0:
			continue
		remaining -= 1
		record[KEY_REMAINING_HOURS] = remaining
		if remaining == 0:
			_end_event(event_id)


func _end_event(event_id: StringName) -> void:
	_active.erase(event_id)
	event_ended.emit(event_id)


func _pick_employee() -> StringName:
	var employees: Array[Dictionary] = _company.get_employees()
	if employees.is_empty():
		return NO_ID
	return StringName(employees[_rng.randi_range(0, employees.size() - 1)]["id"])


func _pick_active_project() -> StringName:
	var active: Array[StringName] = _contracts.get_ids_with_status(ContractsState.STATUS_ACTIVE)
	if active.is_empty():
		return NO_ID
	return active[_rng.randi_range(0, active.size() - 1)]


func _employee_name(employee_id: StringName) -> String:
	for employee: Dictionary in _company.get_employees():
		if employee["id"] == employee_id:
			return String(employee["display_name"])
	return ""


func _event_data(event_id: StringName) -> UnexpectedEventData:
	if _config == null:
		return null
	for data: UnexpectedEventData in _config.events:
		if data != null and data.id == event_id:
			return data
	return null


# --- Validation ---


func _dependencies_valid() -> bool:
	if _config == null:
		return _warn("no EventsConfigData injected")
	if _clock == null:
		return _warn("no GameClock injected")
	if _progression == null:
		return _warn("no CompanyProgression injected")
	if _company == null:
		return _warn("no CompanyState injected")
	if _contracts == null:
		return _warn("no ContractsState injected")
	if _rng == null:
		return _warn("no RandomNumberGenerator injected")
	return true


func _validate_config() -> bool:
	if _config.first_day < FIRST_DAY:
		return _warn("first_day must be %d or more" % FIRST_DAY)
	if not _valid_chance(_config.freelancer_chance):
		return _warn("freelancer_chance must be within [0, 1]")
	if not _valid_chance(_config.later_chance):
		return _warn("later_chance must be within [0, 1]")
	if _config.events.size() != EVENT_IDS.size():
		return _warn("the config needs exactly the %d events" % EVENT_IDS.size())
	var seen: Dictionary[StringName, bool] = {}
	for data: UnexpectedEventData in _config.events:
		if data == null:
			return _warn("the config holds a null event")
		if not EVENT_IDS.has(data.id):
			return _warn("unknown event id '%s' in the config" % data.id)
		if seen.has(data.id):
			return _warn("duplicate event id '%s' in the config" % data.id)
		seen[data.id] = true
		if not _event_valid(data):
			return false
	for event_id: StringName in EVENT_IDS:
		if not seen.has(event_id):
			return _warn("the config is missing the event '%s'" % event_id)
	return true


func _event_valid(data: UnexpectedEventData) -> bool:
	if data.duration_hours < 0 or data.duration_days < 0:
		return _warn("event '%s' has a negative duration" % data.id)
	if not is_finite(data.quality_delta):
		return _warn("event '%s' has a non-finite quality_delta" % data.id)
	if not is_finite(data.start_stress_delta):
		return _warn("event '%s' has a non-finite start_stress_delta" % data.id)
	match data.id:
		EVENT_AI_OUTAGE:
			if data.duration_hours < 1 or data.duration_days != 0:
				return _warn("ai_outage needs hours and no days")
		EVENT_EMPLOYEE_ABSENCE:
			if data.duration_days < 1 or data.duration_hours != 0:
				return _warn("employee_absence needs days and no hours")
		EVENT_REQUIREMENTS_CHANGE:
			if data.duration_hours < 1 and data.duration_days < 1:
				return _warn("requirements_change needs a duration")
			if is_zero_approx(data.quality_delta):
				return _warn("requirements_change needs a quality_delta")
		EVENT_CONNECTIVITY:
			if data.duration_hours < 1 or data.duration_days != 0:
				return _warn("connectivity needs hours and no days")
			if data.blocked_services.is_empty():
				return _warn("connectivity needs at least one blocked service")
			for service: StringName in data.blocked_services:
				if service == NO_ID:
					return _warn("connectivity has an empty service id")
	return true


static func _valid_chance(chance: float) -> bool:
	return is_finite(chance) and chance >= 0.0 and chance <= 1.0


func _warn(message: String) -> bool:
	push_warning("%s: %s" % [WARNING_PREFIX, message])
	return false
