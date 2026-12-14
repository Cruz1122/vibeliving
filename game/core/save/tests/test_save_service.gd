extends SceneTree
## Headless unit test for the save service (#111).
##
## Run with:
##   godot --headless --path . -s res://game/core/save/tests/test_save_service.gd
##
## The real modules do not exist yet, so stub providers stand in for them. The
## "close and load" cases free the service and its providers and read the file
## back with new instances; they do not restart the process.

const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")

## A version 1 save of sample_state(), written by SaveService.save_now(). It is
## the same bytes on every platform, so loading it proves this build still reads
## version 1. If it stops matching, bump SAVE_VERSION instead of replacing it.
const FIXTURE_PATH: String = "res://game/core/save/tests/fixtures/save_v1.save"
## The day 3 autosave of VibeLiving 1.0.0, written by the full game.
const GAME_FIXTURE_PATH: String = "res://game/core/save/tests/fixtures/game_v1_0_0.save"

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _directory: String = ""
var _saved_events: int = 0
var _failed_events: Array[Error] = []
var _reentrant_service: SaveService
var _reentrant_results: Array[Error] = []


## Holds any state and counts how often the service asked for it or restored it.
class StateStub extends RefCounted:
	var state: Dictionary = {}
	var to_save_calls: int = 0
	var from_save_calls: int = 0
	## A section this stub refuses, as a module does with data it cannot read.
	var rejected_data: Variant = null
	## When set, each restore appends this stub, which records the order.
	var restore_log: Variant = null

	func _init(initial_state: Dictionary = {}) -> void:
		state = initial_state

	func to_save() -> Dictionary:
		to_save_calls += 1
		return state.duplicate(true)

	func from_save(data: Dictionary) -> bool:
		from_save_calls += 1
		if rejected_data != null and data == rejected_data:
			state = {"half": "restored"}
			return false
		if restore_log != null:
			restore_log.append(self)
		state = data
		return true


## Charges each obligation once. The processed list is part of its saved state,
## which is what keeps a load from charging again (SAV-002, SAV-010).
class LedgerStub extends RefCounted:
	const DAILY_RENT: int = 100

	var balance: int = 1000
	var processed: Array[String] = []

	func process_day(day: int) -> void:
		var obligation_id: String = "rent:day%d" % day
		if processed.has(obligation_id):
			return
		processed.append(obligation_id)
		balance -= DAILY_RENT

	func to_save() -> Dictionary:
		return {"balance": balance, "processed": processed.duplicate()}

	func from_save(data: Dictionary) -> bool:
		balance = data["balance"]
		processed.assign(data["processed"])
		return true


## Stands in for the clock of #109: sleeping ends the day and emits day_changed.
class ClockStub extends RefCounted:
	signal day_changed(day: int)

	var day: int = 1
	var emits_on_restore: bool = false

	func sleep() -> void:
		day += 1
		day_changed.emit(day)

	func to_save() -> Dictionary:
		return {"day": day}

	func from_save(data: Dictionary) -> bool:
		day = data["day"]
		if emits_on_restore:
			day_changed.emit(day)
		return true


## Returns whatever the test puts in it, valid or not.
class LooseStub extends RefCounted:
	var value: Variant = {}

	func to_save() -> Variant:
		return value

	func from_save(_data: Dictionary) -> bool:
		return true


## Hands out its live container and restores into it, as a module that keeps
## one array for its whole life does.
class InPlaceStub extends RefCounted:
	var items: Array[String] = []

	func to_save() -> Dictionary:
		return {"items": items}

	func from_save(data: Dictionary) -> bool:
		items.assign(data["items"])
		return true


## A provider written against the wrong protocol: it restores and returns nothing.
class SilentStub extends RefCounted:
	var state: Dictionary = {}

	func to_save() -> Dictionary:
		return state

	func from_save(data: Dictionary) -> void:
		state = data


## A node provider. Restoring it can free another provider, as a module that
## rebuilds its scene would.
class NodeStub extends Node:
	var state: Dictionary = {}
	var frees_on_restore: Node = null

	func to_save() -> Dictionary:
		return state

	func from_save(data: Dictionary) -> bool:
		state = data
		if frees_on_restore != null:
			frees_on_restore.free()
		return true


class WriteOnlyStub extends RefCounted:
	func to_save() -> Dictionary:
		return {}


func _initialize() -> void:
	_directory = "user://test_save_service_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(_directory)

	_test_no_save()
	_test_registration()
	_test_save_close_load_restores_every_section()
	_test_file_layout()
	_test_loading_repeats_no_charge()
	_test_autosave_on_day_change()
	_test_restore_follows_registration_order()
	_test_save_during_restore_is_refused()
	_test_rejected_section_undoes_the_load()
	_test_provider_freed_during_restore()
	_test_damaged_files()
	_test_damaged_binary_files()
	_test_new_game_replaces_a_damaged_file()
	_test_unknown_version()
	_test_section_set_differences()
	_test_older_save_with_fewer_sections_rotates()
	_test_v1_0_0_game_save_with_an_added_provider()
	_test_failed_save_keeps_the_previous_save()
	_test_unwritable_save_keeps_the_previous_save()
	_test_interrupted_save_keeps_the_previous_save()
	_test_unusable_primary_keeps_the_backup()
	_test_rejected_primary_keeps_the_backup()
	_test_finished_checkpoints_stay_closed()
	_test_backup_is_always_the_previous_save()
	_test_corrupt_archives_are_capped()
	_test_save_directly_in_the_user_directory()
	_test_finished_run_cannot_continue()
	_test_windows_line_endings()
	_test_version_1_fixture()

	_remove_test_directory()
	if _failures == 0:
		print("PASS test_save_service")
	else:
		printerr("FAIL test_save_service: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


## State shaped like the records the card asks Continue to restore: day, hour,
## balance, stage, contracts, bars, stations and employees.
static func sample_state() -> Dictionary[StringName, Dictionary]:
	var bars: Dictionary[StringName, float] = {
		&"dopamine": 1.0 / 3.0, &"sleep": 0.1, &"stress": 0.75, &"rumination": 0.0,
	}
	var processed: Array[String] = ["rent:day3", "payroll:day3"]
	return {
		&"clock": {"day": 3, "hour": 13.5, "blocked_at_0400": false, "processed_obligations": processed},
		&"company": {
			"stage": &"startup",
			"balance": 12345,
			"fame": 0.42,
			"stations": [
				{"id": &"desk_01", "position": Vector3(1.5, 0.0, -2.25), "assigned_to": &"emp_01"},
				{"id": &"desk_02", "position": Vector3(4.0, 0.0, -2.25), "assigned_to": &""},
			],
		},
		&"contracts": {
			"contracts": [
				{"id": 7, "client": &"acme", "state": &"in_progress", "work": 0.6, "quality": 0.8, "assigned": [&"emp_01"]},
			],
			"client_esteem": {&"acme": 0.55},
		},
		&"player": {"bars": bars, "inventory": [&"coffee", &"coffee"], "respawn": Vector3(0.0, 1.0, 0.0)},
		&"employees": {
			"employees": [
				{"id": &"emp_01", "role": &"developer", "experience": 120, "salary": 900, "station": &"desk_01", "leaves_at": 17.5},
			],
		},
	}


func _new_service(save_name: String) -> SaveService:
	var service: SaveService = SaveServiceScript.new()
	service.save_path = "%s/%s.save" % [_directory, save_name]
	_saved_events = 0
	_failed_events.clear()
	service.saved.connect(func() -> void: _saved_events += 1)
	service.save_failed.connect(func(error: Error) -> void: _failed_events.append(error))
	return service


## Registers one StateStub per section of [param state] and returns them by id.
func _register_stubs(service: SaveService, state: Dictionary) -> Dictionary[StringName, StateStub]:
	var stubs: Dictionary[StringName, StateStub] = {}
	for section_id: StringName in state:
		stubs[section_id] = StateStub.new(state[section_id])
		service.register_provider(section_id, stubs[section_id])
	return stubs


## Saves sample_state() to [param save_name] and returns the text of the file.
func _write_sample_save(save_name: String) -> String:
	return _write_state_save(save_name, sample_state())


## Saves [param state] to [param save_name] and returns the text of the file.
func _write_state_save(save_name: String, state: Dictionary) -> String:
	var service: SaveService = _new_service(save_name)
	_register_stubs(service, state)
	_check(service.save_now() == OK, "%s: the sample save is written" % save_name)
	var text: String = FileAccess.get_file_as_string(service.save_path)
	service.free()
	return text


func _test_no_save() -> void:
	var service: SaveService = _new_service("no_save")
	var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, {&"clock": {"day": 1}})
	_check(service.get_status() == SaveService.Status.NO_SAVE, "no file gives NO_SAVE")
	_check(not service.can_continue(), "no file hides Continue")
	_check(service.load_game() == ERR_FILE_NOT_FOUND, "loading with no file reports it")
	_check(stubs[&"clock"].from_save_calls == 0, "loading with no file restores nothing")
	service.free()


func _test_registration() -> void:
	var service: SaveService = _new_service("registration")
	_check(service.save_now() == ERR_UNCONFIGURED, "saving with no provider is refused")
	_check(not FileAccess.file_exists(service.save_path), "a refused save writes no file")
	_check(_failed_events == [ERR_UNCONFIGURED], "a refused save emits save_failed")

	_check(service.register_provider(&"clock", StateStub.new()), "a provider with both methods is accepted")
	_check(not service.register_provider(&"clock", StateStub.new()), "a duplicate section id is rejected")
	_check(not service.register_provider(&"", StateStub.new()), "an empty section id is rejected")
	_check(not service.register_provider(&"half", WriteOnlyStub.new()), "a provider without from_save is rejected")
	_check(not service.register_provider(&"none", null), "a null provider is rejected")
	service.free()


func _test_save_close_load_restores_every_section() -> void:
	var writer: SaveService = _new_service("round_trip")
	_register_stubs(writer, sample_state())
	_check(writer.save_now() == OK, "save succeeds")
	_check(_saved_events == 1 and _failed_events.is_empty(), "a save emits saved once")
	var save_path: String = writer.save_path
	writer.free()

	var reader: SaveService = _new_service("round_trip")
	var blank_state: Dictionary = {}
	for section_id: StringName in sample_state():
		blank_state[section_id] = {}
	var restored: Dictionary[StringName, StateStub] = _register_stubs(reader, blank_state)
	_check(reader.get_status() == SaveService.Status.READY, "a saved game is READY")
	_check(reader.can_continue(), "a saved game shows Continue")
	_check(reader.load_game() == OK, "load succeeds")

	var expected: Dictionary = sample_state()
	for section_id: StringName in expected:
		_check(restored[section_id].state == expected[section_id], "section '%s' is restored equal" % section_id)
		_check(restored[section_id].from_save_calls == 1, "section '%s' is restored once" % section_id)
	var clock: Dictionary = restored[&"clock"].state
	_check(typeof(clock["day"]) == TYPE_INT, "an int is restored as an int")
	_check(clock["hour"] == 13.5, "the hour is restored")
	var bars: Dictionary = restored[&"player"].state["bars"]
	_check(bars.is_typed() and bars[&"dopamine"] == 1.0 / 3.0, "typed bars keep their type and every digit")
	var station: Dictionary = restored[&"company"].state["stations"][0]
	_check(station["position"] == Vector3(1.5, 0.0, -2.25), "a station position is restored as a Vector3")
	_check(not FileAccess.file_exists(save_path + SaveService.TEMP_SUFFIX), "no temporary file is left behind")
	reader.free()


func _test_file_layout() -> void:
	var text: String = _write_sample_save("layout")
	var lines: PackedStringArray = text.split("\n")
	_check(lines.size() == 3 and lines[2].is_empty(), "the file is a header line and a payload line")
	var header: Variant = JSON.parse_string(lines[0])
	_check(header is Dictionary, "the header is a JSON object")
	_check(header["format"] == SaveService.FORMAT_ID, "the header names the format")
	_check(header["version"] == SaveService.SAVE_VERSION, "the header carries the version")
	_check(header["finished"] == false, "the header carries the finished flag")
	_check(text.to_utf8_buffer().find(0x0d) == -1, "the file has no carriage return")
	_check(text == _write_sample_save("layout_again"), "the same state always writes the same bytes")


func _test_loading_repeats_no_charge() -> void:
	var writer: SaveService = _new_service("ledger")
	var ledger: LedgerStub = LedgerStub.new()
	writer.register_provider(&"ledger", ledger)
	ledger.process_day(3)
	_check(ledger.balance == 900, "the day charges the rent once")
	_check(writer.save_now() == OK, "the charged ledger is saved")
	var bytes_after_save: PackedByteArray = FileAccess.get_file_as_bytes(writer.save_path)
	writer.free()

	var reader: SaveService = _new_service("ledger")
	var loaded: LedgerStub = LedgerStub.new()
	reader.register_provider(&"ledger", loaded)
	for attempt: int in 3:
		_check(reader.load_game() == OK, "load %d succeeds" % (attempt + 1))
		_check(loaded.balance == 900, "load %d leaves the balance charged once" % (attempt + 1))
		_check(loaded.processed == ["rent:day3"], "load %d restores the processed obligations" % (attempt + 1))
	loaded.process_day(3)
	_check(loaded.balance == 900, "replaying the saved day charges nothing")
	_check(
		FileAccess.get_file_as_bytes(reader.save_path) == bytes_after_save,
		"loading never rewrites the save"
	)
	_check(_saved_events == 0, "loading never saves")
	reader.free()


func _test_autosave_on_day_change() -> void:
	var service: SaveService = _new_service("autosave")
	var clock: ClockStub = ClockStub.new()
	var ledger: LedgerStub = LedgerStub.new()
	service.register_provider(&"clock", clock)
	service.register_provider(&"ledger", ledger)
	# Composition order: the day is processed first, the save listens last.
	clock.day_changed.connect(ledger.process_day)
	clock.day_changed.connect(service.save_now.unbind(1))

	clock.sleep()
	_check(_saved_events == 1, "sleeping saves once")
	service.free()

	var reader: SaveService = _new_service("autosave")
	var loaded_clock: ClockStub = ClockStub.new()
	var loaded_ledger: LedgerStub = LedgerStub.new()
	reader.register_provider(&"clock", loaded_clock)
	reader.register_provider(&"ledger", loaded_ledger)
	_check(reader.load_game() == OK, "the autosave loads")
	_check(loaded_clock.day == 2, "the autosave holds the new day")
	_check(loaded_ledger.balance == 900, "the autosave holds the charge of the day it closed")
	_check(loaded_ledger.processed == ["rent:day2"], "the autosave holds the processed obligation")
	reader.free()


func _test_restore_follows_registration_order() -> void:
	var service: SaveService = _new_service("order")
	var restore_log: Array = []
	var stubs: Array[StateStub] = []
	for section_id: StringName in [&"zebra", &"clock", &"alpha"]:
		var stub: StateStub = StateStub.new({"id": section_id})
		stub.restore_log = restore_log
		stubs.append(stub)
		service.register_provider(section_id, stub)
	_check(service.save_now() == OK, "three sections are saved")
	_check(service.load_game() == OK, "three sections are loaded")
	_check(restore_log == stubs, "providers are restored in registration order")
	service.free()


func _test_save_during_restore_is_refused() -> void:
	var service: SaveService = _new_service("reentrant")
	var clock: ClockStub = ClockStub.new()
	clock.day = 5
	service.register_provider(&"clock", clock)
	_check(service.save_now() == OK, "day 5 is saved")
	var bytes_after_save: PackedByteArray = FileAccess.get_file_as_bytes(service.save_path)

	clock.day = 9
	clock.emits_on_restore = true
	_reentrant_service = service
	_reentrant_results.clear()
	clock.day_changed.connect(_save_from_inside_a_restore)
	_check(service.load_game() == OK, "the load completes")
	_check(_reentrant_results == [ERR_BUSY], "a save requested during the restore is refused")
	_check(clock.day == 5, "the restore is applied")
	_check(
		FileAccess.get_file_as_bytes(service.save_path) == bytes_after_save,
		"the refused save leaves the file untouched"
	)
	_check(service.save_now() == OK, "saving works again after the load")
	_reentrant_service = null
	service.free()


func _save_from_inside_a_restore(_day: int) -> void:
	_reentrant_results.append(_reentrant_service.save_now())


func _test_rejected_section_undoes_the_load() -> void:
	var writer: SaveService = _new_service("rejected")
	for section_id: StringName in [&"first", &"second", &"third"]:
		writer.register_provider(section_id, StateStub.new({"saved": section_id}))
	_check(writer.save_now() == OK, "three sections are saved")
	writer.free()

	var reader: SaveService = _new_service("rejected")
	var first: StateStub = StateStub.new({"new_game": 1})
	var second: StateStub = StateStub.new({"new_game": 2})
	var third: StateStub = StateStub.new({"new_game": 3})
	second.rejected_data = {"saved": &"second"}
	reader.register_provider(&"first", first)
	reader.register_provider(&"second", second)
	reader.register_provider(&"third", third)
	_check(reader.load_game() == ERR_INVALID_DATA, "a load with a rejected section reports it")
	_check(first.state == {"new_game": 1}, "the section restored before the rejection is put back")
	_check(second.state == {"new_game": 2}, "the rejecting section is put back")
	_check(third.state == {"new_game": 3} and third.from_save_calls == 0, "later sections are never touched")
	_check(reader.get_status() == SaveService.Status.READY, "the file is still valid")
	second.rejected_data = null
	_check(reader.load_game() == OK and second.state == {"saved": &"second"}, "the service is not left busy")
	reader.free()

	var in_place_writer: SaveService = _new_service("in_place")
	var saved_items: InPlaceStub = InPlaceStub.new()
	saved_items.items = ["saved"]
	in_place_writer.register_provider(&"items", saved_items)
	in_place_writer.register_provider(&"other", StateStub.new({"saved": true}))
	_check(in_place_writer.save_now() == OK, "a provider that hands out its live state is saved")
	in_place_writer.free()

	var in_place_reader: SaveService = _new_service("in_place")
	var live_items: InPlaceStub = InPlaceStub.new()
	live_items.items = ["new game"]
	var rejecting: StateStub = StateStub.new()
	rejecting.rejected_data = {"saved": true}
	in_place_reader.register_provider(&"items", live_items)
	in_place_reader.register_provider(&"other", rejecting)
	_check(in_place_reader.load_game() == ERR_INVALID_DATA, "the rejected load is reported")
	_check(live_items.items == ["new game"], "a provider that restores in place is put back too")
	in_place_reader.free()

	var silent_service: SaveService = _new_service("silent")
	var silent: SilentStub = SilentStub.new()
	silent_service.register_provider(&"silent", silent)
	_check(silent_service.save_now() == OK, "a provider with a void from_save can save")
	_check(
		silent_service.load_game() == ERR_INVALID_DATA,
		"a from_save that does not answer true counts as not restored"
	)
	silent_service.free()


func _test_provider_freed_during_restore() -> void:
	var service: SaveService = _new_service("freed")
	var first: NodeStub = NodeStub.new()
	var second: NodeStub = NodeStub.new()
	first.state = {"day": 3}
	service.register_provider(&"first", first)
	service.register_provider(&"second", second)
	_check(service.save_now() == OK, "two node providers are saved")

	first.frees_on_restore = second
	_check(service.load_game() == ERR_INVALID_DATA, "a provider freed during the restore fails the load")
	_check(service.get_status() == SaveService.Status.READY, "the file is still valid")
	_check(service.load_game() == ERR_INVALID_DATA, "a later load reports the freed provider, not ERR_BUSY")
	_check(service.save_now() == ERR_INVALID_DATA, "a later save reports the freed provider, not ERR_BUSY")
	first.free()
	service.free()


func _test_damaged_files() -> void:
	var valid: String = _write_sample_save("damaged_source")
	var header_end: int = valid.find("\n")
	var payload: String = valid.substr(header_end + 1)
	var flipped: String = "B" if payload[10] == "A" else "A"
	var damaged: Dictionary[String, String] = {
		"an empty file": "",
		"text that is not a save": "this is not a save file\n",
		"a file cut in the header": valid.left(header_end / 2),
		"a file cut in the payload": valid.left(header_end + payload.length() / 2),
		"a header with no payload": valid.left(header_end + 1),
		"a changed payload character": valid.left(header_end + 11) + flipped + valid.substr(header_end + 12),
		"a flipped finished flag": valid.replace("\"finished\":false", "\"finished\":true"),
		"another format id": valid.replace(SaveService.FORMAT_ID, "other.save"),
		"a format id of another type": valid.replace("\"%s\"" % SaveService.FORMAT_ID, "1"),
		"a version that is text": valid.replace("\"version\":1", "\"version\":\"1\""),
		"a version that is a fraction": valid.replace("\"version\":1", "\"version\":1.5"),
		"a header that is a list": "[]\n" + payload,
	}
	for label: String in damaged:
		_check(damaged[label] != valid, "%s differs from the valid file" % label)
		var service: SaveService = _new_service("damaged")
		var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, sample_state())
		_write_text(service.save_path, damaged[label])
		_check(service.get_status() == SaveService.Status.CORRUPT, "%s gives CORRUPT" % label)
		_check(not service.can_continue(), "%s hides Continue" % label)
		_check(service.load_game() == ERR_FILE_CORRUPT, "%s refuses to load" % label)
		for section_id: StringName in stubs:
			_check(stubs[section_id].from_save_calls == 0, "%s restores nothing in '%s'" % [label, section_id])
		service.free()


func _test_damaged_binary_files() -> void:
	var valid: String = _write_sample_save("binary_source")
	var header: PackedByteArray = valid.left(valid.find("\n") + 1).to_utf8_buffer()
	var noise: PackedByteArray = PackedByteArray([0xff, 0xfe, 0x00, 0x80, 0xc3, 0x28, 0x00, 0x0a, 0x41])
	var damaged: Dictionary[String, PackedByteArray] = {
		"bytes that are not text": noise,
		"a valid header followed by bytes that are not text": header + noise,
	}
	for label: String in damaged:
		var service: SaveService = _new_service("binary")
		var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, sample_state())
		var file: FileAccess = FileAccess.open(service.save_path, FileAccess.WRITE)
		file.store_buffer(damaged[label])
		file.close()
		_check(service.get_status() == SaveService.Status.CORRUPT, "%s give CORRUPT" % label)
		_check(service.load_game() == ERR_FILE_CORRUPT, "%s refuse to load" % label)
		_check(stubs[&"clock"].from_save_calls == 0, "%s restore nothing" % label)
		service.free()


func _test_new_game_replaces_a_damaged_file() -> void:
	var service: SaveService = _new_service("replace_damaged")
	_register_stubs(service, sample_state())
	_write_text(service.save_path, "damaged")
	_check(service.get_status() == SaveService.Status.CORRUPT, "the damaged file is reported")
	_check(service.save_now() == OK, "a new game saves over the damaged file")
	_check(service.get_status() == SaveService.Status.READY, "the new save is READY")
	service.free()


func _test_unknown_version() -> void:
	var valid: String = _write_sample_save("version_source")
	for other_version: int in [0, 2]:
		var service: SaveService = _new_service("version")
		var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, sample_state())
		_write_text(service.save_path, valid.replace("\"version\":1", "\"version\":%d" % other_version))
		_check(
			service.get_status() == SaveService.Status.INCOMPATIBLE,
			"version %d gives INCOMPATIBLE, not CORRUPT" % other_version
		)
		_check(not service.can_continue(), "version %d hides Continue" % other_version)
		_check(service.load_game() == ERR_FILE_UNRECOGNIZED, "version %d refuses to load" % other_version)
		_check(stubs[&"clock"].from_save_calls == 0, "version %d restores nothing" % other_version)
		service.free()


## BUG-D2: a save whose sections differ from the providers still loads. A
## provider without a section keeps its state, and a section without a provider
## is ignored. Only a save that shares no section with this build is foreign.
func _test_section_set_differences() -> void:
	_write_sample_save("module_set")
	var fewer: Dictionary = sample_state()
	fewer.erase(&"employees")
	var more: Dictionary = sample_state()
	more[&"tutorial"] = {"default": true}
	var renamed: Dictionary = sample_state()
	renamed.erase(&"employees")
	renamed[&"staff"] = {"default": true}
	var expected: Dictionary = sample_state()
	for registered: Dictionary in [fewer, more, renamed]:
		var service: SaveService = _new_service("module_set")
		var blank: Dictionary = {}
		for section_id: StringName in registered:
			blank[section_id] = {} if expected.has(section_id) else registered[section_id]
		var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, blank)
		var label: String = str(registered.keys())
		_check(service.get_status() == SaveService.Status.READY, "sections %s against the saved ones give READY" % label)
		_check(service.load_game() == OK, "sections %s load" % label)
		for section_id: StringName in stubs:
			if expected.has(section_id):
				_check(stubs[section_id].state == expected[section_id], "%s: saved section '%s' is restored" % [label, section_id])
				_check(stubs[section_id].from_save_calls == 1, "%s: saved section '%s' is restored once" % [label, section_id])
			else:
				_check(stubs[section_id].from_save_calls == 0, "%s: unsaved section '%s' is not restored" % [label, section_id])
				_check(stubs[section_id].state == {"default": true}, "%s: unsaved section '%s' keeps its defaults" % [label, section_id])
		service.free()
	for registered: Dictionary in [{&"staff": {}}, {}]:
		var service: SaveService = _new_service("module_set")
		var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, registered)
		_check(
			service.get_status() == SaveService.Status.INCOMPATIBLE,
			"sections %s share nothing with the save and give INCOMPATIBLE" % [registered.keys()]
		)
		_check(service.load_game() == ERR_FILE_UNRECOGNIZED, "a foreign module set refuses to load")
		for section_id: StringName in stubs:
			_check(stubs[section_id].from_save_calls == 0, "a foreign module set restores nothing")
		service.free()


## R-P05-2: when a version adds a provider, the older primary and its backup
## stay loadable, and the first new save rotates the newest day into the backup
## instead of archiving it as damaged.
func _test_older_save_with_fewer_sections_rotates() -> void:
	var old_build: SaveService = _new_service("added_provider")
	var old_clock: StateStub = StateStub.new({"day": 9})
	old_build.register_provider(&"clock", old_clock)
	old_build.register_provider(&"company", StateStub.new({"balance": 900}))
	_check(old_build.save_now() == OK, "the old build saves day 9")
	old_clock.state = {"day": 10}
	_check(old_build.save_now() == OK, "the old build saves day 10")
	var day_10_text: String = FileAccess.get_file_as_string(old_build.save_path)
	old_build.free()

	var service: SaveService = _new_service("added_provider")
	var clock: StateStub = StateStub.new()
	var company: StateStub = StateStub.new()
	var added: StateStub = StateStub.new({"default": true})
	service.register_provider(&"clock", clock)
	service.register_provider(&"company", company)
	service.register_provider(&"added", added)
	_check(service.get_status() == SaveService.Status.READY, "an older save with fewer sections is READY")
	_check(service.get_checkpoint_source() == &"primary", "the older primary is the checkpoint")
	_check(service.load_game() == OK and clock.state == {"day": 10}, "the newest day loads")
	_check(added.from_save_calls == 0 and added.state == {"default": true}, "the added provider keeps its defaults")
	clock.state = {"day": 11}
	_check(service.save_now() == OK, "the new build saves day 11")
	var backup: String = service.save_path + SaveService.BACKUP_SUFFIX
	_check(FileAccess.get_file_as_string(backup) == day_10_text, "day 10 rotates into the backup")
	_check(not FileAccess.file_exists(service.save_path + SaveService.CORRUPT_SUFFIX), "no playable save is archived as damaged")
	service.free()

	# A finished run with fewer sections stays closed in the new build.
	var finished_build: SaveService = _new_service("added_provider_finished")
	finished_build.register_provider(&"clock", StateStub.new({"day": 20}))
	finished_build.finished_source = func() -> bool: return true
	_check(finished_build.save_now() == OK, "the old build saves a finished run")
	finished_build.free()
	var reader: SaveService = _new_service("added_provider_finished")
	var finished_clock: StateStub = StateStub.new()
	reader.register_provider(&"clock", finished_clock)
	reader.register_provider(&"added", StateStub.new())
	_check(reader.get_status() == SaveService.Status.FINISHED, "a finished save with fewer sections stays FINISHED")
	_check(reader.load_game() == ERR_UNAVAILABLE and finished_clock.from_save_calls == 0, "it cannot be loaded")
	reader.free()


## R-P05-2 with the real VibeLiving 1.0.0 file: a build with one more provider
## loads it, saves over it, and reloads the newest day.
func _test_v1_0_0_game_save_with_an_added_provider() -> void:
	var fixture_text: String = FileAccess.get_file_as_string(GAME_FIXTURE_PATH)
	var saved_sections: Dictionary = SaveService._parse(fixture_text).sections
	_check(saved_sections.has(&"clock"), "the v1.0.0 fixture has a clock section")
	var service: SaveService = _new_service("game_v1_0_0")
	_check(DirAccess.copy_absolute(GAME_FIXTURE_PATH, service.save_path) == OK, "the v1.0.0 fixture is copied")
	var blank: Dictionary = {}
	for section_id: StringName in saved_sections:
		blank[section_id] = {}
	var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, blank)
	var added: StateStub = StateStub.new({"default": true})
	service.register_provider(&"added_in_v1_1", added)
	_check(service.get_status() == SaveService.Status.READY, "the v1.0.0 save is READY with an added provider")
	_check(service.load_game() == OK, "the v1.0.0 save loads with an added provider")
	_check(stubs[&"clock"].state == saved_sections[&"clock"], "the v1.0.0 clock is restored")
	_check(added.from_save_calls == 0, "the added provider is not restored from the v1.0.0 save")
	var newer_clock: Dictionary = saved_sections[&"clock"].duplicate(true)
	newer_clock["day"] = int(newer_clock["day"]) + 1
	stubs[&"clock"].state = newer_clock
	_check(service.save_now() == OK, "the new build saves over the v1.0.0 save")
	var backup: String = service.save_path + SaveService.BACKUP_SUFFIX
	_check(FileAccess.get_file_as_string(backup) == fixture_text, "the v1.0.0 save becomes the backup")
	_check(not FileAccess.file_exists(service.save_path + SaveService.CORRUPT_SUFFIX), "the v1.0.0 save is not archived")
	service.free()

	var reader: SaveService = _new_service("game_v1_0_0")
	var restored: Dictionary[StringName, StateStub] = _register_stubs(reader, blank)
	var reloaded_added: StateStub = StateStub.new()
	reader.register_provider(&"added_in_v1_1", reloaded_added)
	_check(reader.load_game() == OK, "the new save reloads")
	_check(restored[&"clock"].state == newer_clock, "the newest day survives the reload")
	_check(reloaded_added.state == {"default": true}, "the added provider round-trips its own section")
	reader.free()


func _test_failed_save_keeps_the_previous_save() -> void:
	var service: SaveService = _new_service("failed_save")
	var good: StateStub = StateStub.new({"day": 3})
	var loose: LooseStub = LooseStub.new()
	service.register_provider(&"clock", good)
	service.register_provider(&"loose", loose)
	_check(service.save_now() == OK, "the first save succeeds")
	var bytes_after_save: PackedByteArray = FileAccess.get_file_as_bytes(service.save_path)

	good.state = {"day": 4}
	var holder: RefCounted = RefCounted.new()
	var empty_nodes: Array[Node] = []
	var empty_nodes_by_id: Dictionary[StringName, Node] = {}
	var too_deep: Array = []
	for level: int in 40:
		too_deep = [too_deep]
	var unsavable: Array = [
		"not a dictionary",
		null,
		{"node": holder},
		{"nested": [1, {"callback": _remove_test_directory}]},
		{holder: "an object as a key"},
		{[1, _remove_test_directory]: "a callable inside a key"},
		{"nodes": empty_nodes},
		{"nodes_by_id": empty_nodes_by_id},
		{"deep": too_deep},
	]
	for value: Variant in unsavable:
		loose.value = value
		_failed_events.clear()
		_check(service.save_now() == ERR_INVALID_DATA, "unsavable section %d is refused" % unsavable.find(value))
		_check(_failed_events == [ERR_INVALID_DATA], "the refused save emits save_failed")
		_check(
			FileAccess.get_file_as_bytes(service.save_path) == bytes_after_save,
			"the refused save leaves the previous save on disk"
		)
	_check(_saved_events == 1, "only the first save emitted saved")

	loose.value = {}
	good.state = {"day": 0}
	_check(service.load_game() == OK, "the previous save still loads")
	_check(good.state == {"day": 3}, "the previous save holds the earlier day")
	service.free()


func _test_unwritable_save_keeps_the_previous_save() -> void:
	var service: SaveService = _new_service("unwritable")
	var clock: StateStub = StateStub.new({"day": 3})
	service.register_provider(&"clock", clock)
	_check(service.save_now() == OK, "day 3 is saved")
	var bytes_after_save: PackedByteArray = FileAccess.get_file_as_bytes(service.save_path)

	# A directory where the temporary file goes makes the write fail.
	var temp_path: String = service.save_path + SaveService.TEMP_SUFFIX
	DirAccess.make_dir_absolute(temp_path)
	clock.state = {"day": 4}
	_failed_events.clear()
	_check(service.save_now() == ERR_FILE_CANT_WRITE, "a save that cannot be written reports it")
	_check(_failed_events == [ERR_FILE_CANT_WRITE], "the unwritable save emits save_failed")
	_check(
		FileAccess.get_file_as_bytes(service.save_path) == bytes_after_save,
		"the unwritable save leaves the previous save on disk"
	)
	DirAccess.remove_absolute(temp_path)
	_check(service.save_now() == OK, "saving works again once the path is writable")
	service.free()


func _test_interrupted_save_keeps_the_previous_save() -> void:
	var service: SaveService = _new_service("interrupted")
	var clock: StateStub = StateStub.new({"day": 3})
	service.register_provider(&"clock", clock)
	_check(service.save_now() == OK, "day 3 is saved")
	var day_3_text: String = FileAccess.get_file_as_string(service.save_path)
	var temp_path: String = service.save_path + SaveService.TEMP_SUFFIX
	var backup_path: String = service.save_path + SaveService.BACKUP_SUFFIX

	# The game died while it was writing the new file.
	_write_text(temp_path, day_3_text.left(day_3_text.length() / 2))
	clock.state = {}
	_check(service.get_status() == SaveService.Status.READY, "a half-written temporary file is ignored")
	_check(service.load_game() == OK and clock.state == {"day": 3}, "the previous save loads")

	clock.state = {"day": 4}
	_check(service.save_now() == OK, "day 4 is saved over the leftover temporary file")
	_check(not FileAccess.file_exists(temp_path), "the temporary file is gone")
	_check(FileAccess.get_file_as_string(backup_path) == day_3_text, "the backup is the previous save")

	# The game died after moving the previous save aside and before moving the
	# new one into place: the new save is complete, but only as a temporary file.
	DirAccess.rename_absolute(service.save_path, temp_path)
	clock.state = {}
	_check(service.get_status() == SaveService.Status.READY, "the backup stands in for a missing save")
	_check(service.load_game() == OK and clock.state == {"day": 3}, "the backup loads the previous save")
	_check(service.get_checkpoint_source() == &"backup", "a missing primary reports the backup source")

	clock.state = {"day": 5}
	_check(service.save_now() == OK, "saving works again from the backup")
	_check(not FileAccess.file_exists(temp_path), "the leftover temporary file is replaced")
	clock.state = {}
	_check(service.load_game() == OK and clock.state == {"day": 5}, "the new save loads")
	service.free()


func _test_unusable_primary_keeps_the_backup() -> void:
	var foreign: String = _write_state_save("foreign_sections", {&"staff": {"id": 1}})
	var failures: Dictionary = {
		"corrupt": "damaged",
		"version": foreign.replace("\"version\":1", "\"version\":2"),
		"sections": foreign,
	}
	for label: String in failures:
		var service: SaveService = _new_service("fallback_" + label)
		var clock: StateStub = StateStub.new({"day": 3})
		service.register_provider(&"clock", clock)
		_check(service.save_now() == OK, "day 3 is saved")
		var previous: String = FileAccess.get_file_as_string(service.save_path)
		clock.state = {"day": 4}
		_check(service.save_now() == OK, "day 4 is saved")
		_write_text(service.save_path, failures[label])
		_check(service.get_status() == SaveService.Status.READY, "%s: backup enables Continue" % label)
		_check(service.get_checkpoint_source() == &"backup", "%s: the title can announce recovery" % label)
		_check(service.load_game() == OK and clock.state == {"day": 3}, "%s: day 3 loads" % label)
		_check(service.get_checkpoint_source() == &"backup", "%s: loading reports backup" % label)
		_check(FileAccess.get_file_as_string(service.save_path) == failures[label], "load leaves the primary intact")
		clock.state = {"day": 5}
		_check(service.save_now() == OK, "%s: day 5 saves" % label)
		_check(service.get_checkpoint_source() == &"primary", "%s: day 5 is the primary" % label)
		var backup: String = service.save_path + SaveService.BACKUP_SUFFIX
		_check(FileAccess.get_file_as_string(backup) == previous, "%s: rotation preserves day 3" % label)
		var archived: String = service.save_path + ".corrupt"
		_check(
			FileAccess.file_exists(archived) and FileAccess.get_file_as_string(archived) == failures[label],
			"%s: rotation preserves the unusable primary for diagnosis" % label
		)
		service.free()


## R-P05-1: a primary that passes every file check but that a provider
## rejects must not rotate over the backup, the only checkpoint that loaded.
func _test_rejected_primary_keeps_the_backup() -> void:
	var service: SaveService = _new_service("rejected_primary")
	var clock: StateStub = StateStub.new({"day": 3})
	service.register_provider(&"clock", clock)
	_check(service.save_now() == OK, "day 3 is saved")
	var day_3_text: String = FileAccess.get_file_as_string(service.save_path)
	clock.state = {"day": 4}
	_check(service.save_now() == OK, "day 4 is saved")
	var day_4_text: String = FileAccess.get_file_as_string(service.save_path)
	clock.rejected_data = {"day": 4}
	_check(service.load_game() == ERR_INVALID_DATA, "the provider rejects day 4")
	clock.rejected_data = null
	clock.state = {"day": 1}
	_check(service.save_now() == OK, "a new game saves after the rejected load")
	var backup: String = service.save_path + SaveService.BACKUP_SUFFIX
	_check(FileAccess.get_file_as_string(backup) == day_3_text, "the backup still holds day 3")
	var archive: String = service.save_path + SaveService.CORRUPT_SUFFIX
	_check(FileAccess.get_file_as_string(archive) == day_4_text, "the rejected day 4 is archived for diagnosis")
	clock.state = {"day": 2}
	_check(service.save_now() == OK, "the next save rotates normally")
	_check(FileAccess.get_file_as_string(backup).contains("\n") and service.load_game() == OK, "the new run loads")
	_check(clock.state == {"day": 2}, "the new run is the primary")
	service.free()


func _test_finished_checkpoints_stay_closed() -> void:
	var service: SaveService = _new_service("closed")
	var clock: StateStub = StateStub.new({"day": 20})
	service.register_provider(&"clock", clock)
	_check(service.save_now() == OK, "a playable checkpoint is saved")
	service.finished_source = func() -> bool: return true
	_check(service.save_now() == OK, "the ending replaces the playable checkpoint")
	_check(service.get_status() == SaveService.Status.FINISHED, "the ending takes priority over a playable backup")
	_check(service.load_game() == ERR_UNAVAILABLE, "the playable backup cannot reopen a finished run")
	# OQ-35: the first finished save must also close the backup, or damaging
	# the primary right after the credits would reopen the pre-ending run.
	var finished_text: String = FileAccess.get_file_as_string(service.save_path)
	_write_text(service.save_path, "damaged right after the credits")
	_check(not service.can_continue(), "a damaged first finished save does not reopen the run")
	_check(service.load_game() != OK, "the pre-ending checkpoint cannot be loaded")
	_write_text(service.save_path, finished_text)
	_check(service.save_now() == OK, "the finished checkpoint rotates into the backup")
	_write_text(service.save_path, "damaged")
	_check(not service.can_continue() and service.load_game() != OK, "a finished backup stays closed")
	_check(clock.from_save_calls == 0, "neither finished checkpoint restores providers")
	service.free()


func _test_backup_is_always_the_previous_save() -> void:
	var service: SaveService = _new_service("rotation")
	var clock: StateStub = StateStub.new()
	service.register_provider(&"clock", clock)
	var backup_path: String = service.save_path + SaveService.BACKUP_SUFFIX
	var previous_text: String = ""
	for day: int in range(1, 5):
		clock.state = {"day": day}
		_check(service.save_now() == OK, "day %d is saved" % day)
		if day > 1:
			_check(
				FileAccess.get_file_as_string(backup_path) == previous_text,
				"after saving day %d the backup is day %d" % [day, day - 1]
			)
		previous_text = FileAccess.get_file_as_string(service.save_path)
	var day_3_text: String = FileAccess.get_file_as_string(backup_path)

	# A damaged save must not replace the backup, which is the last valid save.
	_write_text(service.save_path, "damaged")
	clock.state = {"day": 5}
	_check(service.save_now() == OK, "day 5 is saved over a damaged file")
	_check(FileAccess.get_file_as_string(backup_path) == day_3_text, "the damaged file did not replace the backup")
	clock.state = {}
	_check(service.load_game() == OK and clock.state == {"day": 5}, "day 5 loads")
	_write_text(service.save_path, "damaged again")
	_check(service.save_now() == OK, "a second damaged primary can be replaced")
	_check(FileAccess.get_file_as_string(service.save_path + ".corrupt") == "damaged", "the first archive survives")
	_check(FileAccess.get_file_as_string(service.save_path + ".corrupt.1") == "damaged again", "the second archive survives")
	service.free()


## R-P05-3: damaged primaries are kept for diagnosis, but only the last three.
func _test_corrupt_archives_are_capped() -> void:
	var service: SaveService = _new_service("archive_cap")
	var clock: StateStub = StateStub.new({"day": 1})
	service.register_provider(&"clock", clock)
	var archive: String = service.save_path + SaveService.CORRUPT_SUFFIX
	for attempt: int in range(1, 6):
		_check(service.save_now() == OK, "save %d is written" % attempt)
		_write_text(service.save_path, "damaged %d" % attempt)
	_check(service.save_now() == OK, "the last damaged primary is replaced")
	var kept: Array[String] = []
	for path: String in [archive, archive + ".1", archive + ".2"]:
		kept.append(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "")
	_check(kept == ["damaged 3", "damaged 4", "damaged 5"], "the last three archives remain, oldest first: %s" % [kept])
	_check(not FileAccess.file_exists(archive + ".3"), "no fourth archive is kept")
	service.free()


func _test_save_directly_in_the_user_directory() -> void:
	var service: SaveService = SaveServiceScript.new()
	service.save_path = "user://test_save_service_%d_%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	var clock: StateStub = StateStub.new({"day": 3})
	service.register_provider(&"clock", clock)
	_check(service.save_now() == OK, "a save directly in user:// is written")
	clock.state = {"day": 4}
	_check(service.save_now() == OK, "it is written again")
	clock.state = {}
	_check(service.load_game() == OK and clock.state == {"day": 4}, "it loads")
	for path: String in [service.save_path, service.save_path + SaveService.BACKUP_SUFFIX]:
		_check(DirAccess.remove_absolute(path) == OK, "%s is cleaned up" % path)
	service.free()


func _test_finished_run_cannot_continue() -> void:
	var service: SaveService = _new_service("finished")
	var clock: StateStub = StateStub.new({"day": 20})
	var run: Dictionary = {"finished": true}
	service.register_provider(&"clock", clock)
	service.finished_source = func() -> bool: return run["finished"]
	_check(service.save_now() == OK, "the finished run is saved")
	_check(service.get_status() == SaveService.Status.FINISHED, "a finished run gives FINISHED")
	_check(not service.can_continue(), "a finished run hides Continue")
	clock.state = {}
	_check(service.load_game() == ERR_UNAVAILABLE, "a finished run refuses to load")
	_check(clock.from_save_calls == 0, "a finished run restores nothing")

	run["finished"] = false
	clock.state = {"day": 1}
	_check(service.save_now() == OK, "a new game saves over the finished run")
	_check(service.get_status() == SaveService.Status.READY, "the new game shows Continue")
	service.free()


func _test_windows_line_endings() -> void:
	var valid: String = _write_sample_save("crlf_source")
	var service: SaveService = _new_service("crlf")
	var stubs: Dictionary[StringName, StateStub] = _register_stubs(service, {&"clock": {}})
	stubs.merge(_register_stubs(service, {&"company": {}, &"contracts": {}, &"player": {}, &"employees": {}}))
	# What a Windows text editor leaves after re-saving the file: a byte order
	# mark and CRLF line endings.
	_write_text(service.save_path, "\ufeff" + valid.replace("\n", "\r\n"))
	_check(service.load_game() == OK, "a save with a byte order mark and CRLF line endings loads")
	_check(stubs[&"clock"].state == sample_state()[&"clock"], "that save restores the same state")
	service.free()


func _test_version_1_fixture() -> void:
	var service: SaveService = SaveServiceScript.new()
	service.save_path = FIXTURE_PATH
	var blank_state: Dictionary = {}
	for section_id: StringName in sample_state():
		blank_state[section_id] = {}
	var restored: Dictionary[StringName, StateStub] = _register_stubs(service, blank_state)
	_check(service.get_status() == SaveService.Status.READY, "the version 1 fixture is READY")
	_check(service.load_game() == OK, "the version 1 fixture loads")
	var expected: Dictionary = sample_state()
	for section_id: StringName in expected:
		_check(restored[section_id].state == expected[section_id], "the fixture restores section '%s'" % section_id)
	_check(
		_write_sample_save("fixture_candidate") == FileAccess.get_file_as_string(FIXTURE_PATH),
		"this build writes the fixture byte for byte"
	)
	service.free()


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove_test_directory() -> void:
	for file_name: String in DirAccess.get_files_at(_directory):
		DirAccess.remove_absolute("%s/%s" % [_directory, file_name])
	DirAccess.remove_absolute(_directory)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_save_service: %s" % message)
