extends SceneTree
## Pause > Cargar partida rebuilds the run exactly as the title's Continue does
## (A01-004, A05-007, A25-001): placed furniture and the world agree with the
## restored inventory, a piece placed after the save is gone, the player stands
## at the Continue pose, ScrollTok is off and the clock runs at normal speed.
##
##   godot --headless --path . -s res://tests/integration/test_pause_load_rebuild.gd

const MAIN := preload("res://game/app/main.tscn")
const FIXTURE := "res://game/core/save/tests/fixtures/game_v1_0_0.save"
const EXTRA_PRODUCT := &"pouf"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "user://pause_load_%d_%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.copy_absolute(FIXTURE, path) != OK:
		printerr("FAIL test_pause_load_rebuild: cannot copy the v1.0.0 fixture")
		quit(1)
		return
	var app := MAIN.instantiate() as AppRoot
	app.save_path = path
	root.add_child(app)
	# Pause > Cargar partida may reload the scene, which needs a current scene.
	current_scene = app
	var title: Control = app.presentation_mount.get_node("TitleMenu")
	title.continue_requested.emit()
	title.exit_transition_finished.emit()
	await process_frame
	var flow: Node = app.get_node("SessionFlow")
	var saved_units := _sorted(flow._inventory.placed_furniture().keys())
	var continue_pose: Transform3D = flow._player.global_transform
	var saved_balance: int = flow.economy.get_balance()

	# Diverge from the save: place one more piece, walk away, scroll ScrollTok.
	flow._inventory.grant(EXTRA_PRODUCT)
	var extra_unit: int = flow._inventory.available_units(EXTRA_PRODUCT)[0]
	var spawn: Vector3 = continue_pose.origin
	flow._confirm_furniture(extra_unit, Transform3D(Basis(), spawn + Vector3(1.5, 0.0, 1.5)))
	var extra_model: Node3D = flow._placed_furniture.get(extra_unit)
	_check(is_instance_valid(extra_model), "the extra piece is placed before the load")
	flow._player.global_position = spawn + Vector3(3.0, 0.0, -2.0)
	flow._set_scrolltok(true)
	flow.session.clock.time_scale = 6.0

	flow._pause_game()
	flow._load_game_from_pause()
	for _frame: int in 4:
		await process_frame

	var loaded_app := current_scene as AppRoot
	_check(loaded_app != null, "a game scene is running after the load")
	if loaded_app != null:
		var loaded: Node = loaded_app.get_node("SessionFlow")
		_check(not paused, "the tree is not paused after the load")
		_check(loaded._view == loaded.View.WORLD, "the load resumes in the world")
		_check(loaded.session.save_service.save_path == path, "the load keeps the same save file")
		_check(loaded.economy.get_balance() == saved_balance, "the saved balance is restored")
		var placed := _sorted(loaded._inventory.placed_furniture().keys())
		_check(placed == saved_units, "the inventory holds the saved placed units: %s" % [placed])
		_check(_sorted(loaded._placed_furniture.keys()) == placed, "the world mounts exactly the placed units")
		for unit: int in loaded._placed_furniture:
			_check(is_instance_valid(loaded._placed_furniture[unit]), "placed unit %d has a live model" % unit)
		_check(not is_instance_valid(extra_model), "the piece placed after the save is freed")
		var pose: Transform3D = loaded._player.global_transform
		_check(pose.origin.is_equal_approx(continue_pose.origin), "the player stands at the Continue pose")
		_check(not loaded._scrolltok, "ScrollTok is off after the load")
		_check(is_equal_approx(loaded.session.clock.time_scale, 1.0), "the clock runs at normal speed")
		_check(loaded.session.clock.get_day() == 3, "the saved day is restored")
		loaded_app.free()
	elif is_instance_valid(app):
		app.free()
	current_scene = null
	for suffix: String in ["", SaveService.BACKUP_SUFFIX]:
		DirAccess.remove_absolute(path + suffix)
	if _failures == 0:
		print("PASS test_pause_load_rebuild")
	quit(0 if _failures == 0 else 1)


func _sorted(values: Array) -> Array:
	var copy := values.duplicate()
	copy.sort()
	return copy


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL test_pause_load_rebuild: %s" % message)
