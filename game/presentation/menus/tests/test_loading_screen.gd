extends SceneTree
## The loading bar climbs 0 → 100 and the screen leaves only at 100.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_loading_screen.gd

const SCREEN := preload("res://game/presentation/menus/loading_screen.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var screen: CanvasLayer = SCREEN.instantiate()
	root.add_child(screen)
	await process_frame
	screen.climb_seconds = 0.4
	screen.hold_seconds = 0.0
	screen.fade_out_seconds = 0.05

	screen.fade_in_seconds = 1.0
	screen.start_loading("Fundiendo")
	screen._process(1.0)
	var default_fade_alpha: float = screen.get_node(^"Root").modulate.a
	_check(default_fade_alpha > 0.0 and default_fade_alpha < 0.05,
		"the default fade uses fade_in_seconds (alpha %.3f)" % default_fade_alpha)

	screen.fade_in_seconds = 0.0
	screen.start_loading("Construyendo")
	screen.set_progress(80.0, "Preparando")
	await create_timer(0.2).timeout
	var mid: float = screen.get_shown_progress()
	_check(screen.get_progress() == 80.0 and screen.get_status_text() == "Preparando",
		"a phase records its number and its text")
	_check(mid > 15.0 and mid < 90.0, "the bar climbs through the range (shown %.1f)" % mid)
	_check(screen.get_node(^"Root").mouse_filter == Control.MOUSE_FILTER_STOP,
		"the screen keeps the mouse while the bar is still filling")

	screen.set_progress(100.0)
	await create_timer(0.5).timeout
	_check(is_equal_approx(screen.get_shown_progress(), 99.0) and screen.visible and screen.is_loading(),
		"a phase of 100 leaves the bar at 99")
	_check(screen.get_status_text() == "Preparando", "the final label waits for the real completion")

	screen.finish_loading("Listo")
	_check(screen.get_shown_progress() < 100.0 and screen.is_loading() and screen.visible,
		"finish_loading does not complete the screen before the bar reads 100")
	# The bar fills, then the logo lights its last letters and does its final jump.
	var waited := 0
	while screen.get_status_text() != "Listo" and waited < 40:
		await create_timer(0.1).timeout
		waited += 1
	_check(screen.get_shown_progress() >= 100.0 and screen.get_status_text() == "Listo",
		"reaching 100 is the completion")
	_check(screen.get_node(^"Root").mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the game receives the mouse once the bar is full")
	await create_timer(0.3).timeout
	_check(not screen.visible and not screen.is_loading(), "the screen leaves after the bar reaches 100")

	screen.climb_seconds = 2.4
	screen.start_loading("Terminando")
	screen.finish_loading()
	await create_timer(0.49).timeout
	_check(screen.get_shown_progress() >= 100.0,
		"finish_loading reaches 100 within 0.5 s (shown %.1f)" % screen.get_shown_progress())

	screen.set_reduce_motion(true)
	screen.fade_out_seconds = 0.05
	screen.hold_seconds = 0.0
	screen.start_loading("Otra")
	screen.set_progress(40.0)
	_check(is_equal_approx(screen.get_shown_progress(), 40.0) and screen.is_loading(),
		"reduced motion jumps to the phase and still waits")
	screen.finish_loading("Listo")
	_check(is_equal_approx(screen.get_shown_progress(), 100.0) and screen.get_status_text() == "Listo",
		"reduced motion completes as soon as the load is done")
	await create_timer(0.3).timeout
	_check(not screen.visible and not screen.is_loading(), "reduced motion still fades out after 100")

	screen.free()
	if _failures == 0:
		print("PASS test_loading_screen")
	else:
		printerr("FAIL test_loading_screen: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
