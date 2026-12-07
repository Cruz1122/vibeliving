extends SceneTree
## Headless test for the daily meetings and El Aserrador save sections (#121,
## #162, #207, SAV-010).
##
## Run with:
##   godot --headless --path . -s res://game/gameplay/meetings/tests/test_meetings_save.gd

const ContractsStateScript: GDScript = preload("res://game/gameplay/contracts/contracts_state.gd")
const DailyMeetingsScript: GDScript = preload("res://game/gameplay/meetings/daily_meetings.gd")
const AserradorRulesScript: GDScript = preload("res://game/gameplay/meetings/aserrador_rules.gd")
const SaveServiceScript: GDScript = preload("res://game/core/save/save_service.gd")
const BANK: AserradorPhraseBankData = preload("res://game/content/aserrador/aserrador_phrases.tres")

const SECTION_ID: StringName = &"meetings"
const PROJECT_A: StringName = &"project_a"
const PROJECT_B: StringName = &"project_b"
const CLIENT_A: StringName = &"client_a"
const CLIENT_B: StringName = &"client_b"
const DAY: int = 2

const EXIT_SUCCESS_CODE: int = 0
const EXIT_FAILURE_CODE: int = 1

var _failures: int = 0
var _emissions: int = 0


func _initialize() -> void:
	_test_round_trip_restores_the_board()
	_test_restored_board_never_repeats_a_penalty()
	_test_malformed_board_sections_are_rejected()
	_test_board_round_trip_through_save_service()
	_test_aserrador_unlock_survives_a_load()

	if _failures == 0:
		print("PASS test_meetings_save")
	else:
		printerr("FAIL test_meetings_save: %d failure(s)" % _failures)
	quit(EXIT_FAILURE_CODE if _failures > 0 else EXIT_SUCCESS_CODE)


func _test_round_trip_restores_the_board() -> void:
	var contracts: ContractsState = _new_contracts()
	var original: DailyMeetings = _played_board(contracts)
	var saved: Dictionary = original.to_save()
	var restored: DailyMeetings = _watched_board(contracts)

	_check(restored.from_save(saved), "a saved section is accepted")
	_check(restored.get_stage() == DailyMeetings.STAGE_STARTUP, "the stage comes back")
	_check(restored.get_meetings().size() == 2, "both meetings of the day come back")
	_check(restored.get_pending_meetings().size() == 1, "only the unanswered meeting is pending")
	_check(
		restored.get_meeting(_meeting_id(PROJECT_A)).get_state() == DailyMeetings.STATE_SKIPPED,
		"the skipped meeting stays skipped",
	)
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(saved), "the restored section is byte-identical")
	_check(_emissions == 0, "restoring emits nothing")


func _test_restored_board_never_repeats_a_penalty() -> void:
	var contracts: ContractsState = _new_contracts()
	var saved: Dictionary = _played_board(contracts).to_save()
	var quality_a: float = contracts.get_quality(PROJECT_A)
	var quality_b: float = contracts.get_quality(PROJECT_B)
	var restored: DailyMeetings = _watched_board(contracts)
	restored.from_save(saved)

	_check(is_equal_approx(contracts.get_quality(PROJECT_A), quality_a), "loading does not charge the skip again")
	restored.advance_hour(DAY, 9)
	_check(_emissions == 0, "the 09:00 reading of the saved day publishes nothing new")
	restored.advance_hour(DAY, 13)
	_check(is_equal_approx(contracts.get_quality(PROJECT_A), quality_a), "the skipped project loses nothing more")
	_check(is_equal_approx(contracts.get_quality(PROJECT_B), quality_b - 3.0), "the pending meeting expires once")
	_check(not restored.attend(_meeting_id(PROJECT_B)), "an expired meeting cannot be attended")


func _test_malformed_board_sections_are_rejected() -> void:
	var contracts: ContractsState = _new_contracts()
	var valid: Dictionary = _played_board(contracts).to_save()
	var cases: Dictionary[String, Dictionary] = {
		"empty section": {},
		"unknown stage": _with(valid, "stage", &"corporation"),
		"expired another day": _with(valid, "expired_day", DAY + 1),
		"float day": _with(valid, "generated_day", float(DAY)),
		"pending after the due hour": _with(valid, "expired_day", DAY),
		"unknown state": _with_meeting(valid, 0, "state", &"cancelled"),
		"meeting of another day": _with_meeting(valid, 0, "day", DAY - 1),
		"meeting without project": _with_meeting(valid, 0, "project_id", &""),
		"repeated meeting": _with_meeting(valid, 1, "id", valid["meetings"][0]["id"]),
	}
	for label: String in cases:
		var board: DailyMeetings = _watched_board(contracts)
		board.from_save(valid)
		var before: PackedByteArray = var_to_bytes(board.to_save())
		_check(not board.from_save(cases[label]), "%s is rejected" % label)
		_check(var_to_bytes(board.to_save()) == before, "%s changes nothing" % label)
		_check(_emissions == 0, "%s emits nothing" % label)


func _test_board_round_trip_through_save_service() -> void:
	var contracts: ContractsState = _new_contracts()
	var original: DailyMeetings = _played_board(contracts)
	var save_path: String = "user://test_meetings_save_%d.save" % OS.get_process_id()
	var writer: SaveService = SaveServiceScript.new()
	writer.save_path = save_path
	writer.register_provider(SECTION_ID, original)
	_check(writer.save_now() == OK, "the real service saves the section")
	writer.free()

	var restored: DailyMeetings = _watched_board(contracts)
	var reader: SaveService = SaveServiceScript.new()
	reader.save_path = save_path
	reader.register_provider(SECTION_ID, restored)
	_check(reader.load_game() == OK, "the real service loads the section")
	_check(var_to_bytes(restored.to_save()) == var_to_bytes(original.to_save()), "the file restores the same board")
	reader.free()
	for suffix: String in ["", SaveService.TEMP_SUFFIX, SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(save_path + suffix)


func _test_aserrador_unlock_survives_a_load() -> void:
	var original: AserradorRules = AserradorRulesScript.new()
	_check(original.on_sleep(3), "setup: the sleep of day 3 unlocks El Aserrador")
	var restored: AserradorRules = AserradorRulesScript.new()

	_check(restored.from_save(original.to_save()), "the unlock section is accepted")
	_check(restored.is_aserrador_unlocked(), "El Aserrador is available right after Continue")
	_check(not restored.on_sleep(4), "the next sleep does not unlock it a second time")
	_check(restored.from_save(AserradorRulesScript.new().to_save()), "a locked section is accepted")
	_check(not restored.is_aserrador_unlocked(), "a locked section locks it again")
	for bad: Dictionary in [{}, {"unlocked": 1}, {"unlocked": true, "day": 3}]:
		_check(not restored.from_save(bad), "the section %s is rejected" % [bad])
	_check(not restored.is_aserrador_unlocked(), "a rejected section changes nothing")


# --- Fixtures ---


## Startup, day 2 after 09:00: project A was skipped, project B is pending.
func _played_board(contracts: ContractsState) -> DailyMeetings:
	var board: DailyMeetings = DailyMeetingsScript.new(contracts, null, BANK)
	board.set_stage(DailyMeetings.STAGE_STARTUP)
	board.advance_hour(DAY, 9)
	_check(board.skip(_meeting_id(PROJECT_A)), "setup: the meeting of project A is skipped")
	return board


func _watched_board(contracts: ContractsState) -> DailyMeetings:
	_emissions = 0
	var board: DailyMeetings = DailyMeetingsScript.new(contracts, null, BANK)
	board.meetings_generated.connect(func(_day: int, _meetings: Array) -> void: _emissions += 1)
	board.meeting_changed.connect(func(_id: StringName, _state: StringName) -> void: _emissions += 1)
	return board


func _new_contracts() -> ContractsState:
	var contracts: ContractsState = ContractsStateScript.new({"sawing_unlock_day": 3, "starting_quality": 80.0})
	for entry: Array in [[PROJECT_A, CLIENT_A], [PROJECT_B, CLIENT_B]]:
		contracts.add_offer({
			"id": entry[0],
			"client_id": entry[1],
			"work_required": 100.0,
			"agreed_price": 1000,
			"deadline_days": 5,
			"quality_expected": 80.0,
		})
		contracts.accept(entry[0], 1)
	return contracts


static func _meeting_id(project_id: StringName) -> StringName:
	return StringName("daily_%d_%s" % [DAY, project_id])


static func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy


static func _with_meeting(source: Dictionary, index: int, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy["meetings"][index][key] = value
	return copy


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
