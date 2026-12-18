extends SceneTree
## Headless tests for #188: the WasteStation leisure screen. It opens its activity,
## asks for the start and the end of a session (rules of #160 are R2's), runs a small
## low-poly 3D game and gives the control back when the player leaves.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_waste_station.gd

const SCREEN_PATH := "res://game/presentation/hud/waste_station_screen.tscn"
const PLAYGROUND_PATH := "res://game/presentation/hud/waste_station_playground.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_model_injection()
	await _test_boot_chime_waits_for_power_on()
	await _test_boot_intro()
	await _test_session_intents()
	await _test_game_runs()
	await _test_cartridges()
	await _test_fog_rng_and_single_roll()
	await _test_integration_sources()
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


## The screen is built when the game starts: the console's boot chime must wait until
## the player switches the console on, never play while the screen is being built.
func _test_boot_chime_waits_for_power_on() -> void:
	var screen: Control = await _screen()
	_check(screen.get_node_or_null(^"BootSound") == null, "building the screen plays no boot chime")
	screen.power_on()
	var boot := screen.get_node_or_null(^"BootSound") as AudioStreamPlayer
	_check(boot != null and boot.stream != null and boot.stream.resource_path.ends_with("ws_boot.wav"), "power_on() plays the Waste Station chime")
	screen.power_on()
	_check(screen.find_children("BootSound*", "AudioStreamPlayer", false, false).size() == 1, "switching it on again reuses the same player")
	screen.get_parent().free()


## Switching the console on plays its own 3D low-poly intro (emblem + extruded
## «WASTE STATION») with the chime, then the catalog. Any key skips it.
func _test_boot_intro() -> void:
	var screen: Control = await _screen()
	screen.enable_tv_catalog()
	await process_frame
	_check(not screen.is_booting() and screen.get_node_or_null(^"BootIntro") == null, "building the screen shows no boot intro")
	screen.power_on()
	await process_frame
	var intro: Control = screen.get_node_or_null(^"BootIntro")
	_check(screen.is_booting() and intro != null and intro.visible, "power_on() shows the boot intro")
	_check(intro != null and screen.get_child(screen.get_child_count() - 1) == intro, "the intro covers the catalog")
	var words: Array = []
	var meshes := 0
	if intro != null:
		for node: Node in intro.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
			if (node as MeshInstance3D).mesh is TextMesh:
				words.append(((node as MeshInstance3D).mesh as TextMesh).text)
		_check(not intro.has_method("_draw") and not intro.get_script().source_code.contains("func _draw"), "the intro draws no 2D art")
	_check(meshes >= 3 and words.has("WASTE STATION"), "the intro is a 3D emblem with an extruded «WASTE STATION» (%d meshes, %s)" % [meshes, words])
	var index: int = screen._tv_catalog.index
	_push_key(KEY_RIGHT)
	await process_frame
	_check(screen._tv_catalog.index == index, "the catalog ignores the key that skips the intro")
	await create_timer(0.5).timeout
	_check(not screen.is_booting() and screen.get_node_or_null(^"BootIntro") == null, "any key skips the intro")
	_check(screen.get_screen_state() == &"catalog", "after the intro the catalog shows")

	screen.power_on()
	await create_timer(3.4).timeout
	_check(not screen.is_booting(), "the intro ends by itself in about 2.5 s")

	screen.reduce_motion = true
	screen.power_on()
	await process_frame
	_check(screen.is_booting(), "with reduce_motion the intro still shows")
	await create_timer(0.9).timeout
	_check(not screen.is_booting(), "with reduce_motion the intro is a short fade")

	screen.reduce_motion = false
	screen.power_on()
	await process_frame
	screen.open_menu(0)
	await process_frame
	_check(not screen.is_booting() and screen.get_screen_state() == &"menu", "opening a cabinet ends the intro at once")
	screen.get_parent().free()
	await process_frame


func _push_key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	root.push_input(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release)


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
	_check(screen._taco.visible and not screen.find_child("Showroom", true, false).visible,
		"the Taco Express module replaces the showroom")
	_check(screen._taco.get_phase() == screen._taco.PHASE_COUNTDOWN, "cartridge 0 starts the Taco Express run")
	screen.get_parent().free()


func _test_game_runs() -> void:
	var screen: Control = await _screen()
	screen.jump()
	_check(screen.get_runner_height() == 0.0, "no jumping before a session")
	screen.set_session_active(true)
	for tick in 200:
		screen.step(1.0 / 60.0)
	_check(screen._taco.get_phase() == screen._taco.PHASE_RUNNING, "the Taco Express countdown ends")
	screen._taco.clear_world()
	screen.jump()
	screen.step(0.1)
	_check(screen.get_runner_height() > 0.2, "jump lifts the Taco Express runner")
	for k in 120:
		screen.step(1.0 / 60.0)
	_check(screen.get_runner_height() == 0.0, "the Taco Express runner lands")
	# Lane and slide routing.
	var lane_before: int = screen._taco.get_lane()
	screen.change_lane(-1)
	for k in 30:
		screen.step(1.0 / 60.0)
	_check(screen._taco.get_lane() == lane_before - 1, "change_lane(-1) reaches the left lane")
	screen.slide()
	_check(screen._taco.is_sliding(), "slide() starts the Taco Express slide")
	# Space jumps; S slides; A/D change lanes through the shared input router.
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	screen._unhandled_input(space)
	screen.step(0.05)
	_check(screen.get_runner_height() > 0.0, "Espacio jumps the Taco Express runner")
	var down := InputEventKey.new()
	down.physical_keycode = KEY_DOWN
	down.pressed = true
	screen._unhandled_input(down)
	_check(screen._taco.is_sliding(), "Flecha abajo slides the Taco Express runner")
	var right := InputEventKey.new()
	right.physical_keycode = KEY_D
	right.pressed = true
	screen._unhandled_input(right)
	for k in 20:
		screen.step(1.0 / 60.0)
	_check(screen._taco.get_lane() == 1, "D changes to the right lane")
	var left := InputEventKey.new()
	left.physical_keycode = KEY_A
	left.pressed = true
	screen._unhandled_input(left)
	for k in 20:
		screen.step(1.0 / 60.0)
	_check(screen._taco.get_lane() == 0, "A changes to the left lane")
	screen._taco.restart()
	for k in 200:
		screen.step(1.0 / 60.0)
	var up_w := InputEventKey.new()
	up_w.physical_keycode = KEY_W
	up_w.pressed = true
	screen._unhandled_input(up_w)
	screen.step(0.05)
	_check(screen.get_runner_height() > 0.0, "W jumps the Taco Express runner")
	var score: Label = screen.find_child("Score", true, false)
	_check(score.text != "", "the Taco Express status is shown in the HUD: %s" % score.text)
	# R restarts the Taco run.
	var restart_key := InputEventKey.new()
	restart_key.physical_keycode = KEY_R
	restart_key.pressed = true
	screen._unhandled_input(restart_key)
	_check(screen._taco.get_phase() == screen._taco.PHASE_COUNTDOWN, "R restarts the Taco Express run")
	screen.set_session_active(false)
	screen.get_parent().free()
	await process_frame


func _test_integration_sources() -> void:
	var source: String = FileAccess.get_file_as_string("res://game/presentation/hud/scripts/waste_station_screen.gd")
	for token in ["_obstacles", "_passed", "_stripes", "_respawn(", "_farthest_x(", "RUNNER_X",
			"OBSTACLE_COUNT", "jump_speed", "game_speed", "func _build_game(", "func _reset_game("]:
		_check(not source.contains(token), "the old embedded Taco runner is gone (%s)" % token)
	var screen: Control = await _screen()
	_check(screen.find_child("Game", true, false) == null, "the screen no longer builds a second Taco track")
	_check(screen._taco.get_menu_data()["title"] == "Taco Express", "cartridge 0 is the Taco Express module")
	_check(screen._doom.get_menu_data()["icon_draw_key"] == "horned_crt", "cartridge 4 is the Infernal Resources module")
	screen.open_menu(4)
	var doom = screen._doom   # building it is explicit: the accessor never builds
	_check(screen.get_cartridge_module() == doom, "the Doom menu exposes its module")
	screen.open_menu(0)
	var taco = screen._taco
	_check(screen.get_cartridge_module() == taco, "the Taco menu exposes its module")
	screen.get_parent().free()
	await process_frame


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
	_check(picker.item_count == 5, "five cartridges are selectable")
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
	orbit._finished = true
	orbit._finale_time = 0.0
	for _tick in 150:
		orbit.step(0.04, Vector2.ZERO)
	_check(orbit._finale_ring.scale.x <= 2.001 and orbit._finale_ring.scale.y <= 2.001 and orbit._finale_ring.scale.z <= 2.001,
		"Órbita Neón finale ring scale caps at 2.0 (got %.2f)" % orbit._finale_ring.scale.x)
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
	# Cartridge 4: the Doom adapter.
	picker.select(4)
	screen.set_session_active(true)
	var doom = screen._doom
	_check(doom.is_started() and doom.visible, "cartridge 4 starts the Infernal Resources module")
	_check(doom._hud_layer.visible and screen._hud.title_label.visible and screen._exit.visible,
		"the Doom HUD and the shared title/exit chrome are visible")
	_check(not screen._hud.score_label.visible and not screen._hud.status_label.visible,
		"the generic score/status are hidden for Doom")
	_check(not screen._sun.visible, "the shared showroom sun is disabled while Doom runs")
	_check(doom._sun.visible, "Doom keeps its own hell sun")
	# Mouse motion looks; the arrows no longer turn the camera.
	var yaw_before: float = doom._yaw
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(120.0, 0.0)
	screen._input(motion)
	_check(not is_equal_approx(doom._yaw, yaw_before), "mouse motion turns the Doom camera (%.3f -> %.3f)" % [yaw_before, doom._yaw])
	var yaw_turn: float = doom._yaw
	var pitch_turn: float = doom._pitch
	Input.action_press(&"ui_left")
	Input.action_press(&"ui_up")
	screen.step(0.2)
	Input.action_release(&"ui_left")
	Input.action_release(&"ui_up")
	_check(is_equal_approx(doom._yaw, yaw_turn) and is_equal_approx(doom._pitch, pitch_turn), "arrows do not turn the Doom camera")
	var visible_suns := 0
	for node in screen._viewport.find_children("*", "DirectionalLight3D", true, false):
		if (node as DirectionalLight3D).is_visible_in_tree():
			visible_suns += 1
	_check(visible_suns == 1, "exactly one directional light is visible in the TV viewport (%d)" % visible_suns)
	var ammo_before: int = doom.get_ammo()
	doom._fire_cooldown = 0.0
	var space_key := InputEventKey.new()
	space_key.physical_keycode = KEY_SPACE
	space_key.pressed = true
	var height_before: float = doom._player.y
	screen._unhandled_input(space_key)
	screen.step(0.05)
	_check(doom._player.y > height_before and doom.get_ammo() == ammo_before, "Space jumps and does not shoot")
	doom._player.y = 0.0
	doom._vertical_speed = 0.0
	doom._fire_cooldown = 0.0
	var enter_key := InputEventKey.new()
	enter_key.physical_keycode = KEY_ENTER
	enter_key.pressed = true
	screen._unhandled_input(enter_key)
	_check(doom.get_ammo() == ammo_before - 1, "Enter shoots through the shared input router")
	doom._owned[1] = true
	var weapon_two := InputEventKey.new()
	weapon_two.physical_keycode = KEY_2
	weapon_two.pressed = true
	screen._unhandled_input(weapon_two)
	_check(doom.get_weapon() == 1, "2 selects the shotgun through the shared input router")
	var weapon_one := InputEventKey.new()
	weapon_one.physical_keycode = KEY_1
	weapon_one.pressed = true
	screen._unhandled_input(weapon_one)
	_check(doom.get_weapon() == 0, "1 selects the pistol through the shared input router")
	var use_key := InputEventKey.new()
	use_key.physical_keycode = KEY_E
	use_key.pressed = true
	doom._player = Vector3(0.6, 0, 0.0)
	doom._keys[0] = true
	screen._unhandled_input(use_key)
	_check(doom.is_door_open(0), "E opens the blue door through the shared input router")
	doom._fire_cooldown = 0.0
	ammo_before = doom.get_ammo()
	var shoot_click := InputEventMouseButton.new()
	shoot_click.button_index = MOUSE_BUTTON_LEFT
	shoot_click.pressed = true
	screen._gui_input(shoot_click)
	_check(doom.get_ammo() == ammo_before - 1, "left click shoots through the shared input router")
	screen.step(0.016)
	_check(doom.get_room_name() == "Recepción del Piso 13", "Doom steps in its first room")
	doom._player = Vector3(11.5, 0.0, 6.2)
	doom._keys[1] = true
	var use_click := InputEventMouseButton.new()
	use_click.button_index = MOUSE_BUTTON_RIGHT
	use_click.pressed = true
	screen._gui_input(use_click)
	_check(doom.is_door_open(1), "right click opens the red door")
	var restart_key := InputEventKey.new()
	restart_key.physical_keycode = KEY_R
	restart_key.pressed = true
	screen._unhandled_input(restart_key)
	_check(doom.get_health() == 100.0 and doom.get_kills() == 0, "R restarts the Doom run")
	doom._victory = true
	var credits_key := InputEventKey.new()
	credits_key.physical_keycode = KEY_C
	credits_key.pressed = true
	screen._unhandled_input(credits_key)
	_check(doom.is_credits_visible(), "C opens Doom credits on victory")
	screen._unhandled_input(credits_key)
	_check(not doom.is_credits_visible(), "C closes Doom credits")
	doom._victory = true
	var victory_enter := InputEventKey.new()
	victory_enter.physical_keycode = KEY_ENTER
	victory_enter.pressed = true
	screen._unhandled_input(victory_enter)
	_check(doom.is_credits_visible(), "Enter toggles Doom credits on victory")
	doom._victory = false
	screen.set_session_active(false)
	_check(not doom.is_started() and not doom.visible, "ending the session stops and hides Doom")
	_check(screen._sun.visible, "the shared showroom sun is restored after Doom")
	screen.get_parent().free()


func _test_fog_rng_and_single_roll() -> void:
	var fog_source: String = FileAccess.get_file_as_string("res://game/presentation/hud/arcade/waste_fog_game.gd")
	_check(not fog_source.contains(" randf(") and not fog_source.contains(" randf_range("),
		"waste_fog_game.gd does not call global randf()/randf_range()")
	var screen: Control = await _screen()
	var fog = screen._fog_game
	_check(fog.get("_rng") is RandomNumberGenerator, "waste_fog_game owns an instance RandomNumberGenerator")
	_check(fog.has_method("get_habit_rolls") and int(fog.get_habit_rolls()) == 0,
		"Paso de Niebla does not roll shadow habits in _ready() before start()")
	var any_nonzero_before := false
	for mark: float in fog._shadow_mark:
		if not is_zero_approx(mark):
			any_nonzero_before = true
			break
	_check(not any_nonzero_before, "shadow marks remain unrolled before start()")
	fog.start(screen._camera)
	_check(fog.has_method("get_habit_rolls") and int(fog.get_habit_rolls()) == 1,
		"Paso de Niebla rolls shadow habits once on start()")
	if fog.has_method("set_seed"):
		fog.set_seed(4242)
		fog.start(screen._camera)
		var roam_a: PackedByteArray = fog._shadow_roam.duplicate()
		var mark_a: PackedFloat32Array = fog._shadow_mark.duplicate()
		fog.set_seed(4242)
		fog.start(screen._camera)
		_check(fog._shadow_roam == roam_a and fog._shadow_mark == mark_a,
			"Paso de Niebla instance RNG is reproducible with set_seed()")
	else:
		_check(false, "Paso de Niebla exposes set_seed() for instance RNG")
	fog.stop()
	screen.get_parent().free()
	await process_frame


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


## The shared palette rule of 2/12 still holds for the house chrome; the four
## cabinets now carry their own palette on purpose. This check keeps the invariants
## that still matter here: thin outlines, opaque text and real styleboxes. The
## per-cabinet distinctness is asserted by test_arcade_menus.gd.
func _test_palette() -> void:
	var screen: Control = await _screen()
	for label: Label in screen.find_children("*", "Label", true, false):
		_check(label.get_theme_constant(&"outline_size") <= 6, "%s has a thin outline" % label.name)
		var color: Color = label.get_theme_color(&"font_color")
		_check(color.a > 0.45, "%s text is opaque enough" % label.name)
	for button_name in ["Play", "Exit"]:
		var button: Button = screen.find_child(button_name, true, false)
		var normal := button.get_theme_stylebox(&"normal") as StyleBoxFlat
		var focus := button.get_theme_stylebox(&"focus") as StyleBoxFlat
		_check(normal != null and normal.bg_color.a > 0.2, "%s has a filled or framed normal state" % button_name)
		_check(focus != null and focus.border_color.a > 0.5 and focus.border_width_top <= 2,
			"%s focus is a thin border" % button_name)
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
