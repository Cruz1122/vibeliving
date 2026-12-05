extends SceneTree
## Headless tests for #188: the WasteStation leisure screen. It opens its activity,
## asks for the start and the end of a session (rules of #160 are R2's), runs a small
## low-poly 3D game and gives the control back when the player leaves.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_waste_station.gd

const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"
const PLAYGROUND_PATH := "res://game/presentation/hud/waste_station_playground.tscn"
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

var _failures: int = 0


func _initialize() -> void:
	await _test_model_injection()
	await _test_session_intents()
	await _test_game_runs()
	await _test_cartridges()
	await _test_leave_gives_control_back()
	await _test_playground()
	_test_no_2d_art()
	await _test_palette()
	if _failures == 0:
		print("PASS test_waste_station")
	await create_timer(0.25).timeout
	quit(0 if _failures == 0 else 1)


func _test_model_injection() -> void:
	var screen: Control = await _screen()
	_check(not screen.has_console_model() and _console_meshes(screen) > 0, "without a model the console is a primitive stand-in")
	var model := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 6, 2)
	mesh.mesh = box
	model.add_child(mesh)
	mesh.owner = model
	var packed := PackedScene.new()
	packed.pack(model)
	model.free()
	screen.set_model_library({&"waste_station": packed})
	await process_frame
	_check(screen.has_console_model(), "set_model_library injects R3's console")
	var fit: Node3D = screen.find_child("Fit", true, false)
	var bounds: AABB = _bounds(fit)
	_check(absf(bounds.size.y - 1.4) < 0.05 and absf(bounds.position.y - 0.45) < 0.05, "any model is fitted on the stand (1.4 high, on top): %s" % bounds)
	screen.set_model_library({})
	await process_frame
	_check(not screen.has_console_model() and _console_meshes(screen) > 0, "an empty library brings the stand-in back")
	screen.get_parent().free()


func _test_session_intents() -> void:
	var screen: Control = await _screen()
	var events: Array[String] = []
	screen.session_start_requested.connect(func() -> void: events.append("start"))
	screen.session_end_requested.connect(func() -> void: events.append("end"))
	var play: Button = screen.find_child("Play", true, false)
	_check(play.is_visible_in_tree() and play.text == "Jugar", "the activity opens on 'Jugar'")
	play.pressed.emit()
	play.pressed.emit()
	_check(events == ["start"] and screen.is_start_pending() and play.text == "Cargando…", "Jugar asks once and waits for the domain")
	_check(not screen.is_session_active(), "no session until the domain says so")
	screen.set_session_active(true)
	_check(screen.is_session_active() and not play.is_visible_in_tree(), "set_session_active(true) starts the game")
	_check(screen.find_child("Game", true, false).visible and not screen.find_child("Showroom", true, false).visible, "the 3D game replaces the showroom")
	screen.get_parent().free()


func _test_game_runs() -> void:
	var screen: Control = await _screen()
	screen.jump()
	_check(screen.get_runner_height() == 0.0, "no jumping before a session")
	screen.set_session_active(true)
	screen.jump()
	screen.step(0.1)
	_check(screen.get_runner_height() > 0.2, "jump lifts the runner")
	for k in 120:
		screen.step(1.0 / 60.0)
	_check(screen.get_runner_height() == 0.0, "the runner lands")
	# Never jumping: the first bug bumps the runner.
	for k in 120:
		screen.step(1.0 / 60.0)
	_check(screen.get_bumps() >= 1, "a bug that is not jumped bumps the runner")
	# Jumping in time: the score grows.
	var before: int = screen.get_score()
	for k in 900:
		for obstacle in screen._obstacles:
			if absf(obstacle.position.x - screen.RUNNER_X) < 1.1:
				screen.jump()
		screen.step(1.0 / 60.0)
	_check(screen.get_score() > before, "jumping bugs adds to the streak (%d)" % screen.get_score())
	var score: Label = screen.find_child("Score", true, false)
	_check(score.text.begins_with("Racha: %d" % screen.get_score()), "the streak is shown in text: %s" % score.text)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	screen.step(0.5)
	for k in 60:
		screen.step(1.0 / 60.0)
	screen._unhandled_input(space)
	screen.step(0.05)
	_check(screen.get_runner_height() > 0.0, "Espacio jumps")
	screen.get_parent().free()


func _test_leave_gives_control_back() -> void:
	var screen: Control = await _screen()
	var events: Array[String] = []
	screen.session_end_requested.connect(func() -> void: events.append("end"))
	screen.close_requested.connect(func() -> void: events.append("close"))
	(screen.find_child("Exit", true, false) as Button).pressed.emit()
	_check(events == ["close"], "Salir without a session only closes")
	events.clear()
	screen.set_session_active(true)
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	screen._unhandled_input(escape)
	_check(events == ["end", "close"], "Esc during a session ends it and then closes: %s" % str(events))
	_check(screen.is_session_active(), "the screen waits for the domain to end the session")
	screen.set_session_active(false)
	_check(not screen.is_session_active(), "set_session_active(false) ends it")
	screen.get_parent().free()


func _test_cartridges() -> void:
	var screen: Control = await _screen()
	var picker := screen.find_child("Cartridges", true, false) as OptionButton
	_check(picker.item_count == 4, "three new cartridges and the original runner are selectable")
	picker.select(1)
	screen.set_session_active(true)
	var arena = screen._arena
	for tick in 90:
		arena.step(0.016, Vector2.RIGHT if tick < 60 else Vector2.ZERO)
	_check(arena.visible and arena._hero.position.x > 0.2 and arena.get_spawned_enemies() > 0, "Pulso Verde is an isometric 3D arena with attackers")
	_check(arena.get_level() == 1 and arena.status().contains("Nivel 1/5"), "the arena shows its wave and level")
	screen.set_session_active(false)
	_check(not arena.visible, "ending the session hides the arena")
	picker.select(2)
	screen.set_session_active(true)
	var orbit = screen._orbit_game
	orbit.step(0.02, Vector2.ZERO)
	_check(orbit._collected == 1 and not orbit._pieces[0].visible, "Órbita Neón picks up yellow fragments")
	var ball_start: Vector3 = orbit._ball.position
	screen.jump()
	orbit.step(0.02, Vector2(1, -1).normalized())
	_check(orbit.visible and not arena.visible and orbit._ball.position.y > ball_start.y and orbit._ball.position.x > ball_start.x and orbit._ball.position.z < ball_start.z, "Órbita Neón jumps and rolls across a 3D field")
	screen.set_session_active(false)
	picker.select(3)
	screen.set_session_active(true)
	var fog = screen._fog_game
	var start_z: float = fog._woman.position.z
	for tick in 25:
		fog.step(0.02, Vector2.UP)
	_check(fog.visible and fog._woman.position.z < start_z and fog._child.position.z < 0.7, "Paso de Niebla moves both characters")
	_check(fog.get_level() == 1 and fog.get_active_shadows() == 3, "Paso de Niebla starts with its first level and 3 shadows")
	screen.set_session_active(false)
	_check(not fog.visible and not fog._air.playing and screen._camera.environment == null, "leaving Paso de Niebla clears fog and ambience")
	screen.get_parent().free()


func _test_playground() -> void:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var playground: Control = (load(PLAYGROUND_PATH) as PackedScene).instantiate()
	holder.add_child(playground)
	playground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	var screen: Control = playground.get_node("WasteStation")
	_check(screen.has_console_model(), "playground: R3's console comes from _models/")
	playground.get_node("SessionStub").answer_delay = 0.0
	(screen.find_child("Play", true, false) as Button).pressed.emit()
	await process_frame
	_check(screen.is_session_active(), "playground: the stub starts the session")
	(screen.find_child("Exit", true, false) as Button).pressed.emit()
	await process_frame
	_check(not screen.visible and not screen.is_session_active() and playground.get_node("%World").visible, "playground: leaving ends the session and gives the world back")
	(playground.get_node("%UseConsole") as Button).pressed.emit()
	_check(screen.visible, "playground: E on the console opens it again")
	holder.free()


func _test_no_2d_art() -> void:
	var source: String = FileAccess.get_file_as_string("res://game/presentation/hud/scripts/waste_station_screen.gd")
	_check(not source.contains("func _draw") and not source.contains("draw_polygon") and not source.contains("_models/"), "the screen draws no 2D art and loads no model by itself (validate_structure checks the world folder)")


## Shared palette of 2/12: the action buttons use the one action green with light text,
## thin focus, no yellow, and the texts over the game have thin outlines. The 3D game
## keeps its own colors.
func _test_palette() -> void:
	var screen: Control = await _screen()
	for button_name in ["Play", "Exit"]:
		var button: Button = screen.find_child(button_name, true, false)
		var normal := button.get_theme_stylebox(&"normal") as StyleBoxFlat
		var focus := button.get_theme_stylebox(&"focus") as StyleBoxFlat
		_check(normal.bg_color == Palette.BUTTON, "%s uses the action green, not yellow (%s)" % [button_name, normal.bg_color])
		_check(button.get_theme_color(&"font_color") == Palette.TEXT, "%s has light text on the green" % button_name)
		_check(normal.border_width_top <= 2, "%s has no thick dark border" % button_name)
		_check(focus != null and focus.border_color == Palette.TEXT_MUTED and focus.border_width_top == 2, "%s focus is a thin light border" % button_name)
	for label: Label in screen.find_children("*", "Label", true, false):
		_check(label.get_theme_constant(&"outline_size") <= 4, "%s has a thin outline" % label.name)
		var color: Color = label.get_theme_color(&"font_color")
		_check(not (color.s > 0.3 and color.h < 0.2), "%s text is not yellow or orange" % label.name)
	screen.get_parent().queue_free()
	await process_frame


func _screen() -> Control:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var screen: Control = (load(SCREEN_PATH) as PackedScene).instantiate()
	holder.add_child(screen)
	await process_frame
	return screen


func _console_meshes(screen: Control) -> int:
	var console: Node = screen.find_child("Console", true, false)
	return console.find_children("*", "MeshInstance3D", true, false).size() if console != null else 0


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		var parent_space: Transform3D = (node.get_parent() as Node3D).global_transform.affine_inverse() * mesh_node.global_transform
		var b: AABB = parent_space * mesh_node.get_aabb()
		box = b if first else box.merge(b)
		first = false
	# In the stand's space (Console holder sits 0.45 above the floor).
	box.position.y += (node.get_parent() as Node3D).position.y
	return box


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("  FAIL ", label)
