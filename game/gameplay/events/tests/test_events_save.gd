extends SceneTree
## Headless test for the unexpected events save section (#164, #207, SAV-010).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/events/tests/test_events_save.gd

const CONFIG: EventsConfigData = preload("res://game/gameplay/events/data/events_config.tres")

const EconomyStateScript: GDScript = preload("res://game/gameplay/economy/economy_state.gd")
const ProgressionScript: GDScript = preload("res://game/gameplay/progression/company_progression.gd")
const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const CompanyStateScript: GDScript = preload("res://game/gameplay/company/company_state.gd")
const EventsScript: GDScript = preload("res://game/gameplay/events/unexpected_events.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

const SECTION_ID: StringName = &"events"
const STARTUP: StringName = &"startup"
const DESK: StringName = &"desk"
const OFFICE: StringName = &"office"
const PROJECT: StringName = &"project_landing"
const OUTAGE: StringName = UnexpectedEvents.EVENT_AI_OUTAGE
const ABSENCE: StringName = UnexpectedEvents.EVENT_EMPLOYEE_ABSENCE
## The first `randf()` of this seed is below 0.15, so day 4 always rolls.
const ROLL_SEED: int = 13

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _started: Array[StringName] = []
var _ended: Array[StringName] = []
var _clocks: Array[GameClock] = []


func _initialize() -> void:
	_test_round_trip_restores_every_active_event()
	_test_restored_events_keep_aging_and_never_reroll()
	_test_malformed_sections_are_rejected()
	_test_run_seed_round_trips_and_v1_0_sections_fall_back()
	_test_round_trip_through_save_service()

	for clock: GameClock in _clocks:
		clock.free()
	if _failures == 0:
		print("PASS test_events_save")
	else:
		printerr("FAIL test_events_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_round_trip_restores_every_active_event() -> void:
	var world: Dictionary = _new_world()
	var original: UnexpectedEvents = _played_events(world)
	var saved: Dictionary = original.to_save()
	var restored: UnexpectedEvents = _watched_events(world)

	_check(restored.from_save(saved), "a saved section is accepted")
	_check(restored.get_active_events() == original.get_active_events(), "the active events come back in start order")
	_check(restored.get_remaining_hours(OUTAGE) == 1, "the outage keeps its last hour")
	_check(restored.get_remaining_days(ABSENCE) == 1, "the absence keeps its day")
	_check(restored.get_absent_employee_id() == original.get_absent_employee_id(), "the same employee stays absent")
	_check(restored.get_event_detail(ABSENCE) == original.get_event_detail(ABSENCE), "the notice keeps the employee name")
	_check(restored.is_ai_outage_active(), "the outage effect is active again")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(_started.is_empty() and _ended.is_empty(), "restoring emits neither start nor end")


func _test_restored_events_keep_aging_and_never_reroll() -> void:
	var world: Dictionary = _new_world()
	var saved: Dictionary = _played_events(world).to_save()
	var restored: UnexpectedEvents = _watched_events(world)
	restored.from_save(saved)

	restored.advance_day(4)
	_check(_started.is_empty(), "the saved day does not roll again")
	_check(restored.get_remaining_days(ABSENCE) == 1, "replaying the saved day does not age the absence")
	restored.advance_hour(11)
	_check(_ended == [OUTAGE], "the outage ends after its last saved hour")
	restored.advance_day(5)
	_check(_ended.has(ABSENCE), "the absence ends on the next day")


func _test_malformed_sections_are_rejected() -> void:
	var world: Dictionary = _new_world()
	var valid: Dictionary = _played_events(world).to_save()
	var outage: Dictionary = _record(valid, OUTAGE)
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"extra key": _with(valid, "stage", STARTUP),
		"negative last day": _with(valid, "last_day", -1),
		"unknown event": _with_event(valid, OUTAGE, "id", &"power_cut"),
		"hours over the duration": _with_event(valid, OUTAGE, "remaining_hours", 3),
		"no time left": _with_event(valid, OUTAGE, "remaining_hours", 0),
		"days on an hour event": _with_event(valid, OUTAGE, "remaining_days", 1),
		"float hours": _with_event(valid, OUTAGE, "remaining_hours", 1.0),
		"outage with a target": _with_event(valid, OUTAGE, "target", PROJECT),
		"hour out of range": _with_event(valid, OUTAGE, "start_hour", 24),
		"absence without target": _with_event(valid, ABSENCE, "target", &""),
		"repeated event": _with(valid, "active", [outage, outage.duplicate()]),
		"float run seed": _with(valid, "run_seed", 1.5),
		"run seed below the sentinel": _with(valid, "run_seed", -2),
	}
	for label: String in cases:
		var events: UnexpectedEvents = _watched_events(world)
		events.from_save(valid)
		var before: PackedByteArray = var_to_bytes(events.to_save())
		_check(not events.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(events.to_save()) == before, "%s changes nothing" % label)
		_check(_started.is_empty() and _ended.is_empty(), "%s emits nothing" % label)


func _test_round_trip_through_save_service() -> void:
	var world: Dictionary = _new_world()
	var original: UnexpectedEvents = _played_events(world)
	var save_path: String = "user://test_events_save_%d.save" % OS.get_process_id()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: UnexpectedEvents = _watched_events(world)
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same events")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


# --- Fixtures ---


## Day 4 rolled, then the outage and the absence are active and one hour has
## passed. The roll may already have started one of them.
func _test_run_seed_round_trips_and_v1_0_sections_fall_back() -> void:
	var world: Dictionary = _new_world()
	var original: UnexpectedEvents = _played_events(world)
	original.set_run_seed(4242)
	var saved: Dictionary = bytes_to_var(var_to_bytes(original.to_save()))
	_check(saved.get("run_seed") == 4242, "the section saves the run seed")
	var restored: UnexpectedEvents = _watched_events(world)
	_check(restored.from_save(saved), "a section with a run seed loads")
	_check(restored.get_run_seed() == 4242, "the run seed comes back")

	# v1.0.0 wrote only last_day and active.
	var legacy: Dictionary = saved.duplicate(true)
	legacy.erase("run_seed")
	var loaded: UnexpectedEvents = _watched_events(world)
	loaded.set_run_seed(999)
	_check(loaded.from_save(legacy), "a v1.0.0 section without a run seed loads")
	_check(loaded.get_run_seed() == UnexpectedEvents.LEGACY_RUN_SEED, "a missing run seed falls back to the fixed legacy seed")
	var again: UnexpectedEvents = _watched_events(world)
	again.from_save(legacy)
	_check(again.get_run_seed() == loaded.get_run_seed(), "the fallback is the same on every load")


func _played_events(world: Dictionary) -> UnexpectedEvents:
	var events: UnexpectedEvents = _new_events(world)
	events.advance_day(4)
	for event_id: StringName in [OUTAGE, ABSENCE]:
		if not events.is_event_active(event_id):
			_check(events.trigger_event(event_id), "setup: '%s' starts" % event_id)
	events.advance_hour(10)
	return events


## The clock stays on day 3, so a module built on it has not processed day 4.
func _new_world() -> Dictionary:
	var economy: EconomyState = EconomyStateScript.new(100000 + CompanyProgression.STAGE_FEES[STARTUP])
	var progression: CompanyProgression = ProgressionScript.new(economy)
	progression.try_promote(STARTUP, 1)
	var contracts: ContractsState = ContractsStateScript.new()
	var company: CompanyState = CompanyStateScript.new(economy, progression, contracts)
	_check(company.add_station(DESK, OFFICE), "setup: the staff station is placed")
	var candidates: Array[Dictionary] = company.get_candidates()
	_check(not candidates.is_empty() and company.hire(candidates[0]["id"]) != &"", "setup: an employee is hired")
	var clock := GameClock.new()
	clock.from_save({"day": 3, "elapsed": 0.0})
	_clocks.append(clock)
	return {"progression": progression, "contracts": contracts, "company": company, "clock": clock}


func _new_events(world: Dictionary) -> UnexpectedEvents:
	var rng := RandomNumberGenerator.new()
	rng.seed = ROLL_SEED
	return EventsScript.new(CONFIG, world["clock"], world["progression"], world["company"], world["contracts"], rng)


func _watched_events(world: Dictionary) -> UnexpectedEvents:
	_started.clear()
	_ended.clear()
	var events: UnexpectedEvents = _new_events(world)
	events.event_started.connect(func(event_id: StringName) -> void: _started.append(event_id))
	events.event_ended.connect(func(event_id: StringName) -> void: _ended.append(event_id))
	return events


static func _record(section: Dictionary, event_id: StringName) -> Dictionary:
	for record: Dictionary in section["active"]:
		if record["id"] == event_id:
			return record
	return {}


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


static func _with_event(source: Dictionary, event_id: StringName, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	_record(copy, event_id)[key] = value
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
