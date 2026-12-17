extends SceneTree
## Loading looks: set_stage names "Etapa i de n", the bar only rises to the share of
## stages already done, and the VibeLiving logo lights its ten letters as that
## share grows, all of them on finish. Both looks («La chispa salta», 3D, and «El
## logo se llena», 2D) keep that contract; each load picks one, never the same twice
## in a row. Reduced motion lights the letters at once and skips the pause.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_loading_stages.gd

const SCREEN := preload("res://game/presentation/menus/loading_screen.tscn")
const TITLE_ICON := preload("res://game/presentation/menus/scripts/title_icon.gd")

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
	_check(screen.get_node_or_null("%Bar") != null and not (screen.get_node("%Bar") as ProgressBar).show_percentage, "the bar shows no number")
	var spark: Control = screen.get_node_or_null("%Stack/SiteSpark")
	var fill: Control = screen.get_node_or_null("%Stack/SiteFill")
	_check(spark != null and spark.find_children("*", "Camera3D", true, false).size() == 1, "the spark look is a 3D scene")
	_check(fill != null and fill.find_children("*", "Camera3D", true, false).is_empty(), "the fill look is 2D")
	_check(fill != null and fill.find_children("*", "", true, false).filter(
		func(node: Node) -> bool: return node.get_script() == TITLE_ICON).size() == 4,
		"the fill look moves the four title tiles one by one")

	# Random picks never repeat the last look.
	var last: StringName = &""
	var alternates := true
	for k in 6:
		screen.start_loading("Construyendo")
		alternates = alternates and screen.get_style() != last
		last = screen.get_style()
		_check(screen.get_site().visible and (spark.visible != fill.visible), "only the chosen look shows")
	_check(alternates, "a new load never repeats the last look")

	for style: StringName in [&"spark", &"fill"]:
		screen.set_reduce_motion(false)
		screen.set_style(style)
		screen.start_loading("Construyendo")
		var site: Control = screen.get_site()
		_check(screen.get_style() == style, "%s: the forced look is used" % style)
		_check(site.get_piece_count() == 10, "%s: ten letters" % style)
		_check(screen.get_built_blocks() == 0 and screen.get_stage_text() == "", "%s: a new load starts dark" % style)
		screen.set_stage(0, 4, "Levantando la casa")
		await create_timer(0.3).timeout
		_check(screen.get_stage_text() == "Etapa 1 de 4" and screen.get_status_text() == "Levantando la casa", "%s: the stage is named" % style)
		_check(screen.get_shown_progress() <= 0.001 and site.get_lit_count() == 0, "%s: nothing done, nothing shown" % style)

		screen.set_stage(2, 4, "Conectando la interfaz")
		_check(screen.get_built_blocks() == 5, "%s: half the stages, half the letters (got %d)" % [style, screen.get_built_blocks()])
		await create_timer(0.3).timeout
		_check(screen.get_shown_progress() <= 50.001 and screen.get_shown_progress() > 40.0, "%s: the bar rises to the share done: %.1f" % [style, screen.get_shown_progress()])
		await create_timer(2.5).timeout
		_check(site.get_lit_count() == 5 and site.is_settled(), "%s: the five letters are lit (got %d)" % [style, site.get_lit_count()])

		screen.finish_loading()
		_check(screen.get_built_blocks() == 10, "%s: finishing lights the rest" % style)
		_check(screen.is_loading(), "%s: the screen waits for the logo to finish" % style)
		await create_timer(4.0).timeout
		_check(site.get_lit_count() == 10, "%s: every letter ends lit" % style)
		_check(not screen.is_loading(), "%s: the screen leaves once the logo is done" % style)

		screen.set_reduce_motion(true)
		screen.start_loading("Otra")
		screen.set_stage(3, 4, "Repartiendo las misiones")
		await process_frame
		_check(screen.get_site().get_lit_count() == 7, "%s: reduced motion lights the letters at once (got %d)" % [style, screen.get_site().get_lit_count()])
		_check(screen.get_stage_pause() == 0.0, "%s: reduced motion does not pause the build" % style)
		screen.finish_loading()
		await process_frame
	screen.set_reduce_motion(false)
	_check(screen.get_stage_pause() > 0.0, "a stage pauses so its letters are seen")

	screen.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_loading_stages")
	quit(0)
