extends SceneTree
## «Obra en construcción»: set_stage names "Etapa i de n", the bar only rises to the
## share of stages already done, the house gains one block per finished stage and
## the last one on finish. Reduced motion places blocks at once and skips the pause.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_loading_stages.gd

const SCREEN := preload("res://game/presentation/menus/loading_screen.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var screen: CanvasLayer = SCREEN.instantiate()
	root.add_child(screen)
	await process_frame
	screen.fade_in_seconds = 0.0
	screen.climb_seconds = 0.2
	var site: Control = screen.get_node("%Stack/Site")
	_check(site != null and site.find_children("*", "Camera3D", true, false).size() == 1, "the loading screen is a 3D scene")
	_check(site.get_piece_count() == 5, "the house has five blocks")
	_check(screen.get_node_or_null("%Bar") != null and not (screen.get_node("%Bar") as ProgressBar).show_percentage, "the bar shows no number")

	screen.start_loading("Construyendo")
	_check(screen.get_built_blocks() == 0 and screen.get_stage_text() == "", "a new load starts with an empty plot")
	screen.set_stage(0, 4, "Levantando la casa")
	await create_timer(0.3).timeout
	_check(screen.get_stage_text() == "Etapa 1 de 4" and screen.get_status_text() == "Levantando la casa", "the stage is named")
	_check(screen.get_shown_progress() <= 0.001, "nothing done, nothing shown: %.1f" % screen.get_shown_progress())

	screen.set_stage(2, 4, "Conectando la interfaz")
	_check(screen.get_built_blocks() == 2, "two stages done, two blocks (got %d)" % screen.get_built_blocks())
	await create_timer(0.3).timeout
	_check(screen.get_shown_progress() <= 50.001 and screen.get_shown_progress() > 40.0, "the bar rises to the share done: %.1f" % screen.get_shown_progress())
	await create_timer(0.6).timeout
	_check(site.get_visible_pieces() == 2 and site.is_settled(), "the two blocks have landed")

	screen.finish_loading()
	_check(screen.get_built_blocks() == 5, "finishing places the rest")

	screen.set_reduce_motion(true)
	screen.start_loading("Otra")
	screen.set_stage(3, 4, "Repartiendo las misiones")
	_check(site.get_visible_pieces() == 3, "reduced motion shows the blocks at once")
	_check(screen.get_stage_pause() == 0.0, "reduced motion does not pause the build")
	screen.set_reduce_motion(false)
	_check(screen.get_stage_pause() > 0.0, "a stage pauses so its block is seen")

	screen.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_loading_stages")
	quit(0)
