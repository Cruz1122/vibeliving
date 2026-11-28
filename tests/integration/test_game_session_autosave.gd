extends SceneTree
## Headless integration test of the autosave (#111): the real GameClock, the
## real SaveService, and the wiring of GameSession. No clock stub.
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_game_session_autosave.gd
##
## "Close and load" frees the session and loads the file with a new one in the
## same process. Time moves only through advance(), so every reading is exact.

const GameSessionScript: GDScript = preload("res://game/app/session/game_session.gd")

const REAL_SECONDS_PER_GAME_HOUR: float = 30.0
const REAL_SECONDS_PER_DAY: float = 600.0

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _directory: String = ""
var _clock_signals: Array = []
var _saved_events: int = 0


## Stands in for a module that charges at each day change (#207 owns the real
## ones). The processed days are part of its saved state.
class LedgerStub extends RefCounted:
	const DAILY_RENT: int = 100

	var balance: int = 1000
	var processed_days: Array[int] = []
	var rejects_restore: bool = false

	func process_day(day: int) -> void:
		if processed_days.has(day):
			return
		processed_days.append(day)
		balance -= DAILY_RENT

	func to_save() -> Dictionary:
		return {"balance": balance, "processed_days": processed_days.duplicate()}

	func from_save(data: Dictionary) -> bool:
		if rejects_restore:
			return false
		balance = data["balance"]
		processed_days.assign(data["processed_days"])
		return true


func _initialize() -> void:
	_directory = "user://test_game_session_autosave_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(_directory)

	await _test_sleeping_saves_and_a_new_session_continues()
	await _test_hour_minute_and_lock_are_restored()
	await _test_rejected_load_puts_the_clock_back()
	await _test_session_freed_right_after_sleeping()

	for file_name: String in DirAccess.get_files_at(_directory):
		DirAccess.remove_absolute("%s/%s" % [_directory, file_name])
	DirAccess.remove_absolute(_directory)
	if _failures == 0:
		print("PASS test_game_session_autosave")
	else:
		printerr("FAIL test_game_session_autosave: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


## A session in the tree that saves to [param save_name]. Its clock is moved by
## hand, and the ledger joins after the session wired its autosave, as the
## modules that #209 registers will.
func _new_session(save_name: String, ledger: LedgerStub) -> GameSession:
	var session: GameSession = GameSessionScript.new()
	session.save_service.save_path = "%s/%s.save" % [_directory, save_name]
	# Not set_process(false): becoming ready turns processing on again.
	session.clock.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(session)
	if ledger != null:
		session.save_service.register_provider(&"ledger", ledger)
		session.clock.day_changed.connect(ledger.process_day)
	_clock_signals.clear()
	_saved_events = 0
	session.clock.hour_changed.connect(func(hour: int) -> void: _clock_signals.append([&"hour", hour]))
	session.clock.day_changed.connect(func(day: int) -> void: _clock_signals.append([&"day", day]))
	session.clock.day_locked.connect(func() -> void: _clock_signals.append([&"locked"]))
	session.save_service.saved.connect(func() -> void: _saved_events += 1)
	return session


func _reading(clock: GameClock) -> Array[int]:
	return [clock.get_day(), clock.get_hour(), clock.get_minute()]


func _test_sleeping_saves_and_a_new_session_continues() -> void:
	var ledger: LedgerStub = LedgerStub.new()
	var session: GameSession = _new_session("autosave", ledger)
	var save_path: String = session.save_service.save_path
	_check(not session.save_service.can_continue(), "a new session has nothing to continue")

	session.clock.advance(REAL_SECONDS_PER_GAME_HOUR * 5.5)
	_check(_reading(session.clock) == [1, 13, 30], "day 1 runs to 13:30")
	await process_frame
	_check(not FileAccess.file_exists(save_path), "the hours of the day save nothing")

	session.clock.sleep()
	_check(_reading(session.clock) == [2, 8, 0], "sleeping wakes on day 2 at 08:00")
	await process_frame
	await process_frame
	_check(not session.clock.can_process(), "the clock of the test does not tick by itself")
	_check(session.clock.to_save() == {"day": 2, "elapsed": 0.0}, "awaiting frames does not move the clock")
	_check(FileAccess.file_exists(save_path), "sleeping writes the save")
	_check(_saved_events == 1, "one sleep saves once")
	_check(ledger.balance == 900, "the day change charged the rent once")
	var bytes_after_save: PackedByteArray = FileAccess.get_file_as_bytes(save_path)
	session.free()

	var loaded_ledger: LedgerStub = LedgerStub.new()
	var loaded: GameSession = _new_session("autosave", loaded_ledger)
	_check(_reading(loaded.clock) == [1, 8, 0], "a new session starts on day 1")
	_check(loaded.save_service.can_continue(), "the autosave can be continued")
	_check(loaded.save_service.load_game() == OK, "the autosave loads")
	_check(_reading(loaded.clock) == [2, 8, 0], "the load restores the day and the hour of the real clock")
	_check(loaded_ledger.balance == 900, "the save was written after the day was processed")
	_check(loaded_ledger.processed_days == [2], "the processed day is restored")
	_check(_clock_signals.is_empty(), "loading emits no clock signal")

	await process_frame
	_check(_saved_events == 0, "loading does not save")
	_check(FileAccess.get_file_as_bytes(save_path) == bytes_after_save, "loading leaves the file untouched")
	_check(not loaded.clock.begin_day(2), "replaying the saved day change changes nothing")
	_check(_clock_signals.is_empty(), "the replay emits no clock signal")
	_check(loaded_ledger.balance == 900, "the rent of the saved day is not charged again")

	loaded.clock.sleep()
	await process_frame
	_check(_clock_signals == [[&"day", 3]], "sleeping after the load changes the day once")
	_check(loaded_ledger.balance == 800 and _saved_events == 1, "day 3 is charged once and saved once")
	loaded.free()

	var third: GameSession = _new_session("autosave", LedgerStub.new())
	_check(third.save_service.load_game() == OK and _reading(third.clock) == [3, 8, 0], "a third session continues on day 3")
	third.free()


func _test_hour_minute_and_lock_are_restored() -> void:
	var readings: Dictionary[String, Array] = {
		"mid-day": [REAL_SECONDS_PER_GAME_HOUR * 3.0 + 10.25, [2, 11, 20], false],
		"the 04:00 lock": [REAL_SECONDS_PER_DAY, [2, 4, 0], true],
	}
	for label: String in readings:
		var session: GameSession = _new_session("reading", null)
		session.clock.sleep()
		await process_frame
		session.clock.advance(readings[label][0])
		_check(_reading(session.clock) == readings[label][1], "%s reads %s" % [label, readings[label][1]])
		_check(session.save_service.save_now() == OK, "%s is saved" % label)
		session.free()

		var loaded: GameSession = _new_session("reading", null)
		_check(loaded.save_service.load_game() == OK, "%s loads" % label)
		_check(_reading(loaded.clock) == readings[label][1], "%s restores the day, the hour and the minute" % label)
		_check(loaded.clock.is_locked() == readings[label][2], "%s restores the 04:00 lock" % label)
		_check(_clock_signals.is_empty(), "%s is restored without any clock signal" % label)
		loaded.clock.advance(REAL_SECONDS_PER_GAME_HOUR)
		_check(
			_clock_signals.is_empty() == readings[label][2],
			"%s: only a clock restored before the lock keeps running" % label
		)
		loaded.free()


func _test_rejected_load_puts_the_clock_back() -> void:
	var session: GameSession = _new_session("rejected", LedgerStub.new())
	session.clock.sleep()
	session.clock.sleep()
	await process_frame
	session.free()

	var ledger: LedgerStub = LedgerStub.new()
	ledger.rejects_restore = true
	var loaded: GameSession = _new_session("rejected", ledger)
	loaded.clock.advance(REAL_SECONDS_PER_GAME_HOUR * 2.0)
	_clock_signals.clear()
	_check(loaded.save_service.load_game() == ERR_INVALID_DATA, "a load that a later module rejects is reported")
	_check(_reading(loaded.clock) == [1, 10, 0], "the real clock is put back to its reading before the load")
	_check(_clock_signals.is_empty(), "undoing the load emits no clock signal")
	await process_frame
	_check(_saved_events == 0, "undoing the load does not save")
	loaded.free()


func _test_session_freed_right_after_sleeping() -> void:
	var session: GameSession = _new_session("freed", null)
	var save_path: String = session.save_service.save_path
	session.clock.sleep()
	session.free()
	await process_frame
	_check(not FileAccess.file_exists(save_path), "a session freed before the frame ends does not save")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	printerr("FAIL test_game_session_autosave: %s" % message)
