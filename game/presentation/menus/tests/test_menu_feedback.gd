extends SceneTree
## Headless tests for the team feedback of 2/12 on the menus (#177):
## - coming back from a submenu selects the entry again WITHOUT the light sweep
##   (it only plays when the player really presses a button);
## - (team, 7/12, animated glass buttons) the selected button lifts to hot_scale with a
##   soft overshoot, and a press squashes it and springs back to that lift;
## - short palette and less contrast: thin light focus ring (no yellow, no glow,
##   no growth), no yellow headers or values, thin borders. The «VibeLiving» logo
##   keeps its yellow.
## - (C1, 8/12) every button rests as one rounded rectangle and rounds out into a
##   capsule while selected; reduce_motion keeps the rectangle.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_menu_feedback.gd

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PAUSE_PATH := "res://game/presentation/menus/pause_menu.tscn"
const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const CONFIRM_PATH := "res://game/presentation/menus/confirm_panel.tscn"

var _failures: int = 0


func _initialize() -> void:
	await _test_title_back_from_options()
	await _test_title_back_from_confirm()
	await _test_pause_back_from_options()
	await _test_press_plays_the_sweep()
	await _test_focus_look()
	await _test_capsule_morph()
	await _test_palette()
	if _failures == 0:
		print("test_menu_feedback: all checks passed")
	else:
		printerr("test_menu_feedback: %d failure(s)" % _failures)
	quit(_failures)


func _test_title_back_from_options() -> void:
	var title: Control = await _spawn(TITLE_PATH)
	title.set_save_status(&"READY")
	await process_frame
	var options_button: Button = title.get_node("%OptionsButton")
	options_button.grab_focus()
	await create_timer(0.6).timeout
	options_button.pressed.emit()
	await process_frame
	_check(title.is_options_open(), "title: Opciones opens the options")
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_options_open() and options_button.has_focus(), "title: going back selects Opciones again")
	await _check_quiet_return(options_button, "title: back from Opciones")
	title.free()


func _test_title_back_from_confirm() -> void:
	var title: Control = await _spawn(TITLE_PATH)
	title.set_save_status(&"READY")
	await process_frame
	var new_game: Button = title.get_node("%NewGameButton")
	new_game.grab_focus()
	await create_timer(0.6).timeout
	new_game.pressed.emit()
	await process_frame
	_check(title.is_confirm_open(), "title: Nueva partida asks first")
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_confirm_open() and new_game.has_focus(), "title: cancelling selects Nueva partida again")
	await _check_quiet_return(new_game, "title: back from ¿Seguro?")
	title.free()


func _test_pause_back_from_options() -> void:
	var pause: Control = await _spawn(PAUSE_PATH)
	await create_timer(0.6).timeout
	var options_button: Button = pause.get_node("%OptionsButton")
	options_button.pressed.emit()
	await process_frame
	_check(pause.is_options_open(), "pause: Opciones opens the options")
	_push_action(&"ui_cancel")
	await process_frame
	await process_frame  # show_main() grabs the focus deferred
	_check(not pause.is_options_open() and options_button.has_focus(), "pause: going back selects Opciones again")
	await _check_quiet_return(options_button, "pause: back from Opciones")
	pause.free()


## The selection comes back with the highlight and the lift only: no sweep, and the
## scale settles on the button's hot_scale (never past the overshoot).
func _check_quiet_return(button: Button, label: String) -> void:
	var swept: bool = false
	var overshoot: bool = false
	for i in 20:
		swept = swept or button.is_shining() or _shine_progress(button) > -1.0
		overshoot = overshoot or button.scale.x > button.hot_scale + 0.05
		await process_frame
	await create_timer(0.3).timeout
	_check(button.is_hot(), "%s: the entry keeps the selected look" % label)
	_check(not swept, "%s: no light sweep" % label)
	_check(not overshoot and is_equal_approx(button.scale.x, button.hot_scale), "%s: settles on the lift (%.3f)" % [label, button.scale.x])


func _test_press_plays_the_sweep() -> void:
	var pause: Control = await _spawn(PAUSE_PATH)
	await create_timer(0.6).timeout
	var resume: Button = pause.get_node("%ResumeButton")
	_check(resume.has_focus() and not resume.is_shining(), "the selected button is quiet before the press")
	resume.button_down.emit()
	await process_frame
	await process_frame
	_check(resume.is_shining() and _shine_progress(resume) > -1.0, "pressing a button plays the light sweep")
	resume.button_up.emit()
	await create_timer(0.6).timeout
	var settled: float = resume.hot_scale if resume.is_hot() else 1.0
	_check(not resume.is_shining() and is_equal_approx(resume.scale.x, settled) and resume.self_modulate.is_equal_approx(Color.WHITE), "the sweep, the squash and the flash end on the lift")
	pause.set_reduce_motion(true)
	resume.button_down.emit()
	await process_frame
	_check(not resume.is_shining(), "with reduce motion the press plays no sweep")
	pause.free()


func _test_capsule_morph() -> void:
	var title: Control = await _spawn(TITLE_PATH)
	title.set_save_status(&"READY")
	await process_frame
	var continue_button: Button = title.get_node("%ContinueButton")
	var new_game: Button = title.get_node("%NewGameButton")
	continue_button.grab_focus()
	await create_timer(0.4).timeout
	var rest: int = _radius(new_game)
	_check(not new_game.is_hot() and rest > 0 and rest < new_game.size.y * 0.5 - 4.0,
		"a resting button is a rounded rectangle (radius %d, height %.0f)" % [rest, new_game.size.y])
	new_game.grab_focus()
	await create_timer(0.4).timeout
	_check(new_game.is_hot() and _radius(new_game) >= int(new_game.size.y * 0.5) - 1,
		"the selected button rounds out into a capsule (radius %d)" % _radius(new_game))
	_check(_radius(continue_button) == rest, "the previous button returns to the rectangle")
	new_game.reduce_motion = true
	continue_button.grab_focus()
	await create_timer(0.4).timeout
	new_game.grab_focus()
	await create_timer(0.4).timeout
	_check(_radius(new_game) == rest, "reduce_motion keeps the rectangle while selected")
	title.free()


## Corner radius of the box the button draws right now.
func _radius(button: Button) -> int:
	var box := button.get_theme_stylebox(&"normal") as StyleBoxFlat
	return box.corner_radius_top_left if box != null else -1


func _test_focus_look() -> void:
	var pause: Control = await _spawn(PAUSE_PATH)
	var quit_button: Button = pause.get_node("%QuitButton")
	quit_button.grab_focus()
	await create_timer(0.3).timeout
	_check(is_equal_approx(quit_button.scale.x, quit_button.hot_scale), "a focused button lifts to hot_scale (%.3f)" % quit_button.scale.x)
	quit_button.reduce_motion = true
	quit_button.release_focus()
	await process_frame
	_check(quit_button.scale.is_equal_approx(Vector2.ONE), "reduce_motion keeps the button at its size")
	_check(_is_thin_light_ring(quit_button.get_theme_stylebox(&"focus")), "menu focus is a thin light ring (TEXT_MUTED, 2 px)")
	_check(_border_at_most(quit_button.get_theme_stylebox(&"normal"), 2) and _border_at_most(quit_button.get_theme_stylebox(&"pressed"), 2), "menu buttons have thin borders")
	pause.free()
	var title: Control = await _spawn(TITLE_PATH)
	var start: Button = title.get_node("%StartButton")
	_check(_is_thin_light_ring(start.get_theme_stylebox(&"focus")), "the start button focus is the same thin light ring")
	_check(_border_at_most(start.get_theme_stylebox(&"normal"), 2), "the start button has a thin border")
	title.free()
	var options: Control = await _spawn(OPTIONS_PATH)
	var slider: HSlider = options.get_node("%VolumeGrid").get_node("MasterSlider")
	_check(_is_thin_light_ring(slider.get_theme_stylebox(&"focus")), "slider focus is the same thin light ring")
	_check(_border_at_most(slider.get_theme_stylebox(&"slider"), 2), "slider track has a thin border")
	options.free()


func _test_palette() -> void:
	for path: String in [PAUSE_PATH, OPTIONS_PATH, CONFIRM_PATH]:
		var menu: Control = await _spawn(path)
		var header: Control = menu.get_node("%Header")
		_check(header.first_color == Palette.TEXT, "%s header uses the text color, not yellow" % path.get_file())
		_check(header.outline_size <= 10 and header.shine_period <= 0.0, "%s header has a thin outline and no glow" % path.get_file())
		var panel: StyleBoxFlat = menu.get_node("%Panel").get_theme_stylebox(&"panel")
		_check(panel.border_color == Palette.PANEL_BORDER and _border_at_most(panel, 2), "%s panel has a thin PANEL_BORDER border" % path.get_file())
		var particles: Array[Node] = menu.find_children("*", "CPUParticles2D", true, false)
		particles.append_array(menu.find_children("*", "GPUParticles2D", true, false))
		_check(particles.is_empty(), "%s has no particles (only the title screen has them)" % path.get_file())
		menu.free()
	var options: Control = await _spawn(OPTIONS_PATH)
	var value: Label = options.get_node("%VolumeGrid").get_node("MasterValue")
	_check(value.get_theme_color(&"font_color") == Palette.TEXT and value.get_theme_constant(&"outline_size") == 0, "option values are plain text, no yellow, no outline")
	_check(is_zero_approx((options.get_node("Center/Panel/Margin/Stack/Divider") as ColorRect).color.a) and is_zero_approx(options.get_node("%Panel").self_modulate.a), "options are translucent like the pause: no panel, no divider")
	options.free()
	var pause: Control = await _spawn(PAUSE_PATH)
	var warning: Label = pause.get_node("%QuitWarning")
	_check(warning.get_theme_color(&"font_color") == Palette.TEXT_MUTED, "the exit warning is muted text while Salir is not selected")
	pause.get_node("%QuitButton").grab_focus()
	_check(warning.get_theme_color(&"font_color") == Palette.TEXT, "selecting Salir brightens it to TEXT, not yellow")
	pause.free()
	var title: Control = await _spawn(TITLE_PATH)
	title.set_save_status(&"CORRUPT")
	await process_frame
	_check(title.get_node("%NoticeText").get_theme_color(&"font_color") == Palette.TEXT, "the damaged save notice is plain text, not yellow")
	_check(title.get_node("%Logo").second_color == Palette.BRAND_YELLOW, "the «VibeLiving» logo keeps its yellow")
	_check(title.get_node("Center/Stack/Slogan").get_theme_constant(&"outline_size") <= 4, "the slogan outline is thin")
	title.free()


func _is_thin_light_ring(box: StyleBox) -> bool:
	var flat := box as StyleBoxFlat
	return flat != null and not flat.draw_center and flat.border_color == Palette.TEXT_MUTED \
		and flat.border_width_left == 2 and flat.border_width_top == 2 and flat.border_width_right == 2 and flat.border_width_bottom == 2 \
		and flat.shadow_size == 0


func _border_at_most(box: StyleBox, width: int) -> bool:
	var flat := box as StyleBoxFlat
	return flat != null and maxi(maxi(flat.border_width_left, flat.border_width_right), maxi(flat.border_width_top, flat.border_width_bottom)) <= width


func _shine_progress(button: Button) -> float:
	for child in button.get_children(true):
		if child.name == &"Shine":
			return float(((child as ColorRect).material as ShaderMaterial).get_shader_parameter(&"progress"))
	return -1.0


func _spawn(path: String) -> Control:
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	root.add_child(holder)
	var scene: Control = (load(path) as PackedScene).instantiate()
	holder.add_child(scene)
	scene.tree_exited.connect(holder.queue_free)
	await process_frame
	await process_frame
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
