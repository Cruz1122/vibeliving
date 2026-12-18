extends SceneTree
## Headless tests for the title, pause and options menus (public API: menus/README.md).
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_menus.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PAUSE_PATH := "res://game/presentation/menus/pause_menu.tscn"
const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const PLAYGROUND_PATH := "res://game/presentation/menus/menus_playground.tscn"
## Same shape as credits_entries of an ending script; presentation tests never load content.
const CREDITS_SAMPLE: Array[Dictionary] = [
	{"role": "R1 — Líder técnico", "handle": "@sample_one", "area": "Arquitectura y motor"},
	{"role": "R5 — Diseño", "handle": "@sample_two", "area": "Narrativa y pruebas"},
]
const WARNING_PATH := "res://game/presentation/menus/content_warning.tscn"
const WARNING_PREFERENCES_PATH := "user://test_menus_content_warning.cfg"

var _failures: int = 0


func _initialize() -> void:
	await _test_title()
	await _test_title_credits()
	await _test_content_warning()
	await _test_options()
	await _test_pause()
	await _test_hidden_pause_keeps_title_focus()
	await _test_acknowledged_warning_keeps_title_focus()
	await _test_credits_scroll_with_keyboard()
	await _test_credits_roll()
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
	var exits: Array[int] = [0]
	title.start_requested.connect(func() -> void: starts[0] += 1)
	title.exit_transition_finished.connect(func() -> void: exits[0] += 1)

	var button: Button = title.get_node("%StartButton")
	_check(button.text == "Haz clic para comenzar", "start button text matches the mockup")
	_check(button.has_focus(), "start button has keyboard focus")

	var room: Node3D = title.get_node("%TitleRoom")
	_check(room.get_viewport() is SubViewport and room.get_viewport().get_camera_3d() != null, "a live 3D room renders behind the title")
	_check(title.get_node_or_null("Backdrop") == null, "no flat 2D backdrop any more")
	var logo: Control = title.get_node("%Logo")
	_check(logo.custom_minimum_size.x > 900.0, "logo is laid out with the bundled bold font")
	var icon: Control = title.get_node("Center/Stack/Icons/RobotIcon")
	var start_pos: Vector3 = room.get_viewport().get_camera_3d().global_position
	await create_timer(0.5).timeout
	_check(not room.get_viewport().get_camera_3d().global_position.is_equal_approx(start_pos), "the 3D camera drifts")

	var slogan: Label = title.get_node("Center/Stack/Slogan")
	_check(slogan.text.begins_with("\"Estudiaste cinco años") and not slogan.text.contains("*"), "slogan uses quotes instead of asterisks")
	var slogan_width: float = slogan.get_theme_font(&"font").get_string_size(slogan.text, HORIZONTAL_ALIGNMENT_LEFT, -1, slogan.get_theme_font_size(&"font_size")).x
	_check(absf(slogan_width - button.size.x) <= button.size.x * 0.06, "slogan is as wide as the start button")

	button.pressed.emit()
	_check(starts[0] == 1 and title.is_exiting(), "start button emits start_requested and starts the exit")
	_push_action(&"ui_accept")
	await process_frame
	_check(starts[0] == 1, "a second start during the exit is ignored")
	await create_timer(title.exit_duration + 0.3).timeout
	_check(exits[0] == 1, "exit_transition_finished is emitted at the end")
	_check(title.get_node("Center").modulate.a < 0.05 and title.get_node("Center").scale.x > 1.5, "the menu zoomed toward the camera and faded")

	title.reset_title()
	await process_frame
	_check(not title.is_exiting() and is_equal_approx(title.get_node("Center").scale.x, 1.0), "reset_title shows the title again")
	_push_action(&"ui_accept")
	await process_frame
	_check(starts[0] == 2, "ui_accept emits start_requested")
	title.reset_title()
	await process_frame
	button.release_focus()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(30, 30)
	click.global_position = click.position
	root.push_input(click)
	await process_frame
	_check(starts[0] == 3, "a click anywhere emits start_requested")
	title.reset_title()

	title.set_background_mode(&"live_game")
	_check(not title.get_node("Scene3D").visible and room.process_mode == Node.PROCESS_MODE_DISABLED, "live_game mode hides the built-in room (the loaded game shows behind)")
	title.set_background_mode(&"telepathy")
	_check(title.get_background_mode() == &"live_game", "unknown background mode is ignored")
	title.set_background_mode(&"builtin_room")
	_check(title.get_node("Scene3D").visible, "builtin_room mode shows the room again")

	title.set_reduce_motion(true)
	await process_frame
	await process_frame
	_check(button.scale.is_equal_approx(Vector2.ONE), "reduce motion stops the button pulse")
	_check(room.reduce_motion and logo.reduce_motion and icon.reduce_motion, "reduce motion reaches the room, the logo and the tiles")
	_check(logo.get_shine_position() < 0.0 and is_equal_approx(icon.pop, 1.0), "reduce motion stops the shine and the intro pop")
	button.pressed.emit()
	await create_timer(0.45).timeout
	_check(exits[0] == 2 and is_equal_approx(title.get_node("Center").scale.x, 1.0), "with reduce motion the exit is a short fade without zoom")
	title.free()


## T-544 (AST-033): the title lists the contributors of the ending script and the third-party
## attributions without leaving the title or starting a game.
func _test_title_credits() -> void:
	var entries: Array = CREDITS_SAMPLE
	var title: Control = _spawn(TITLE_PATH)
	await process_frame
	var leaves: Array[int] = [0]
	var asked: Array[int] = [0]
	title.start_requested.connect(func() -> void: leaves[0] += 1)
	title.new_game_requested.connect(func() -> void: leaves[0] += 1)
	title.continue_requested.connect(func() -> void: leaves[0] += 1)
	title.credits_requested.connect(func() -> void: asked[0] += 1)
	title.set_save_status(&"NO_SAVE")
	title.set_credits(entries)
	await process_frame

	var button: Button = title.get_node("%CreditsButton")
	_check(button.visible and button.text == "Créditos", "the title menu offers a Créditos entry")
	var credits: Control = title.get_node("%Credits")
	_check(not credits.visible and not title.is_credits_open(), "the credits start closed")
	button.pressed.emit()
	await process_frame
	_check(not title.get_node("Center").visible, "the credits roll over the 3D room alone, without the title logo and entries")
	_check(asked[0] == 1 and title.is_credits_open() and not title.is_exiting(), "Créditos emits credits_requested and opens the panel without leaving the title")
	_check(leaves[0] == 0, "opening the credits starts, loads or replaces nothing")
	_check(credits.get_entry_count() == entries.size() and entries.size() > 0, "the panel lists every contributor it was given")
	var texts: PackedStringArray = []
	for label: Label in credits.find_children("*", "Label", true, false):
		texts.append(label.text)
	var shown := "\n".join(texts)
	for entry: Dictionary in entries:
		_check(shown.contains(str(entry["handle"])) and shown.contains(str(entry["role"])), "the credits show %s" % entry["handle"])
	_check(credits.get_attribution_count() > 0 and shown.contains("Godot Engine"), "the credits list the third-party attributions")
	for required: String in ["Fredoka", "Jersey 10", "SIL Open Font License 1.1", "Permission is hereby granted", "FreeType", "Freesound", "Kenney"]:
		_check(shown.contains(required), "the attributions include %s" % required)
	_check(credits.get_node("%Scroll").get_child(0) == credits.get_node("%List"), "the list scrolls inside the panel")

	credits.get_node("%BackButton").pressed.emit()
	await process_frame
	_check(not title.is_credits_open() and title.get_node("%CreditsButton").has_focus(), "Saltar closes the credits and returns to the entry")
	_check(title.get_node("Center").visible, "closing the credits brings the title back")
	button.pressed.emit()
	await process_frame
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_credits_open(), "ui_cancel closes the credits")
	_check(leaves[0] == 0 and asked[0] == 2, "closing the credits leaves the title untouched")
	title.free()
	await process_frame


## T-532 (REL-006): the first launch shows a skippable card; once acknowledged (a preferences
## flag, absent in v1.0 settings) it never shows again.
func _test_content_warning() -> void:
	DirAccess.remove_absolute(WARNING_PREFERENCES_PATH)
	var first_launch := PlayerPreferences.new(WARNING_PREFERENCES_PATH)
	_check(first_launch.read(&"content_warning_acknowledged") == false, "a fresh or v1.0 settings file has not acknowledged the warning")
	var card: Control = _spawn(WARNING_PATH)
	card.set_acknowledged(first_launch.read(&"content_warning_acknowledged"))
	await process_frame
	await process_frame
	var answers: Array[int] = [0]
	card.acknowledged.connect(func() -> void: answers[0] += 1)
	_check(card.visible and card.is_pending(), "the first launch shows the content warning")
	var text: String = card.get_node("%Message").text.to_lower()
	_check(text.contains("vapeo") and text.contains("sátira") and text.contains("ficticio"), "the card names the fictional vaping and the satire")
	_check(card.get_node("%AcceptButton").has_focus(), "the card selects its button for the keyboard")
	_push_action(&"ui_accept")
	await process_frame
	_check(answers[0] == 1 and not card.visible and not card.is_pending(), "Enter skips the card and emits acknowledged once")
	_push_action(&"ui_accept")
	await process_frame
	_check(answers[0] == 1, "a second Enter does nothing")
	first_launch.write(&"content_warning_acknowledged", true)
	card.free()

	var second_launch := PlayerPreferences.new(WARNING_PREFERENCES_PATH)
	_check(second_launch.read(&"content_warning_acknowledged") == true, "the acknowledgement is stored in the preferences")
	var again: Control = _spawn(WARNING_PATH)
	again.set_acknowledged(second_launch.read(&"content_warning_acknowledged"))
	await process_frame
	_check(not again.visible and not again.is_pending(), "the acknowledged flag hides the card on the second launch")
	again.free()

	var other: Control = _spawn(WARNING_PATH)
	await process_frame
	other.get_node("%AcceptButton").pressed.emit()
	_check(not other.visible, "the button skips the card")
	other.free()
	DirAccess.remove_absolute(WARNING_PREFERENCES_PATH)
	await process_frame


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
	_check(toggle.text.begins_with("Reducir efectos visuales"), "the accessibility toggle is labelled Reducir efectos visuales")
	toggle.button_pressed = false
	_check(motion == [true], "turning the effects toggle on emits the reduce_motion intent")
	_check(toggle.text.ends_with("Sí"), "the reduce-motion toggle shows its state as text")
	options.set_reduce_motion(false)
	_check(motion == [true] and not options.is_reduce_motion() and options.is_animations(), "set_reduce_motion does not emit")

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
	var loads: Array[int] = [0]
	var motion: Array = []
	pause.resume_requested.connect(func() -> void: resumes[0] += 1)
	pause.quit_requested.connect(func() -> void: quits[0] += 1)
	pause.load_game_requested.connect(func() -> void: loads[0] += 1)
	pause.reduce_motion_change_requested.connect(func(on: bool) -> void: motion.append(on))

	var resume_button: Button = pause.get_node("%ResumeButton")
	_check(resume_button.has_focus(), "Reanudar has keyboard focus")
	var load_button: Button = pause.get_node("%LoadGameButton")
	var confirm: Control = pause.get_node("Confirm")
	_check(not load_button.is_visible_in_tree(), "Cargar partida is hidden without a loadable save")
	pause.set_can_load_game(true)
	_check(load_button.is_visible_in_tree(), "Cargar partida appears when a saved game can load")
	var load_navigation_exit: Button = pause.get_node("%QuitButton")
	load_navigation_exit.grab_focus()
	_push_action(&"ui_down")
	await process_frame
	_check(load_button.has_focus(), "keyboard navigation reaches Cargar partida")
	load_button.pressed.emit()
	_check(confirm.is_open() and loads[0] == 0, "Cargar partida asks before emitting load_game_requested")
	confirm.get_node("%AcceptButton").pressed.emit()
	_check(loads[0] == 1, "confirming Cargar partida emits load_game_requested")
	pause.set_can_load_game(false)
	load_button.pressed.emit()
	_check(not load_button.is_visible_in_tree() and loads[0] == 1, "a hidden Cargar partida action cannot emit")
	resume_button.pressed.emit()
	_check(resumes[0] == 1, "Reanudar emits resume_requested")
	_push_action(&"ui_cancel")
	await process_frame
	_check(resumes[0] == 2, "ui_cancel emits resume_requested")
	pause.get_node("%QuitButton").pressed.emit()
	_check(confirm.is_open() and quits[0] == 0, "Salir asks before emitting quit_requested")
	confirm.get_node("%AcceptButton").pressed.emit()
	_check(quits[0] == 1, "confirming Salir emits quit_requested")

	pause.get_node("%OptionsButton").pressed.emit()
	_check(pause.is_options_open(), "Opciones opens the embedded options")
	pause.get_node("OptionsMenu/%ReduceMotion").button_pressed = false
	_check(motion == [true], "pause forwards reduce_motion_change_requested")
	_push_action(&"ui_cancel")
	await process_frame
	_check(not pause.is_options_open() and resumes[0] == 2, "ui_cancel in options goes back without resuming")

	var quit_button: Button = pause.get_node("%QuitButton")
	_check(quit_button.has_method(&"is_hot") and quit_button.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "pause buttons are juicy and use the pointer cursor")
	quit_button.grab_focus()
	await create_timer(0.3).timeout
	_check(quit_button.is_hot() and is_equal_approx(quit_button.scale.x, quit_button.hot_scale), "a focused button is highlighted and lifts")
	var options_button: Button = pause.get_node("%OptionsButton")
	options_button.mouse_entered.emit()
	_check(options_button.has_focus() and options_button.is_hot() and not quit_button.is_hot(), "hovering a button steals the selection (focus) from the keyboard one")
	resume_button.grab_focus()
	_check(resume_button.is_hot() and not options_button.is_hot(), "moving the focus with the keyboard un-highlights the hovered button")
	_check(resume_button.get_theme_stylebox(&"normal") != options_button.get_theme_stylebox(&"normal"), "only the selected button uses the highlighted look")
	_check(not pause.get_node("%Header").show_sparks and pause.get_node("%Header").first_word == "Pausa", "pause header uses the animated logo style")
	pause.hide()
	pause.show()
	_check(pause.get_node("%Panel").scale.x < 0.9, "opening the pause plays a pop-in entrance")
	await create_timer(0.5).timeout
	_check(is_equal_approx(pause.get_node("%Panel").scale.x, 1.0), "the entrance settles at full size")
	pause.set_reduce_motion(true)
	_check(quit_button.reduce_motion and pause.get_node("%Header").reduce_motion, "reduce motion reaches the pause buttons and header")
	_check(pause.get_node("OptionsMenu/%BackButton").reduce_motion, "reduce motion reaches the embedded options")
	pause.free()

	var cursor = load("res://game/presentation/theme/cursor/game_cursor.gd")
	_check(cursor.ARROW.get_size() == Vector2(48, 48) and cursor.POINTER.get_size() == Vector2(48, 48), "custom cursor images are 48x48")
	cursor.apply()
	cursor.clear()
	_check(true, "custom cursor installs and clears without errors")


## Regression (integrated game): R1 mounts the title, then the pause menu, and hides
## the pause in the same frame. The hidden pause must not steal the focus, so the
## first Enter on the title starts the game.
func _test_hidden_pause_keeps_title_focus() -> void:
	var title: Control = _spawn(TITLE_PATH)
	var pause: Control = _spawn(PAUSE_PATH)
	pause.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	pause.hide()
	var starts: Array[int] = [0]
	title.start_requested.connect(func() -> void: starts[0] += 1)
	await process_frame
	await process_frame
	var focused: Control = root.gui_get_focus_owner()
	_check(focused != null and title.is_ancestor_of(focused), "a pause menu hidden in the same frame leaves the focus on the title")
	_check(not pause.get_node("%ResumeButton").has_focus(), "the hidden Reanudar does not hold the focus")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	await process_frame
	_check(starts[0] == 1, "the first Enter on the title starts the game")
	pause.show()
	await process_frame
	await process_frame
	_check(pause.get_node("%ResumeButton").has_focus(), "showing the pause later still selects Reanudar")
	pause.free()
	title.free()
	await process_frame


## Regression (integrated game): R1 mounts the card and hides it in the same frame for a player
## who already acknowledged it. The deferred focus grab must not land on the hidden Entendido,
## so the first Enter on the title starts the game instead of only refocusing.
func _test_acknowledged_warning_keeps_title_focus() -> void:
	var title: Control = _spawn(TITLE_PATH)
	var card: Control = _spawn(WARNING_PATH)
	card.set_acknowledged(true)
	var starts: Array[int] = [0]
	title.start_requested.connect(func() -> void: starts[0] += 1)
	await process_frame
	await process_frame
	var focused: Control = root.gui_get_focus_owner()
	_check(not card.get_node("%AcceptButton").has_focus(), "the hidden Entendido does not hold the focus")
	_check(focused != null and title.is_ancestor_of(focused), "an acknowledged card hidden in the same frame leaves the focus on the title")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	await process_frame
	_check(starts[0] == 1, "the first Enter on the title starts the game after an acknowledged card")
	card.free()
	title.free()
	await process_frame


## Regression: Volver is the only focusable control of the credits, so ui_down / ui_up and the
## page keys must scroll the list or the licence attributions below the fold are unreachable.
func _test_credits_scroll_with_keyboard() -> void:
	var entries: Array[Dictionary] = []
	for index in 24:
		entries.append({"role": "Rol %d" % index, "handle": "@sample_%d" % index, "area": "Área de prueba %d" % index})
	var credits: Control = _spawn("res://game/presentation/menus/credits_panel.tscn")
	credits.set_entries(entries)
	credits.open()
	await process_frame
	await process_frame
	var scroll: ScrollContainer = credits.get_node("%Scroll")
	_check(scroll.get_v_scroll_bar().max_value > scroll.size.y, "the sample list is taller than the panel")
	_check(scroll.scroll_vertical == 0, "the credits start at the top")
	_push_action(&"ui_down")
	await process_frame
	var after_down := scroll.scroll_vertical
	_check(after_down > 0, "ui_down scrolls the credits (%d)" % after_down)
	_push_action(&"ui_page_down")
	await process_frame
	_check(scroll.scroll_vertical > after_down, "ui_page_down scrolls further (%d)" % scroll.scroll_vertical)
	var after_page := scroll.scroll_vertical
	_push_action(&"ui_up")
	await process_frame
	_check(scroll.scroll_vertical < after_page, "ui_up scrolls back (%d)" % scroll.scroll_vertical)
	var hidden_scroll := scroll.scroll_vertical
	credits.close()
	_push_action(&"ui_down")
	await process_frame
	_check(scroll.scroll_vertical == hidden_scroll, "a closed credits panel ignores ui_down")
	credits.free()
	await process_frame


## The credits roll up on their own like a film; holding ui_accept / ui_down speeds them up,
## ui_up rolls them back, ui_cancel leaves and the end returns to the title by itself.
func _test_credits_roll() -> void:
	var entries: Array[Dictionary] = []
	for index in 12:
		entries.append({"role": "Rol %d" % index, "handle": "@sample_%d" % index, "area": "Área de prueba %d" % index})
	var credits: Control = _spawn("res://game/presentation/menus/credits_panel.tscn")
	var backs: Array[int] = [0]
	credits.back_requested.connect(func() -> void: backs[0] += 1)
	credits.set_entries(entries)
	credits.start_hold_seconds = 0.0
	credits.open()
	await process_frame
	await process_frame
	var scroll: ScrollContainer = credits.get_node("%Scroll")
	var base: float = credits.get_roll_speed()
	_check(base > 0.0, "the credits roll on their own (%.0f px/s)" % base)
	await create_timer(0.4).timeout
	_check(scroll.scroll_vertical > 0, "the roll moves the list up (%d)" % scroll.scroll_vertical)
	_push_action(&"ui_accept")
	await process_frame
	_check(is_equal_approx(credits.get_roll_speed(), base * 4.0), "holding ui_accept speeds the roll up x4")
	_check(backs[0] == 0 and credits.is_open(), "ui_accept speeds up, it does not leave")
	_push_release(&"ui_accept")
	await process_frame
	_check(is_equal_approx(credits.get_roll_speed(), base), "releasing ui_accept goes back to the normal speed")
	_push_action(&"ui_up")
	await process_frame
	_check(credits.get_roll_speed() < 0.0, "holding ui_up rolls the credits back")
	_push_release(&"ui_up")
	await process_frame
	var hint: Label = credits.get_node("%Hint")
	_check(hint.visible and hint.text.contains("acelerar") and hint.text.contains("salir"), "a hint explains how to speed up and leave")
	_check(credits.get_node("%BackButton").get_focus_mode_with_override() == Control.FOCUS_NONE, "Saltar is clicked, so Enter can speed the roll up")

	credits.end_hold_seconds = 0.2
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await process_frame
	var thanks: Label = credits.find_child("Thanks", true, false)
	_check(thanks != null and thanks.text == "¡Gracias por jugar!", "the roll ends with «¡Gracias por jugar!»")
	var view := Rect2(Vector2(0, scroll.scroll_vertical), scroll.size)
	var crowded: Array[String] = []
	for card: Control in credits.get_node("%List").get_children():
		if card is PanelContainer and view.intersects(Rect2(card.position, card.size)):
			crowded.append(card.name)
	_check(crowded.is_empty(), "the last screen shows the thanks alone, no licence card (%s)" % [crowded])
	await create_timer(0.6).timeout
	_check(backs[0] == 1, "the end of the roll returns to the title by itself")
	credits.close()

	credits.reduce_motion = true
	credits.open()
	await process_frame
	_check(credits.get_roll_speed() == 0.0, "with reduce_motion the credits wait for the player")
	await create_timer(0.3).timeout
	_check(scroll.scroll_vertical == 0, "with reduce_motion nothing scrolls by itself")
	_push_action(&"ui_cancel")
	await process_frame
	_check(backs[0] == 2, "ui_cancel leaves the credits")
	credits.free()
	await process_frame


func _test_playground() -> void:
	var playground: Control = _spawn(PLAYGROUND_PATH)
	await process_frame
	var title: Control = playground.get_node("TitleMenu")
	# Regression: the playground used to leave the remap table empty (only R1 fed it).
	for menu_name: String in ["TitleMenu", "PauseMenu"]:
		var options: Control = playground.get_node(menu_name).find_child("OptionsMenu", true, false)
		var rows: Container = options.get_controls_remap().get_node("Rows")
		_check(rows.get_blade_count() == 23 and options.get_controls_remap().get_binding_text(&"jump", &"keyboard") != "",
			"playground fills the %s remap table like R1 (%d rows)" % [menu_name, rows.get_blade_count()])
	title.get_node("%StartButton").pressed.emit()
	_check(playground.get_node("FakeGame").visible, "playground shows the game behind the title on start")
	await create_timer(title.exit_duration + 0.3).timeout
	_check(not title.visible, "playground hides the title when the exit transition ends")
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


func _push_release(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = false
	root.push_input(event)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
