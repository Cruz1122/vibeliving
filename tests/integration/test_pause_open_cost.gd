extends SceneTree
## Opening the pause menu reads the cached save status instead of parsing and
## hashing the save file, and the cache follows saves and loads (T-224: A25-016).
## Run: godot --headless --path . -s res://tests/integration/test_pause_open_cost.gd

const APP := preload("res://game/app/app_root.tscn")
const MAP := preload("res://game/world/environment/model_playtest_map.tscn")

const SAVE_PATH := "user://pause_open_cost_%d.save"


## Counts every file the service parses.
class CountingSaveService extends SaveService:
	var reads := 0

	func _read_file(path: String) -> _Snapshot:
		reads += 1
		return super(path)


class StateStub extends RefCounted:
	var state: Dictionary = {"value": 1}

	func to_save() -> Dictionary:
		return state.duplicate(true)

	func from_save(data: Dictionary) -> bool:
		state = data
		return true


var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_status_cache()
	await _check_pause_reads_cache()
	_remove_saves()
	if _failures == 0:
		print("PASS test_pause_open_cost")
	quit(0 if _failures == 0 else 1)


func _check_status_cache() -> void:
	var service := CountingSaveService.new()
	service.save_path = "user://pause_open_cost_unit_%d.save" % OS.get_process_id()
	service.register_provider(&"stub", StateStub.new())
	_check(service.get_cached_status() == SaveService.Status.NO_SAVE, "no file reads as NO_SAVE")
	var reads := service.reads
	_check(service.get_cached_status() == SaveService.Status.NO_SAVE and service.reads == reads,
		"a second status request reads no file")
	_check(service.save_now() == OK, "the stub state saves")
	reads = service.reads
	_check(service.get_cached_status() == SaveService.Status.READY and service.reads == reads,
		"a save refreshes the cached status without reading the file again")
	_check(service.load_game() == OK, "the save loads")
	reads = service.reads
	_check(service.get_cached_status() == SaveService.Status.READY and service.reads > reads,
		"a load refreshes the cached status from the file")
	reads = service.reads
	service.save_path = service.save_path + ".other"
	_check(service.get_cached_status() == SaveService.Status.NO_SAVE and service.reads > reads,
		"a new save path is read again")
	for path: String in [service.save_path.trim_suffix(".other"), service.save_path]:
		for suffix: String in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)
	service.free()


func _check_pause_reads_cache() -> void:
	var app := APP.instantiate() as AppRoot
	app.world_scene = MAP
	app.physical_displays = true
	app.save_path = SAVE_PATH % OS.get_process_id()
	root.add_child(app)
	var ui := app.presentation_mount
	ui.get_node("TitleMenu").new_game_requested.emit()
	ui.get_node("TitleMenu").exit_transition_finished.emit()
	(ui.get_node("CharacterCreator") as Control).confirm()
	(ui.get_node("IntroCinematic") as Control).cinematic_finished.emit(&"intro_resignation")
	await process_frame
	var flow: Node = app.get_node("SessionFlow")
	var save_service: SaveService = flow.session.save_service

	flow._set_view(flow.View.WORLD)
	flow._pause_game()
	_check(not flow._pause._can_load_game, "a new run without a save offers no Load")
	flow._resume()
	_check(save_service.save_now() == OK, "the run saves")
	flow._pause_game()
	_check(flow._pause._can_load_game, "after a save the pause offers Load")
	flow._resume()
	# Damaged outside the game: opening the pause must not parse the file to notice.
	var file := FileAccess.open(save_service.save_path, FileAccess.WRITE)
	file.store_string("not a save")
	file.close()
	flow._pause_game()
	_check(flow._pause._can_load_game, "opening the pause reads the cached status, not the file")
	flow._load_game_from_pause()
	_check(not flow._pause._can_load_game and flow._view == flow.View.PAUSE,
		"Load still checks the file and refuses the damaged save without leaving the pause")
	flow._resume()
	app.free()
	await process_frame


func _remove_saves() -> void:
	var save_path: String = SAVE_PATH % OS.get_process_id()
	for suffix: String in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(save_path + suffix):
			DirAccess.remove_absolute(save_path + suffix)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: %s" % message)
