extends SceneTree
## Headless tests for the title, pause and options menus (public API: menus/README.md).
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_menus.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PAUSE_PATH := "res://game/presentation/menus/pause_menu.tscn"
const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const PLAYGROUND_PATH := "res://game/presentation/menus/menus_playground.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_title()
	await _test_options()
	await _test_pause()
	await _test_playground()
	if _failures == 0:
		print("test_menus: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_title() -> void:
	var title: Control = _spawn(TITLE_PATH)
	await process_frame
	await process_frame
	_check(title.theme == load(THEME_PATH), "title uses the shared theme")
	var starts: Array[int] = [0]
	title.start_requested.connect(func() -> void: starts[0] += 1)

	var button: Button = title.get_node("%StartButton")
	_check(button.text == "Haz click para comenzar", "start button text matches the mockup")
	_check(button.has_focus(), "start button has keyboard focus")
	button.pressed.emit()
	_check(starts[0] == 1, "start button emits start_requested once")

	_push_action(&"ui_accept")
	await process_frame
	_check(starts[0] == 2, "ui_accept emits start_requested once")

	button.release_focus()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(30, 30)
	click.global_position = click.position
	root.push_input(click)
	await process_frame
	_check(starts[0] == 3, "a click anywhere emits start_requested")

	var room: Node3D = title.get_node("%TitleRoom")
	_check(room.get_viewport() is SubViewport and room.get_viewport().get_camera_3d() != null, "a live 3D room renders behind the title")
	_check(title.get_node_or_null("Backdrop") == null, "no flat 2D backdrop any more")
	var logo: Control = title.get_node("%Logo")
	_check(logo.custom_minimum_size.x > 900.0, "logo is laid out with the bundled bold font")
	var icon: Control = title.get_node("Center/Stack/Icons/RobotIcon")
	var start_pos: Vector3 = room.get_viewport().get_camera_3d().global_position
	await create_timer(0.5).timeout
	_check(not room.get_viewport().get_camera_3d().global_position.is_equal_approx(start_pos), "the 3D camera drifts")

	title.set_reduce_motion(true)
	await process_frame
	await process_frame
	_check(button.scale.is_equal_approx(Vector2.ONE), "reduce motion stops the button pulse")
	_check(room.reduce_motion and logo.reduce_motion and icon.reduce_motion, "reduce motion reaches the room, the logo and the tiles")
	_check(logo.get_shine_position() < 0.0 and is_equal_approx(icon.pop, 1.0), "reduce motion stops the shine and the intro pop")
	_check(title.get_node("Center/Stack/Slogan").text.contains("Estudiaste cinco años"), "slogan is shown")
	title.free()


func _test_options() -> void:
	var options: Control = _spawn(OPTIONS_PATH)
	await process_frame
	var volumes: Array = []
	var motion: Array = []
	var backs: Array[int] = [0]
	options.volume_change_requested.connect(func(c: StringName, v: float) -> void: volumes.append([c, v]))
	options.reduce_motion_change_requested.connect(func(on: bool) -> void: motion.append(on))
	options.back_requested.connect(func() -> void: backs[0] += 1)

	_check(is_equal_approx(options.get_volume(&"music"), 0.8), "sliders start at the provisional default")
	options.set_volume(&"music", 0.3)
	_check(is_equal_approx(options.get_volume(&"music"), 0.3) and volumes.is_empty(), "set_volume shows the value without emitting")
	options.set_volume(&"sfx", 4.0)
	_check(is_equal_approx(options.get_volume(&"sfx"), 1.0), "set_volume clamps to 1.0")
	options.set_volume(&"nope", 0.5)
	_check(options.get_volume(&"nope") == 0.0, "unknown channel is ignored")

	var slider: HSlider = options.get_node("%VolumeGrid").get_node("MasterSlider")
	slider.value = 0.45
	_check(volumes.size() == 1 and volumes[0][0] == &"master" and is_equal_approx(volumes[0][1], 0.45), "moving a slider emits volume_change_requested")

	var toggle: Button = options.get_node("%ReduceMotion")
	toggle.button_pressed = true
	_check(motion == [true], "toggling reduce motion emits the intent")
	_check(toggle.text.ends_with("Sí"), "reduce motion toggle shows its state as text")
	options.set_reduce_motion(false)
	_check(motion == [true] and not options.is_reduce_motion(), "set_reduce_motion does not emit")

	options.get_node("%BackButton").pressed.emit()
	_push_action(&"ui_cancel")
	await process_frame
	_check(backs[0] == 2, "Volver and ui_cancel emit back_requested")
	options.free()


func _test_pause() -> void:
	var pause: Control = _spawn(PAUSE_PATH)
	await process_frame
	await process_frame
	_check(pause.process_mode == Node.PROCESS_MODE_ALWAYS, "pause menu runs while the tree is paused")
	var resumes: Array[int] = [0]
	var quits: Array[int] = [0]
	var motion: Array = []
	pause.resume_requested.connect(func() -> void: resumes[0] += 1)
	pause.quit_requested.connect(func() -> void: quits[0] += 1)
	pause.reduce_motion_change_requested.connect(func(on: bool) -> void: motion.append(on))

	var resume_button: Button = pause.get_node("%ResumeButton")
	_check(resume_button.has_focus(), "Reanudar has keyboard focus")
	resume_button.pressed.emit()
	_check(resumes[0] == 1, "Reanudar emits resume_requested")
	_push_action(&"ui_cancel")
	await process_frame
	_check(resumes[0] == 2, "ui_cancel emits resume_requested")
	pause.get_node("%QuitButton").pressed.emit()
	_check(quits[0] == 1, "Salir emits quit_requested")

	pause.get_node("%OptionsButton").pressed.emit()
	_check(pause.is_options_open(), "Opciones opens the embedded options")
	pause.get_node("OptionsMenu/%ReduceMotion").button_pressed = true
	_check(motion == [true], "pause forwards reduce_motion_change_requested")
	_push_action(&"ui_cancel")
	await process_frame
	_check(not pause.is_options_open() and resumes[0] == 2, "ui_cancel in options goes back without resuming")
	pause.free()


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	playground.get_node("TitleMenu").start_requested.emit()
	_check(playground.get_node("PauseMenu").visible, "playground shows the pause menu after start")
	playground.get_node("PauseMenu").reduce_motion_change_requested.emit(true)
	_check(playground.get_node("TitleMenu").reduce_motion, "playground wires reduce motion to the title")
	playground.free()


func _spawn(path: String) -> Control:
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	return scene


func _push_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
