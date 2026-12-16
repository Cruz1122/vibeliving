extends SceneTree
## WasteStation session rules (T-510, A09-001, WEL-017, OQ-32):
## starting a WasteStation session runs the game clock at x4, awards +20
## dopamine every 30 s reduced by dopamine resistance, and stops with clock x1
## when the player ends the session, leaves the view, or the clock hits 04:00.
## Run: godot --headless --path . -s res://tests/integration/test_waste_station_session.gd

const MAIN := preload("res://game/app/app_root.tscn")
const PLAYTEST_MAP := preload("res://game/world/environment/model_playtest_map.tscn")

var _failures: int = 0
var _save_path := "user://waste_station_session_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var app := MAIN.instantiate() as AppRoot
	app.world_scene = PLAYTEST_MAP
	app.physical_displays = false
	app.save_path = _save_path
	root.add_child(app)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	for _frame in 3:
		await process_frame

	var flow: Node = app.get_node("SessionFlow")
	var waste: Control = flow._waste_screen
	var clock: GameClock = flow.session.clock
	var vitals: VitalsState = app.get_player_vitals()

	_check(waste.get_node_or_null(^"BootSound") == null, "starting the game does not play the Waste Station chime")
	flow._open_waste_station()
	_check(flow._view == flow.View.WASTE_STATION, "WasteStation view opens")
	_check(waste.get_node_or_null(^"BootSound") != null, "switching the console on plays its chime")
	_check(waste.is_booting(), "switching the console on shows its power-on intro")
	_check(is_equal_approx(clock.time_scale, 1.0), "clock stays x1 before starting a cartridge session")

	# 1. Start session -> time_scale 4.0 and active screen.
	waste.session_start_requested.emit()
	_check(waste.is_session_active(), "session_start_requested activates the WasteStation screen")
	_check(
		is_equal_approx(clock.time_scale, LeisureState.WASTESTATION_SCALE),
		"active WasteStation session runs the clock at x4 (got %.2f)" % clock.time_scale,
	)

	# 2. 30 s tick -> +20 dopamine; second 30 s tick -> reduced by dopamine resistance (x0.8 = +16).
	vitals.set_bar_value(&"dopamine", 0.20)
	flow._process(30.0)
	var after_first: float = vitals.get_bar_value(&"dopamine")
	_check(
		absf(after_first - 0.40) < 0.001,
		"first 30 s pulse raises dopamine by 20 points (expected 0.40, got %.4f)" % after_first,
	)
	flow._process(30.0)
	var after_second: float = vitals.get_bar_value(&"dopamine")
	_check(
		absf(after_second - 0.56) < 0.001,
		"second 30 s pulse applies dopamine resistance (+16 -> 0.56, got %.4f)" % after_second,
	)

	# 3. Player ends session -> stops and restores x1.
	waste.session_end_requested.emit()
	_check(not waste.is_session_active(), "session_end_requested stops the screen session")
	_check(
		is_equal_approx(clock.time_scale, 1.0),
		"ending WasteStation restores clock x1 (got %.2f)" % clock.time_scale,
	)

	# 4. Reaching 04:00 (day_locked) stops an active session and restores x1.
	waste.session_start_requested.emit()
	_check(
		waste.is_session_active() and is_equal_approx(clock.time_scale, LeisureState.WASTESTATION_SCALE),
		"restarted session runs at x4 before 04:00",
	)
	clock.advance(GameClock.REAL_SECONDS_PER_DAY)
	_check(clock.is_locked(), "clock reaches 04:00 lock")
	_check(not waste.is_session_active(), "04:00 day_locked stops the active WasteStation session")
	_check(
		is_equal_approx(clock.time_scale, 1.0),
		"04:00 day_locked restores clock x1 (got %.2f)" % clock.time_scale,
	)

	# 5. Starting while locked at 04:00 is refused cleanly.
	waste.session_start_requested.emit()
	_check(not waste.is_session_active(), "cannot start a WasteStation session while clock is locked at 04:00")
	_check(is_equal_approx(clock.time_scale, 1.0), "refused start keeps clock x1")

	# 6. Closing the overlay stops an active session and restores x1.
	clock.sleep()
	waste.session_start_requested.emit()
	_check(
		waste.is_session_active() and is_equal_approx(clock.time_scale, LeisureState.WASTESTATION_SCALE),
		"new day allows starting a WasteStation session again",
	)
	flow._close_overlay()
	_check(flow._view == flow.View.WORLD, "closing WasteStation returns to the world")
	_check(not waste.is_session_active(), "leaving WasteStation ends the active session")
	_check(is_equal_approx(clock.time_scale, 1.0), "leaving WasteStation restores clock x1")

	app.free()
	await process_frame
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	if _failures == 0:
		print("PASS test_waste_station_session")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
