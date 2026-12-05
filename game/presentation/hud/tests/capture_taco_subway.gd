extends SceneTree
## Captures the five Taco Express evidence screenshots (menu, countdown, mid-run,
## game over, credits) from the standalone demo. Needs a real rendering driver
## (no --headless): the 3D SubViewport is part of the image.
## Run:
##   godot --path . --resolution 1280x720 \
##     -s res://game/presentation/hud/tests/capture_taco_subway.gd \
##     -- --out-dir=/tmp/opencode/vibeliving-extra/taco-subway

const Demo := preload("res://game/presentation/hud/arcade/taco_subway_demo.tscn")
const Runner := preload("res://game/presentation/hud/arcade/taco_subway_runner.gd")
const DEFAULT_OUT := "/tmp/opencode/vibeliving-extra/taco-subway"

var _out_dir: String = DEFAULT_OUT


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out-dir="):
			_out_dir = argument.trim_prefix("--out-dir=")
	var error := DirAccess.make_dir_recursive_absolute(_out_dir)
	if error != OK and error != ERR_ALREADY_EXISTS:
		printerr("capture: cannot create %s (error %d)" % [_out_dir, error])
		quit(1)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	await process_frame
	await process_frame
	var demo := Demo.instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	demo.set_capture_mode(true)
	demo.show_menu()
	demo.refresh()
	await _snap("01-menu.png")
	demo.start_game()
	demo.advance(1.2)
	await _snap("02-countdown.png")
	demo.advance(1.95)
	demo.advance_autopilot(4.0)
	var runner = demo.get_runner()
	if bool(runner.is_game_over()):
		demo.start_game()
		demo.advance(3.2)
		demo.advance_autopilot(4.0)
	if bool(runner.is_game_over()):
		demo.start_game()
		demo.advance(3.2)
	runner.clear_world()
	runner.set("_lane", 0)
	runner.set("_player_x", -2.4)
	demo.advance(0.4)
	runner.clear_world()
	runner.spawn_obstacle(Runner.KIND_LOW, 0, -8.0)
	runner.spawn_obstacle(Runner.KIND_HIGH, 1, -12.5)
	runner.spawn_obstacle(Runner.KIND_LOW, 2, -13.5)
	runner.spawn_obstacle(Runner.KIND_FULL, 2, -18.0)
	for index in 4:
		runner.spawn_coin(1, -8.5 - index * 2.0, 0.95)
	runner.spawn_shield(0, -22.0)
	runner.jump()
	demo.advance(0.22)
	demo.refresh()
	await _snap("03-midrun.png")
	runner.clear_world()
	runner.set("_height", 0.0)
	runner.set("_jump_velocity", 0.0)
	runner.set("_grounded", true)
	runner.set("_slide_timer", 0.0)
	runner.set("_shield", false)
	runner.set("_invulnerable", 0.0)
	runner.spawn_obstacle(Runner.KIND_FULL, int(runner.get_lane()), -2.0)
	demo.advance(0.35)
	demo.refresh()
	await _snap("04-gameover.png")
	demo.show_credits()
	await _snap("05-credits.png")
	demo.queue_free()
	await process_frame
	quit(0)


func _snap(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var texture := root.get_texture()
	if texture == null:
		printerr("capture: no root texture (run with a rendering driver)")
		quit(1)
		return
	var image := texture.get_image()
	var path := _out_dir.path_join(file_name)
	var error := image.save_png(path)
	if error != OK:
		printerr("capture: cannot save %s (error %d)" % [path, error])
		quit(1)
		return
	print("capture: %s (%dx%d)" % [path, image.get_width(), image.get_height()])
