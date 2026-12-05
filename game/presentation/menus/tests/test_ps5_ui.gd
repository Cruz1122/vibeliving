extends SceneTree
## Headless checks for the PS5-like title/start screen and pause chrome (Section G):
## horizontal entries, one clear selected card, crisp focus ring, readable type and
## no overflow at 720p/1080p. The existing API/signals are covered by the other
## menu tests; this one also guards that they are still there.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_ps5_ui.gd

const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PAUSE_PATH := "res://game/presentation/menus/pause_menu.tscn"
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const Layouts: Array[Vector2] = [Vector2(1280, 720), Vector2(1920, 1080)]

var _failures: int = 0


func _initialize() -> void:
	await _test_start_screen()
	await _test_horizontal_entries()
	await _test_keyboard_row()
	await _test_pause_chrome()
	await _test_secondary_states()
	await _test_layout()
	_test_signals()
	if _failures == 0:
		print("test_ps5_ui: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_start_screen() -> void:
	var title: Control = await _spawn_title(Vector2(1920, 1080), &"")
	var start: Button = title.get_node("%StartButton")
	var logo: Control = title.get_node("%Logo")
	_check(start.is_visible_in_tree() and not title.get_node("%Entries").visible, "start: the wide start card is shown, the save row is hidden")
	_check(title.get_node("Center/Stack/Icons").visible == false, "start: the old rainbow app tiles are not drawn")
	_check(not logo.show_sparks and logo.outline_size == 0 and logo.depth == 0.0, "start: the wordmark is flat (no sparks, outline or extrusion)")
	_check(logo.second_color == Palette.BRAND_YELLOW, "start: the single brand accent on Living is kept")
	_check(logo.custom_minimum_size.x > 900.0, "start: the wordmark is still the hero of the screen")
	var scrim: ColorRect = title.get_node("Scrim")
	_check(scrim.color.a >= 0.7 and _luminance(scrim.color) < 0.1, "start: a near-black scrim neutralizes the 3D room")
	var normal := start.get_theme_stylebox(&"normal") as StyleBoxFlat
	_check(normal != null and _luminance(normal.bg_color) > 0.8, "start: the start card is the one light action")
	_check(_luminance(start.get_theme_color(&"font_color")) < 0.2, "start: the start card uses dark text on light")
	_check(_is_light_ring(start.get_theme_stylebox(&"focus")), "start: focus is the crisp 2 px light ring")
	var slogan: Label = title.get_node("Center/Stack/Slogan")
	var slogan_width: float = slogan.get_theme_font(&"font").get_string_size(slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slogan.get_theme_font_size(&"font_size")).x
	_check(absf(slogan_width - start.size.x) <= start.size.x * 0.06, "start: the slogan matches the start card width")
	start.pressed.emit()
	await create_timer(0.45).timeout
	_check(title.get_node("Hints").modulate.a < 0.05, "start: the hint fades with the exit transition")
	title.free()


func _test_horizontal_entries() -> void:
	var title: Control = await _spawn_title(Vector2(1920, 1080), &"READY")
	var entries: Control = title.get_node("%Entries")
	var row: Array[Button] = [
		title.get_node("%ContinueButton"),
		title.get_node("%NewGameButton"),
		title.get_node("%OptionsButton"),
		title.get_node("%QuitButton"),
	]
	_check(entries is HBoxContainer and entries.visible, "entries: the save entries sit in one horizontal row")
	var y: float = row[0].get_global_rect().position.y
	for i in row.size():
		_check(row[i].is_visible_in_tree(), "entries: %s is visible with READY" % row[i].name)
		_check(is_equal_approx(row[i].get_global_rect().position.y, y), "entries: %s shares the row baseline" % row[i].name)
		if i > 0:
			_check(row[i].get_global_rect().position.x > row[i - 1].get_global_rect().position.x, "entries: %s is to the right of the previous card" % row[i].name)
		_check(row[i].size.x >= 230.0 and row[i].size.y >= 120.0, "entries: %s is a large card" % row[i].name)
	_check(entries.size.x > 900.0 and entries.size.x < 1200.0, "entries: the row keeps a readable fixed width")
	var options: Button = row[2]
	var new_game: Button = row[1]
	var quiet := options.get_theme_stylebox(&"normal") as StyleBoxFlat
	options.grab_focus()
	await process_frame
	var hot := options.get_theme_stylebox(&"normal") as StyleBoxFlat
	_check(options.is_hot() and hot.bg_color != quiet.bg_color, "focus: the selected card uses the lighter fill")
	_check(hot.bg_color.get_luminance() > quiet.bg_color.get_luminance(), "focus: the selected card is brighter than the idle one")
	_check(options.get_node("SelectionBar").visible and not new_game.get_node("SelectionBar").visible, "focus: only the selected card shows the light selection bar")
	_check(_is_light_ring(options.get_theme_stylebox(&"focus")), "focus: cards use the crisp 2 px light ring")
	_check(options.scale.is_equal_approx(Vector2.ONE), "focus: selection does not grow the card")
	title.free()


func _test_keyboard_row() -> void:
	var title: Control = await _spawn_title(Vector2(1920, 1080), &"READY")
	var continue_button: Button = title.get_node("%ContinueButton")
	var new_game: Button = title.get_node("%NewGameButton")
	var options: Button = title.get_node("%OptionsButton")
	var quit: Button = title.get_node("%QuitButton")
	_check(continue_button.has_focus(), "keyboard: READY starts on Continuar")
	_push_key(KEY_RIGHT)
	await process_frame
	_check(new_game.has_focus(), "keyboard: right moves to Nueva partida")
	_push_key(KEY_RIGHT)
	await process_frame
	_check(options.has_focus(), "keyboard: right moves to Opciones")
	_push_key(KEY_RIGHT)
	await process_frame
	_check(quit.has_focus(), "keyboard: right moves to Salir")
	_push_key(KEY_RIGHT)
	await process_frame
	_check(continue_button.has_focus(), "keyboard: right wraps from Salir to Continuar")
	_push_key(KEY_LEFT)
	await process_frame
	_check(quit.has_focus(), "keyboard: left wraps back to Salir")
	options.mouse_entered.emit()
	_check(options.has_focus() and not quit.is_hot(), "mouse: hovering a card steals the selection from the keyboard")
	options.pressed.emit()
	await process_frame
	_check(title.is_options_open(), "options: the Opciones card still opens the embedded options")
	_check(not title.get_node("Hints").visible, "options: the title hint hides while the options are open")
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_options_open() and options.has_focus(), "options: going back selects the Opciones card")
	_check(title.get_node("Hints").visible, "options: the title hint comes back")
	title.free()


func _test_pause_chrome() -> void:
	var pause: Control = await _spawn_pause(Vector2(1920, 1080))
	var resume: Button = pause.get_node("%ResumeButton")
	var options: Button = pause.get_node("%OptionsButton")
	var quit: Button = pause.get_node("%QuitButton")
	_check(resume.has_focus(), "pause: Reanudar starts selected")
	var y: float = resume.get_global_rect().position.y
	for button: Button in [resume, options, quit]:
		_check(is_equal_approx(button.get_global_rect().position.y, y), "pause: %s shares the horizontal row" % button.name)
		_check(button.size.x >= 240.0 and button.size.y >= 110.0, "pause: %s is a large card" % button.name)
		_check(_is_light_ring(button.get_theme_stylebox(&"focus")), "pause: %s uses the crisp focus ring" % button.name)
	_push_key(KEY_RIGHT)
	await process_frame
	_check(options.has_focus(), "pause: right moves to Opciones")
	_push_key(KEY_RIGHT)
	await process_frame
	_check(quit.has_focus(), "pause: right moves to Salir")
	_push_key(KEY_LEFT)
	await process_frame
	_check(options.has_focus(), "pause: left goes back to Opciones")
	var warning: Label = pause.get_node("%QuitWarning")
	_check(warning.is_visible_in_tree() and warning.text.contains("guarda al dormir"), "pause: the exit warning is still on screen")
	_check(pause.get_node("%Panel").size.x <= 960.0, "pause: the panel keeps the same compact width")
	options.pressed.emit()
	await process_frame
	_check(pause.is_options_open() and not pause.get_node("Hints").visible, "pause: the ESC hint hides inside the options")
	pause.show_main()
	await process_frame
	_check(pause.get_node("Hints").visible, "pause: the ESC hint comes back on the main pause")
	pause.free()


func _test_secondary_states() -> void:
	var no_save: Control = await _spawn_title(Vector2(1280, 720), &"NO_SAVE")
	var new_game: Button = no_save.get_node("%NewGameButton")
	var options: Button = no_save.get_node("%OptionsButton")
	var quit: Button = no_save.get_node("%QuitButton")
	_check(not no_save.get_node("%ContinueButton").visible and no_save.get_node("%Entries").visible, "states: NO_SAVE shows the row without Continuar")
	_check(new_game.has_focus(), "states: NO_SAVE focuses Nueva partida")
	_push_key(KEY_RIGHT)
	await process_frame
	_check(options.has_focus(), "states: right moves across the three-card row")
	_push_key(KEY_LEFT)
	await process_frame
	_check(new_game.has_focus(), "states: left returns to Nueva partida")
	_push_key(KEY_LEFT)
	await process_frame
	_check(quit.has_focus(), "states: left wraps to Salir in the three-card row")
	no_save.free()

	var corrupt: Control = await _spawn_title(Vector2(1280, 720), &"CORRUPT")
	var notice: Control = corrupt.get_node("%Notice")
	var notice_text: Label = corrupt.get_node("%NoticeText")
	var bounds := Rect2(Vector2.ZERO, Vector2(1280, 720))
	_check(notice.is_visible_in_tree() and bounds.encloses(notice.get_global_rect()), "states: the damaged-save notice fits at 720p")
	_check(notice_text.get_line_count() == notice_text.get_visible_line_count(), "states: the damaged-save notice is fully readable")
	_check(corrupt.get_node("%NewGameButton").has_focus(), "states: CORRUPT still focuses Nueva partida")
	corrupt.free()

	var ready: Control = await _spawn_title(Vector2(1280, 720), &"READY")
	ready.get_node("%NewGameButton").pressed.emit()
	await process_frame
	var confirm_panel: Control = ready.get_node("%Confirm").get_node("%Panel")
	_check(ready.is_confirm_open() and bounds.encloses(confirm_panel.get_global_rect()), "states: the confirmation fits at 720p")
	ready.free()


func _test_layout() -> void:
	for container_size in Layouts:
		var no_save: Control = await _spawn_title(container_size, &"")
		var stack: Control = no_save.get_node("Center/Stack")
		_check(Rect2(Vector2.ZERO, container_size).encloses(stack.get_global_rect()), "layout %s: the start screen fits" % container_size)
		var start: Button = no_save.get_node("%StartButton")
		_check(Rect2(Vector2.ZERO, container_size).encloses(start.get_global_rect()), "layout %s: the start card fits" % container_size)
		var slogan: Label = no_save.get_node("Center/Stack/Slogan")
		var slogan_width: float = slogan.get_theme_font(&"font").get_string_size(slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slogan.get_theme_font_size(&"font_size")).x
		_check(absf(slogan_width - start.size.x) <= start.size.x * 0.06, "layout %s: the slogan fits the start card" % container_size)
		no_save.free()
		var title: Control = await _spawn_title(container_size, &"READY")
		var title_stack: Control = title.get_node("Center/Stack")
		_check(Rect2(Vector2.ZERO, container_size).encloses(title_stack.get_global_rect()), "layout %s: the entries screen fits" % container_size)
		_check(Rect2(Vector2.ZERO, container_size).encloses(title.get_node("%Entries").get_global_rect()), "layout %s: the horizontal row fits" % container_size)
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
		for pause_button: Button in [pause.get_node("%ResumeButton"), pause.get_node("%OptionsButton"), pause.get_node("%QuitButton")]:
			var pause_text: float = pause_button.get_theme_font(&"font").get_string_size(pause_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pause_button.get_theme_font_size(&"font_size")).x
			_check(pause_text <= pause_button.size.x - 24.0, "layout %s: %s text is not cut" % [container_size, pause_button.name])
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
		&"exit_transition_finished",
	]:
		_check(title.has_signal(signal_name), "API: title still exposes %s" % signal_name)
	for signal_name: StringName in [
		&"resume_requested", &"quit_requested", &"volume_change_requested",
		&"mouse_sensitivity_change_requested", &"fov_change_requested", &"subtitles_change_requested",
		&"ui_scale_change_requested", &"reduce_motion_change_requested", &"invert_y_change_requested",
		&"fullscreen_change_requested", &"vsync_change_requested",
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


func _luminance(color: Color) -> float:
	return 0.2126 * _channel(color.r) + 0.7152 * _channel(color.g) + 0.0722 * _channel(color.b)


func _channel(value: float) -> float:
	return value / 12.92 if value <= 0.04045 else pow((value + 0.055) / 1.055, 2.4)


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
