extends SceneTree
## REL-006 review fixes: the content warning card never shows in automated runs, never eats input
## outside the title, and a failed settings write is reported instead of ignored.
##
## Uses a temp settings path so a clean first launch is proven without touching the shared
## user:// settings of the real game.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_content_warning_flow.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")
const SessionFlowScript := preload("res://game/app/session/session_flow.gd")
const PREFERENCES_PATH := "user://content_warning_flow_%d.cfg"
const UNWRITABLE_PATH := "user://content_warning_missing_dir_%d/settings.cfg"

var _failures: Array[String] = []
var _settings_path := PREFERENCES_PATH % OS.get_process_id()
var _save_path := "user://content_warning_flow_%d.save" % OS.get_process_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_disabled_rules()
	await _check_automated_run_skips_card()
	await _check_leaving_title_releases_input()
	await _check_failed_write_is_reported()
	_cleanup()
	SessionFlowScript.content_warning_gate = Callable()
	SessionFlowScript.preferences_path = PlayerPreferences.DEFAULT_PATH
	if _failures.is_empty():
		print("PASS test_content_warning_flow")
		quit(0)
		return
	printerr("FAIL test_content_warning_flow: %d failure(s)" % _failures.size())
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)


func _check_disabled_rules() -> void:
	var interactive := PackedStringArray(["godot", "--path", "."])
	_check(SessionFlowScript.content_warning_disabled(interactive, "headless"), "the headless display server never shows the card")
	_check(not SessionFlowScript.content_warning_disabled(interactive, "wayland"), "a normal windowed launch can show the card")
	_check(SessionFlowScript.content_warning_disabled(interactive + PackedStringArray(["--skip-content-warning"]), "wayland"),
		"--skip-content-warning hides the card")
	_check(SessionFlowScript.content_warning_disabled(PackedStringArray(["godot", "-s", "res://tools/benchmark_fps.gd"]), "wayland"),
		"a script-owned run (benchmark or capture) never shows the card")


## A clean settings file and the default gate: the process is headless and script-owned, so the
## card is skipped and nothing is written.
func _check_automated_run_skips_card() -> void:
	_use_fresh_settings()
	SessionFlowScript.content_warning_gate = Callable()
	var app := await _boot_app()
	var card: Control = _card(app)
	_check(card != null and not card.visible and not card.is_pending(), "an automated first launch does not show the card")
	_check(app.presentation_mount.get_node("TitleMenu").visible, "the title is visible right away in an automated run")
	_check(not _stored_acknowledged(), "skipping the card does not store an acknowledgement")
	app.free()
	await process_frame


## Card forced on with a clean settings file: leaving the title hides it and the next view
## receives Esc (the pause menu opens) instead of the card consuming it.
func _check_leaving_title_releases_input() -> void:
	_use_fresh_settings()
	SessionFlowScript.content_warning_gate = func() -> bool: return false
	var app := await _boot_app()
	var flow: Node = app.get_node("SessionFlow")
	var ui := app.presentation_mount
	var card: Control = _card(app)
	_check(card != null and card.is_pending(), "a clean first launch shows the card")
	_check(not ui.get_node("TitleMenu").visible, "the card stands in for the title")
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	for _frame in 6:
		await process_frame
	_check(flow._view == flow.View.WORLD, "the session reached the world")
	_check(not card.visible and not card.is_pending(), "leaving the title hides the card")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	await process_frame
	_check(flow._view == flow.View.PAUSE, "Esc reaches the world and opens the pause menu")
	_check(not _stored_acknowledged(), "never acknowledging the card stores nothing")
	app.free()
	await process_frame


func _check_failed_write_is_reported() -> void:
	_use_fresh_settings()
	SessionFlowScript.content_warning_gate = func() -> bool: return false
	var app := await _boot_app()
	var flow: Node = app.get_node("SessionFlow")
	_check(flow._persist_content_warning_acknowledged(), "a writable settings file stores the acknowledgement")
	_check(PlayerPreferences.new(_settings_path).read(&"content_warning_acknowledged") == true,
		"the stored acknowledgement survives a reload")
	app.free()
	await process_frame

	SessionFlowScript.preferences_path = UNWRITABLE_PATH % OS.get_process_id()
	app = await _boot_app()
	flow = app.get_node("SessionFlow")
	_check(not flow._persist_content_warning_acknowledged(), "a failed settings write is reported as false")
	app.free()
	await process_frame


func _boot_app() -> AppRoot:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = _save_path
	root.add_child(app)
	await process_frame
	await process_frame
	return app


func _card(app: AppRoot) -> Control:
	return app.get_node("SessionFlow")._content_warning


## Whether the settings file on disk says the card was acknowledged (the session writes other
## keys on boot, so the file itself may exist).
func _stored_acknowledged() -> bool:
	return PlayerPreferences.new(_settings_path).read(&"content_warning_acknowledged") == true


func _use_fresh_settings() -> void:
	_cleanup()
	SessionFlowScript.preferences_path = _settings_path


func _cleanup() -> void:
	for path: String in [_settings_path, _save_path, _save_path + ".bak", _save_path + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
