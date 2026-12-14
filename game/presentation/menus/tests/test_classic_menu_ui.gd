extends SceneTree
## Headless checks for the classic title and pause layout, focus, and fit.

const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PAUSE_PATH := "res://game/presentation/menus/pause_menu.tscn"
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
# The game scales this logical canvas when the physical window is smaller.
const CANVAS_SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(2520, 1080)]

var _failures: int = 0


func _initialize() -> void:
	await _test_start_screen()
	await _test_title_entries()
	await _test_title_navigation()
	await _test_pause_chrome()
	await _test_secondary_states()
	await _test_layout()
	_test_signals()
	if _failures == 0:
		print("test_classic_menu_ui: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_start_screen() -> void:
	var title: Control = await _spawn_title(Vector2(1920, 1080), &"")
	var start: Button = title.get_node("%StartButton")
	var logo: Control = title.get_node("%Logo")
	_check(start.is_visible_in_tree() and not title.get_node("%Entries").visible, "the start button is shown before the save entries")
	var icons: Control = title.get_node("Center/Stack/Icons")
	var robot: Control = icons.get_node("RobotIcon")
	var sparkle: Control = icons.get_node("SparkleIcon")
	var code: Control = icons.get_node("CodeIcon")
	_check(icons.is_visible_in_tree(), "the four tool tiles are visible")
	_check(robot.position.y > sparkle.position.y + 30.0 and code.position.y > sparkle.position.y + 30.0, "the tool tiles sit on an upward arch")
	_check(robot.rotation < -0.25 and code.rotation > 0.25, "the outer tiles tilt along the arch")
	_check(logo.show_sparks and logo.outline_size > 0 and logo.depth > 0.0, "the wordmark has sparks, outline and depth")
	var normal := start.get_theme_stylebox(&"normal") as StyleBoxFlat
	_check(normal != null and normal.bg_color.g > normal.bg_color.r and normal.bg_color.g > normal.bg_color.b and normal.bg_color.a < 1.0 and normal.corner_detail > 1,
		"the start button is green glass (nearly opaque over the room) with round corners")
	_check(_is_light_ring(start.get_theme_stylebox(&"focus")), "start: focus is the crisp 2 px light ring")
	var slogan: Label = title.get_node("Center/Stack/Slogan")
	var slogan_width: float = slogan.get_theme_font(&"font").get_string_size(slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slogan.get_theme_font_size(&"font_size")).x
	_check(absf(slogan_width - start.size.x) <= start.size.x * 0.06, "start: the slogan matches the start button width")
	start.pressed.emit()
	await create_timer(0.45).timeout
	_check(title.get_node("Center").modulate.a < 0.05, "start: the title content fades with the exit transition")
	title.free()


func _test_title_entries() -> void:
	var title: Control = await _spawn_title(Vector2(1920, 1080), &"READY")
	var entries: Control = title.get_node("%Entries")
	var continue_button: Button = title.get_node("%ContinueButton")
	var new_game: Button = title.get_node("%NewGameButton")
	var options: Button = title.get_node("%OptionsButton")
	var quit: Button = title.get_node("%QuitButton")
	_check(entries is VBoxContainer and entries.visible, "save entries are stacked vertically")
	_check(continue_button.position.y < new_game.position.y, "Continuar is above Nueva partida")
	_check(new_game.get_global_rect().end.y <= options.get_global_rect().position.y, "the secondary actions sit below Nueva partida")
	_check(options.get_global_rect().position.x < quit.get_global_rect().position.x and is_equal_approx(options.get_global_rect().position.y, quit.get_global_rect().position.y), "Opciones and Salir share the bottom row")
	var quiet := options.get_theme_stylebox(&"normal") as StyleBoxFlat
	options.grab_focus()
	await process_frame
	var hot := options.get_theme_stylebox(&"normal") as StyleBoxFlat
	_check(options.is_hot() and hot.bg_color != quiet.bg_color, "focus: the selected button uses the lighter fill")
	_check(hot.bg_color.get_luminance() > quiet.bg_color.get_luminance(), "focus: the selected button is brighter than the idle one")
	_check(_is_light_ring(options.get_theme_stylebox(&"focus")), "focus: buttons use the thin 2 px light ring")
	_check(options.scale.is_equal_approx(Vector2.ONE), "focus: selection does not grow the card")
	title.free()


func _test_title_navigation() -> void:
	var title: Control = await _spawn_title(Vector2(1920, 1080), &"READY")
	var continue_button: Button = title.get_node("%ContinueButton")
	var new_game: Button = title.get_node("%NewGameButton")
	var options: Button = title.get_node("%OptionsButton")
	var quit: Button = title.get_node("%QuitButton")
	_check(continue_button.has_focus(), "keyboard: READY starts on Continuar")
	_push_key(KEY_DOWN)
	await process_frame
	_check(new_game.has_focus(), "keyboard: down moves to Nueva partida")
	quit.grab_focus()
	_push_key(KEY_LEFT)
	await process_frame
	_check(options.has_focus(), "keyboard: left moves from Salir to Opciones")
	quit.grab_focus()
	options.mouse_entered.emit()
	_check(options.has_focus() and not quit.is_hot(), "mouse: hovering a button steals the selection from the keyboard")
	options.pressed.emit()
	await process_frame
	_check(title.is_options_open(), "options: the Opciones button still opens the embedded options")
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_options_open() and options.has_focus(), "options: going back selects the Opciones button")
	title.free()


func _test_pause_chrome() -> void:
	var pause: Control = await _spawn_pause(Vector2(1920, 1080))
	var resume: Button = pause.get_node("%ResumeButton")
	var options: Button = pause.get_node("%OptionsButton")
	var quit: Button = pause.get_node("%QuitButton")
	_check(resume.has_focus(), "pause: Reanudar starts selected")
	var title_button: Button = pause.get_node("%TitleButton")
	var ring: Container = pause.get_node("%Ring")
	var center: Vector2 = ring.get_global_rect().get_center()
	var distances: Array = [resume, options, title_button, quit].map(func(b: Button) -> float: return b.get_global_rect().get_center().distance_to(center))
	_check(distances.min() > 100.0 and resume.get_global_rect().get_center().distance_to(options.get_global_rect().get_center()) > 200.0, "pause actions sit on a ring around the middle (concept B)")
	# Ribbon redesign: the entries are adjacent segments of one band, no names around it
	# and no disc; the pointed segment is lit and the middle names it.
	_check(ring.get_band().y - ring.get_band().x > 60.0 and ring.get_segment_hot(0) > 0.9 and ring.get_segment_hot(1) < 0.1, "pause: the selected segment of the band is lit, the rest idle")
	_check(ring.find_children("Name*", "Label", false, false).is_empty() and ring.find_children("Shape*", "", false, false).is_empty(), "pause: no names around the ring and no separate figures")
	_check([resume, options, title_button, quit].all(func(b: Button) -> bool: return is_zero_approx(b.modulate.a) and b.hit_polygon.size() > 8), "pause: the buttons draw nothing; each clicks on its whole segment")
	var aim: Vector2 = center + Vector2.from_angle(deg_to_rad(-90.0 + 90.0 * 2)) * ring.radius.x
	var motion := InputEventMouseMotion.new()
	motion.position = aim
	motion.global_position = aim
	root.push_input(motion, true)  # viewport coordinates, whatever the window size
	await process_frame
	_check(title_button.has_focus() and ring.get_caption() == "Título" and pause.get_node("%Ring/Detail").text.contains("progreso"), "pause: pointing a segment with the mouse swaps the name and detail in the middle")
	var gap: float = pause.get_node("%Ring/Detail").position.y - (pause.get_node("%Ring/Caption").position.y + pause.get_node("%Ring/Caption").size.y)
	_check(gap <= 0.0, "pause: the detail sits right under the name (tight gap)")
	var to_screen: Transform2D = ring.get_global_transform()
	_click(to_screen * (ring.size * 0.5))
	await process_frame
	_check(not pause.is_options_open(), "pause: a click in the hole of the ring does nothing")
	# Far from the middle of the Opciones segment (outside its button rect), near its rim.
	_click(to_screen * (ring.size * 0.5 + Vector2.from_angle(deg_to_rad(-90.0 + 90.0 + 25.0)) * (ring.get_band().y - 8.0)))
	await process_frame
	_check(pause.is_options_open(), "pause: a click anywhere on a segment presses it")
	pause.show_main()
	await process_frame
	resume.grab_focus()
	await process_frame
	for button: Button in [resume, options, quit]:
		_check(_is_light_ring(button.get_theme_stylebox(&"focus")), "pause: %s uses the thin light ring" % button.name)
	_push_key(KEY_DOWN)
	await process_frame
	_check(options.has_focus(), "pause: down moves to Opciones")
	_push_key(KEY_DOWN)
	await process_frame
	_check(title_button.has_focus() and ring.get_caption() == "Título", "pause: down moves to Título and the middle names it")
	_push_key(KEY_DOWN)
	await process_frame
	_check(quit.has_focus(), "pause: down moves to Salir")
	_push_key(KEY_DOWN)
	await process_frame
	_check(resume.has_focus(), "pause: the ring wraps around to Continuar")
	_push_key(KEY_UP)
	await process_frame
	_check(quit.has_focus(), "pause: up goes back around to Salir")
	for i in 2:  # Título, Opciones
		_push_key(KEY_UP)
		await process_frame
	_check(options.has_focus(), "pause: up goes back to Opciones")
	var warning: Label = pause.get_node("%QuitWarning")
	quit.grab_focus()
	await process_frame
	_check(ring.get_caption() == "Salir" and pause.get_node("%Ring/Detail").text.contains("pierdes el día"), "pause: selecting Salir says the day is lost (concept B)")
	options.grab_focus()
	await process_frame
	await create_timer(0.4).timeout
	var pause_panel: Control = pause.get_node("%Panel")
	var frame: Rect2 = pause_panel.get_global_rect()
	options.pressed.emit()
	await process_frame
	_check(pause.is_options_open(), "pause: Opciones opens the submenus")
	var settings: Control = pause.get_node("OptionsMenu")
	var settings_panel: Control = settings.get_node("%Panel")
	var back: Button = settings.get_node("%BackButton")
	await process_frame
	var back_bounds: Rect2 = back.get_global_rect()
	# 8/12: the options inside the pause are the same panel as in the title (no octagon
	# sized to the pause ring), and it never jumps between pages.
	settings.open_page(&"hub")
	await process_frame
	await process_frame
	var hub_bounds: Rect2 = settings_panel.get_global_rect()
	for page: StringName in [&"sound", &"controls", &"graphics", &"accessibility"]:
		settings.open_page(page)
		await process_frame
		await process_frame
		_check(settings_panel.get_global_rect().is_equal_approx(hub_bounds), "pause: %s keeps the panel bounds of the hub" % page)
		_check(back.is_visible_in_tree() and back.get_global_rect().is_equal_approx(back_bounds), "pause: Volver stays in place on %s" % page)
	_push_action(&"ui_cancel")
	await process_frame
	_check(settings.current_page() == &"hub" and settings_panel.get_global_rect().is_equal_approx(hub_bounds), "pause: returning to the hub keeps the panel bounds")
	_push_action(&"ui_cancel")
	await process_frame
	await process_frame
	_check(not pause.is_options_open() and options.has_focus() and pause_panel.get_global_rect().is_equal_approx(frame), "pause: leaving options restores focus and keeps the modal bounds")
	pause.free()


func _test_secondary_states() -> void:
	var no_save: Control = await _spawn_title(Vector2(1920, 1080), &"NO_SAVE")
	var new_game: Button = no_save.get_node("%NewGameButton")
	_check(not no_save.get_node("%ContinueButton").visible and no_save.get_node("%Entries").visible, "states: NO_SAVE shows the entries without Continuar")
	_check(new_game.has_focus(), "states: NO_SAVE focuses Nueva partida")
	no_save.free()

	var corrupt: Control = await _spawn_title(Vector2(1920, 1080), &"CORRUPT")
	var notice: Control = corrupt.get_node("%Notice")
	var notice_text: Label = corrupt.get_node("%NoticeText")
	var bounds := Rect2(Vector2.ZERO, Vector2(1920, 1080))
	_check(notice.is_visible_in_tree() and bounds.encloses(notice.get_global_rect()), "states: the damaged-save notice fits on the game canvas")
	_check(notice_text.get_line_count() == notice_text.get_visible_line_count(), "states: the damaged-save notice is fully readable")
	_check(corrupt.get_node("%NewGameButton").has_focus(), "states: CORRUPT still focuses Nueva partida")
	corrupt.free()

	var ready: Control = await _spawn_title(Vector2(1920, 1080), &"READY")
	ready.get_node("%NewGameButton").pressed.emit()
	await process_frame
	var confirm_panel: Control = ready.get_node("%Confirm").get_node("%Panel")
	_check(ready.is_confirm_open() and bounds.encloses(confirm_panel.get_global_rect()), "states: the confirmation fits on the game canvas")
	ready.free()


func _test_layout() -> void:
	for container_size in CANVAS_SIZES:
		var no_save: Control = await _spawn_title(container_size, &"")
		var stack: Control = no_save.get_node("Center/Stack")
		_check(Rect2(Vector2.ZERO, container_size).encloses(stack.get_global_rect()), "layout %s: the start screen fits" % container_size)
		var start: Button = no_save.get_node("%StartButton")
		_check(Rect2(Vector2.ZERO, container_size).encloses(start.get_global_rect()), "layout %s: the start button fits" % container_size)
		var slogan: Label = no_save.get_node("Center/Stack/Slogan")
		var slogan_width: float = slogan.get_theme_font(&"font").get_string_size(slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slogan.get_theme_font_size(&"font_size")).x
		_check(absf(slogan_width - start.size.x) <= start.size.x * 0.06, "layout %s: the slogan fits the start button" % container_size)
		no_save.free()
		var title: Control = await _spawn_title(container_size, &"READY")
		var title_stack: Control = title.get_node("Center/Stack")
		_check(Rect2(Vector2.ZERO, container_size).encloses(title_stack.get_global_rect()), "layout %s: the entries screen fits" % container_size)
		_check(Rect2(Vector2.ZERO, container_size).encloses(title.get_node("%Entries").get_global_rect()), "layout %s: the save entries fit" % container_size)
		for button: Button in [title.get_node("%ContinueButton"), title.get_node("%NewGameButton"), title.get_node("%OptionsButton"), title.get_node("%QuitButton")]:
			var text_width: float = button.get_theme_font(&"font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
			_check(text_width <= button.size.x - 24.0, "layout %s: %s text is not cut" % [container_size, button.name])
		var entries_width: float = title.get_node("%Entries").size.x
		var page_slogan: Label = title.get_node("Center/Stack/Slogan")
		var page_width: float = page_slogan.get_theme_font(&"font").get_string_size(page_slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, page_slogan.get_theme_font_size(&"font_size")).x
		_check(absf(page_width - entries_width) <= entries_width * 0.06, "layout %s: the slogan fits the row" % container_size)
		title.free()
		var pause: Control = await _spawn_pause(container_size)
		var panel: Control = pause.get_node("%Panel")
		_check(Rect2(Vector2.ZERO, container_size).encloses(panel.get_global_rect()), "layout %s: the pause panel fits" % container_size)
		# The ring names the pointed entry in its middle (the segment buttons draw no text).
		var caption: Label = pause.get_node("%Ring/Caption")
		for pause_button: Button in [pause.get_node("%ResumeButton"), pause.get_node("%OptionsButton"), pause.get_node("%TitleButton"), pause.get_node("%QuitButton")]:
			pause_button.grab_focus()
			await process_frame
			var pause_text: float = caption.get_theme_font(&"font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size(&"font_size")).x
			_check(caption.text == pause_button.text and pause_text <= caption.size.x, "layout %s: the name of %s fits the middle of the ring" % [container_size, pause_button.name])
		var warning: Label = pause.get_node("%QuitWarning")
		_check(panel.get_global_rect().encloses(warning.get_global_rect()), "layout %s: the pause warning fits the panel" % container_size)
		_check(warning.get_line_count() == warning.get_visible_line_count(), "layout %s: the pause warning is fully readable" % container_size)
		pause.free()


func _test_signals() -> void:
	var title_script := load(TITLE_PATH) as PackedScene
	var pause_script := load(PAUSE_PATH) as PackedScene
	var title: Control = title_script.instantiate()
	var pause: Control = pause_script.instantiate()
	for signal_name: StringName in [
		&"start_requested", &"new_game_requested", &"continue_requested", &"quit_requested",
		&"volume_change_requested", &"mouse_sensitivity_change_requested", &"fov_change_requested",
		&"subtitles_change_requested", &"ui_scale_change_requested", &"reduce_motion_change_requested",
		&"invert_y_change_requested", &"fullscreen_change_requested", &"vsync_change_requested",
		&"exit_transition_finished", &"bar_values_change_requested",
	]:
		_check(title.has_signal(signal_name), "API: title still exposes %s" % signal_name)
	for signal_name: StringName in [
		&"resume_requested", &"quit_requested", &"volume_change_requested",
		&"mouse_sensitivity_change_requested", &"fov_change_requested", &"subtitles_change_requested",
		&"ui_scale_change_requested", &"reduce_motion_change_requested", &"invert_y_change_requested",
		&"fullscreen_change_requested", &"vsync_change_requested", &"bar_values_change_requested",
	]:
		_check(pause.has_signal(signal_name), "API: pause still exposes %s" % signal_name)
	_check(title.has_method(&"set_save_status") and pause.has_method(&"set_reduce_motion"), "API: the public setters are still there")
	title.free()
	pause.free()


func _spawn_title(container_size: Vector2, status: StringName) -> Control:
	var holder := Control.new()
	holder.size = container_size
	root.add_child(holder)
	var title: Control = (load(TITLE_PATH) as PackedScene).instantiate()
	title.reduce_motion = true
	holder.add_child(title)
	if status != &"":
		title.set_save_status(status)
	await process_frame
	await process_frame
	await process_frame
	return title


func _spawn_pause(container_size: Vector2) -> Control:
	var holder := Control.new()
	holder.size = container_size
	root.add_child(holder)
	var pause: Control = (load(PAUSE_PATH) as PackedScene).instantiate()
	holder.add_child(pause)
	pause.show_main()
	await process_frame
	await process_frame
	return pause


func _is_light_ring(box: StyleBox) -> bool:
	var flat := box as StyleBoxFlat
	return flat != null and not flat.draw_center and flat.border_color == Palette.TEXT_MUTED \
		and flat.border_width_left == 2 and flat.border_width_top == 2 \
		and flat.border_width_right == 2 and flat.border_width_bottom == 2 \
		and flat.shadow_size == 0


func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)


func _push_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event)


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
