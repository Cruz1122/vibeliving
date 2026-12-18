extends SceneTree
## Headless tests for the settings of the GDD 1.1.0 and the pause exit warning (#177).
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_options_pause.gd

const THEME_PATH := "res://game/presentation/theme/vibeliving_theme.tres"
const TITLE_PATH := "res://game/presentation/menus/title_menu.tscn"
const PAUSE_PATH := "res://game/presentation/menus/pause_menu.tscn"
const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const CONFIRM_PATH := "res://game/presentation/menus/confirm_panel.tscn"
const MenuStyle = preload("res://game/presentation/menus/scripts/menu_style.gd")
const PLAYGROUND_PATH := "res://game/presentation/menus/menus_playground.tscn"
const JUICE_PATH := "res://game/presentation/menus/scripts/juicy_button.gd"
const BLADES_PATH := "res://game/presentation/menus/scripts/blade_list.gd"
const SLIDER_PATH := "res://game/presentation/menus/scripts/shaped_slider.gd"
const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const RingBand = preload("res://game/presentation/hud/scripts/hud_ring_band.gd")
const LAYOUT_SIZES: Array[Vector2] = [Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1920, 1200)]
const INTENTS: Array[StringName] = [
	&"volume_change_requested",
	&"mouse_sensitivity_change_requested",
	&"fov_change_requested",
	&"subtitles_change_requested",
	&"reduce_motion_change_requested",
	&"ui_scale_change_requested",
	&"invert_y_change_requested",
	&"fullscreen_change_requested",
	&"vsync_change_requested",
]
const GRAPHICS_INTENTS: Array[StringName] = [
	&"quality_preset_change_requested",
	&"msaa_change_requested",
	&"shadow_distance_change_requested",
	&"shadow_quality_change_requested",
	&"render_scale_change_requested",
	&"shadows_enabled_change_requested",
	&"fps_cap_change_requested",
	&"window_size_change_requested",
]
const GRAPHICS_SETTERS: Array[StringName] = [
	&"set_quality_preset",
	&"set_msaa",
	&"set_shadow_distance",
	&"set_shadow_quality",
	&"set_render_scale",
	&"set_shadows_enabled",
	&"set_fps_cap",
	&"set_window_size",
]
const HEADER_TEXTS: Dictionary[String, String] = {
	PAUSE_PATH: "Pausa",
	OPTIONS_PATH: "Opciones",
	CONFIRM_PATH: "¿Seguro?",
}

var _failures: int = 0
var _events: Array = []


## Counts the warnings of a Control that cannot take the focus (#ring aim).
class FocusWarningCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if (code + rationale).contains("can't grab focus"):
			count += 1

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	await _test_settings()
	await _test_bar_values()
	await _test_pages()
	await _test_graphics()
	await _test_setters()
	await _test_crews()
	await _test_hover_focus()
	await _test_keyboard()
	await _test_ui_scale()
	await _test_headers()
	await _test_quit_warning()
	await _test_pause_destructive_confirms()
	await _test_ring_aim_behind_confirm()
	await _test_pause_forwarding()
	await _test_direct_options_wiring()
	await _test_classic_option_controls()
	await _test_shaped_pages()
	await _test_title_entries()
	await _test_shared_style()
	await _test_layout()
	await _test_playground()
	if _failures == 0:
		print("test_options_pause: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_settings() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	_listen(options)
	_check(options.current_page() == &"hub", "the options open on the hub, not on a long page")
	for entry: String in ["SoundButton", "ControlsButton", "GraphicsButton", "AccessibilityButton"]:
		_check(options.get_node("%" + entry).is_visible_in_tree(), "the hub shows the %s entry" % entry)
	for page: StringName in [&"hub", &"sound", &"controls", &"graphics", &"accessibility"]:
		options.open_page(page)
		await process_frame
		_check(options.is_page_visible(page), "open_page shows «%s»" % page)
	for page: StringName in [&"sound", &"controls", &"graphics", &"accessibility"]:
		options.open_page(page)
		var title := {"sound": "Sonido", "controls": "Controles", "graphics": "Gráficos", "accessibility": "Accesibilidad"}[String(page)] as String
		_check(options.get_node("%Header").first_word == title, "the «%s» page shows its title in the header" % title)
	options.open_page(&"accessibility")
	await process_frame
	_check(not _visible_text(options).contains("reducir movimiento"), "no visible option text says «reducir movimiento»")
	_check(_visible_text(options).contains("reducir efectos visuales"), "the accessibility page exposes «Reducir efectos visuales»")
	for slider_name: String in ["MasterSlider", "MusicSlider", "AmbienceSlider", "SfxSlider", "CrewsSlider"]:
		_check(options.get_node("%VolumeGrid").has_node(slider_name), "the options have %s" % slider_name)
	_check(_events.is_empty(), "opening the options and changing page emits nothing")
	var grid: Control = options.get_node("%ControlsGrid")
	grid.get_node("MouseSensitivitySlider").value = 1.5
	_check(_events == [[&"mouse_sensitivity_change_requested", 1.5]], "moving the sensitivity emits its intent once")
	_events.clear()
	options.get_node("%SettingsGrid").get_node("FovSlider").value = 95.0
	_check(_events == [[&"fov_change_requested", 95.0]], "moving the field of view emits its intent once, in degrees")
	_events.clear()
	var subtitles: Button = options.get_node("%Subtitles")
	_check(subtitles.button_pressed and subtitles.text == "Subtítulos: Sí", "subtitles start on and say it with text")
	subtitles.button_pressed = false
	_check(_events == [[&"subtitles_change_requested", false]] and subtitles.text == "Subtítulos: No", "toggling subtitles emits its intent")
	_events.clear()
	options.get_node("%ReduceMotion").button_pressed = false
	_check(_events == [[&"reduce_motion_change_requested", true]], "turning animations off still emits the reduce_motion intent")
	_events.clear()
	options.get_node("%InvertY").button_pressed = true
	_check(_events == [[&"invert_y_change_requested", true]], "the invert-Y control emits its intent")
	_events.clear()
	options.get_node("%Fullscreen").button_pressed = true
	_check(_events == [[&"fullscreen_change_requested", true]], "the fullscreen control emits its intent")
	_events.clear()
	options.get_node("%Vsync").button_pressed = false
	_check(_events == [[&"vsync_change_requested", false]], "the VSync control emits its intent")
	_events.clear()
	# T-328 (A26-009): one slider per channel, and Ambiente is one of them, labelled in Spanish.
	var volume_grid: Node = options.get_node("%VolumeGrid")
	var sliders: int = 0
	for child: Node in volume_grid.get_children():
		if child is HSlider:
			sliders += 1
	_check(sliders == options.CHANNELS.size() and options.CHANNELS.has(&"ambience"), "one slider per channel, with Ambiente (%d)" % sliders)
	_check(options.CHANNEL_LABELS[&"ambience"] == "Ambiente", "the ambience slider says Ambiente")
	_check(is_equal_approx(options.get_volume(&"ambience"), options.default_volume), "Ambiente starts at the default volume")
	for channel: StringName in options.CHANNELS:
		var slider: HSlider = options.get_node("%VolumeGrid").get_node("%sSlider" % String(channel).capitalize())
		slider.value = 0.35
		_check(_events.size() == 1 and _events[0][1] == channel and is_equal_approx(_events[0][2], 0.35), "volume %s emits only its own channel" % channel)
		_events.clear()
	options.free()


## Hub and submenus: one page at a time, back inside the menu, ui_cancel leaves the hub.
## «Mostrar valores de barras» (UX-D7): off at start, emits its own intent once, the
## setter shows a saved value without emitting, and the title and pause menus forward it.
func _test_bar_values() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	var events: Array = []
	options.bar_values_change_requested.connect(func(on: bool) -> void: events.append(on))
	var button: Button = options.get_node("%BarValues")
	_check(not button.button_pressed and button.text == "Mostrar valores de barras: No" and not options.is_bar_values(), "the bar values start off and say it with text")
	button.button_pressed = true
	_check(events == [true] and button.text == "Mostrar valores de barras: Sí" and options.is_bar_values(), "toggling the bar values emits its intent once")
	events.clear()
	options.set_bar_values(false)
	_check(events.is_empty() and not button.button_pressed and button.text == "Mostrar valores de barras: No", "set_bar_values shows the saved value without an intent")
	options.free()
	for scene_path: String in [TITLE_PATH, PAUSE_PATH]:
		var menu: Control = (load(scene_path) as PackedScene).instantiate()
		root.add_child(menu)
		await process_frame
		var forwarded: Array = []
		menu.bar_values_change_requested.connect(func(on: bool) -> void: forwarded.append(on))
		var embedded: Control = menu.get_node("OptionsMenu")
		menu.set_bar_values(true)
		_check(forwarded.is_empty() and embedded.is_bar_values(), "%s shows the saved bar values without an intent" % scene_path.get_file())
		embedded.get_node("%BarValues").button_pressed = false
		_check(forwarded == [false], "%s forwards the bar values intent" % scene_path.get_file())
		menu.free()


func _test_pages() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	_listen(options)
	var backs: Array[int] = [0]
	options.back_requested.connect(func() -> void: backs[0] += 1)
	_check(options.current_page() == &"hub" and options.is_page_visible(&"hub"), "the hub is the first page")
	options.get_node("%GraphicsButton").pressed.emit()
	await process_frame
	_check(options.current_page() == &"graphics" and not options.is_page_visible(&"hub"), "Gráficos opens its submenu")
	_check(_events.is_empty() and backs[0] == 0, "opening a submenu emits no option intent")
	options.get_node("%BackButton").pressed.emit()
	await process_frame
	_check(options.current_page() == &"hub" and backs[0] == 0, "the submenu Volver returns to the hub without leaving")
	_check(options.get_node("%GraphicsButton").has_focus(), "Volver restores focus to the category that was open")
	options.open_page(&"sound")
	_push_action(&"ui_cancel")
	await process_frame
	_check(options.current_page() == &"hub" and backs[0] == 0, "ui_cancel in a submenu returns to the hub first")
	_push_action(&"ui_cancel")
	await process_frame
	_check(backs[0] == 1, "ui_cancel on the hub leaves the options once")
	for page: StringName in [&"sound", &"controls", &"graphics", &"accessibility"]:
		options.open_page(page)
		await process_frame
		_check(options.is_page_visible(page), "each submenu can be opened directly (%s)" % page)
		for other: StringName in [&"hub", &"sound", &"controls", &"graphics", &"accessibility"]:
			if other != page:
				_check(not options.is_page_visible(other), "%s hides every other page" % page)
	options.get_node("%BackButton").pressed.emit()
	_check(options.current_page() == &"hub" and backs[0] == 1, "Volver on the last submenu returns to the hub")
	options.get_node("%BackButton").pressed.emit()
	_check(backs[0] == 2, "the hub Volver emits back_requested")
	options.free()


## Every graphics control emits its own intent and a preset moves the visible knobs.
func _test_graphics() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	_listen(options)
	options.open_page(&"graphics")
	await process_frame
	_check(options.get_node("%PresetLow").is_visible_in_tree(), "the graphics page shows the preset buttons")
	_check(options.get_quality_preset() == &"medium" and options.get_msaa() == 1, "the default preset is Medio with MSAA 1 (2×)")
	_check(is_equal_approx(options.get_render_scale(), 0.92), "the default render scale is 0.92")
	_check(options.are_shadows_enabled(), "the default shadow toggle is enabled")
	_check(options.get_fps_cap() == 0, "the default FPS cap is uncapped")
	_check(options.get_window_size() == Vector2i(1920, 1080), "the default window size is 1920×1080")
	options.get_node("%PresetEpic").button_pressed = true
	_check(_events == [[&"quality_preset_change_requested", &"epic"]], "choosing Épico emits one preset intent")
	_check(options.get_msaa() == 3 and is_equal_approx(options.get_shadow_distance(), 100.0) and options.get_shadow_quality() == 2, "Épico moves MSAA, shadow distance and shadow quality")
	_events.clear()
	options.get_node("%PresetLow").button_pressed = true
	_check(_events == [[&"quality_preset_change_requested", &"low"]], "choosing Bajo emits one preset intent")
	_check(options.get_msaa() == 0 and is_equal_approx(options.get_shadow_distance(), 40.0) and options.get_shadow_quality() == 0, "Bajo moves the three knobs down")
	_check(not options.are_shadows_enabled() and is_equal_approx(options.get_render_scale(), 0.67), "Bajo disables shadows and lowers render scale")
	_events.clear()
	options.get_node("%Msaa8x").button_pressed = true
	_check(_events == [[&"msaa_change_requested", 3]] and options.get_msaa() == 3, "the MSAA control emits its level")
	_check(options.get_quality_preset() == PlayerPreferences.CUSTOM_PRESET, "touching a knob marks the preset as custom")
	_events.clear()
	options.get_node("%SettingsGrid").get_node("ShadowDistanceSlider").value = 95.0
	_check(_events.size() == 1 and _events[0][0] == &"shadow_distance_change_requested" and is_equal_approx(_events[0][1], 95.0), "the shadow distance slider emits meters")
	_check(options.get_node("%SettingsGrid").get_node("ShadowDistanceValue").text == "95 m", "the shadow distance is shown in meters")
	_events.clear()
	options.get_node("%ShadowQualityHigh").button_pressed = true
	_check(_events == [[&"shadow_quality_change_requested", 2]], "the shadow quality control emits its level")
	_check(options.get_node("%ShadowQualityHigh").button_pressed, "the chosen shadow quality stays selected")
	_check(options.are_shadows_enabled(), "raising shadow quality by hand re-enables shadows")
	_events.clear()
	var commits := [0]
	options.preferences_commit_requested.connect(func() -> void: commits[0] += 1)
	var settings_grid: Container = options.get_node("%SettingsGrid")
	settings_grid.get_node("RenderScaleSlider").value = 0.75
	_check(_events == [[&"render_scale_change_requested", 0.75]], "render scale emits its own preference intent")
	_check(options.get_quality_preset() == PlayerPreferences.CUSTOM_PRESET, "changing render scale marks the preset custom")
	settings_grid.get_node("RenderScaleSlider").drag_ended.emit(true)
	_check(commits[0] == 1, "ending a slider drag requests one preference commit")
	_events.clear()
	settings_grid.get_node("FpsCapChoices/FpsCap1").button_pressed = true
	_check(_events == [[&"fps_cap_change_requested", 60]], "the FPS selector emits the selected cap")
	_check(options.get_fps_cap() == 60, "the FPS selector shows the selected cap")
	_events.clear()
	settings_grid.get_node("WindowSizeChoices/WindowSize1").button_pressed = true
	_check(_events == [[&"window_size_change_requested", Vector2i(1600, 900)]], "the window-size selector emits the selected size")
	_check(options.get_window_size() == Vector2i(1600, 900), "the window-size selector shows the selected size")
	_events.clear()
	options.get_node("%ShadowsEnabled").button_pressed = false
	_check(_events == [[&"shadows_enabled_change_requested", false]], "the shadow toggle emits its state")
	_check(not options.are_shadows_enabled(), "the shadow toggle shows disabled")
	_events.clear()
	options.set_quality_preset(&"medium")
	_check(options.get_quality_preset() == &"medium" and options.get_msaa() == 1 and is_equal_approx(options.get_shadow_distance(), 60.0), "set_quality_preset shows the preset knobs")
	_check(options.are_shadows_enabled() and is_equal_approx(options.get_render_scale(), 0.92), "set_quality_preset restores shadow and render-scale values")
	_check(_events.is_empty(), "set_quality_preset emits nothing")
	options.set_msaa(9)
	options.set_shadow_distance(-10.0)
	options.set_shadow_quality(9)
	_check(options.get_msaa() == 3 and is_equal_approx(options.get_shadow_distance(), options.shadow_distance_min) and options.get_shadow_quality() == 2, "new graphics setters clamp to their range")
	options.free()


func _test_setters() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	_listen(options)
	options.set_mouse_sensitivity(0.5)
	options.set_fov(80.0)
	options.set_subtitles(false)
	options.set_invert_y(true)
	options.set_fullscreen(true)
	options.set_vsync(false)
	_check(is_equal_approx(options.get_mouse_sensitivity(), 0.5) and is_equal_approx(options.get_fov(), 80.0) and not options.is_subtitles(), "the setters show the values")
	_check(options.is_invert_y() and options.is_fullscreen() and not options.is_vsync(), "the new graphics and control setters show their values")
	options.set_mouse_sensitivity(99.0)
	options.set_fov(-5.0)
	_check(is_equal_approx(options.get_mouse_sensitivity(), options.mouse_sensitivity_max) and is_equal_approx(options.get_fov(), options.fov_min), "out of range values are clamped")
	options.set_mouse_sensitivity(NAN)
	options.set_fov(NAN)
	_check(is_equal_approx(options.get_mouse_sensitivity(), options.mouse_sensitivity_max) and is_equal_approx(options.get_fov(), options.fov_min), "NaN is ignored")
	_check(_events.is_empty(), "the setters never emit")
	_check(not options.get_node("%SettingsGrid").get_node("FovValue").text.contains(".") and options.get_node("%SettingsGrid").get_node("FovValue").text == "%d°" % int(options.fov_min), "the field of view is shown in degrees")
	await process_frame
	_check(not options.get_node("%Subtitles/StateFigure").is_on() and options.get_node("%InvertY/StateFigure").is_on() and options.get_node("%Fullscreen/StateFigure").is_on(), "the switches follow the setters without a signal")
	_check(options.get_node("%Subtitles/RowText/RowTitle").text == "Subtítulos: No", "the row title follows the setter text")
	options.free()


func _test_crews() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	_listen(options)
	var before: Dictionary = {}
	for channel: StringName in options.CHANNELS:
		before[channel] = options.get_volume(channel)
	options.get_node("%VolumeGrid").get_node("CrewsSlider").value = 0.0
	_check(_events == [[&"volume_change_requested", &"crews", 0.0]], "silencing Crews emits only the crews channel at 0")
	for channel: StringName in [&"master", &"music", &"ambience", &"sfx"]:
		_check(is_equal_approx(options.get_volume(channel), before[channel]) and options.get_volume(channel) > 0.0, "silencing Crews keeps %s" % channel)
	_check(is_zero_approx(options.get_volume(&"crews")), "Crews shows 0")
	options.free()


## T-328 (A31-016): hovering a slider takes the focus only while the pointer was the last
## device; after a key or pad press the focus stays where the player put it.
func _test_hover_focus() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	options.open_page(&"sound")
	await process_frame
	var master: HSlider = options.get_node("%VolumeGrid").get_node("MasterSlider")
	var music: HSlider = options.get_node("%VolumeGrid").get_node("MusicSlider")
	master.grab_focus()
	_check(options.is_last_input_mouse(), "a fresh menu assumes the pointer")
	music.mouse_entered.emit()
	_check(music.has_focus(), "hovering with the mouse takes the focus")
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_DPAD_DOWN
	press.pressed = true
	root.push_input(press)
	_check(not options.is_last_input_mouse(), "a pad press makes the pad the last device")
	master.grab_focus()
	music.mouse_entered.emit()
	_check(master.has_focus(), "a still pointer under a page change does not steal the pad focus")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(3, 0)
	root.push_input(motion)
	music.mouse_entered.emit()
	_check(options.is_last_input_mouse() and music.has_focus(), "moving the mouse gives hover focus back")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_DOWN
	key.pressed = true
	root.push_input(key)
	master.grab_focus()
	music.mouse_entered.emit()
	_check(master.has_focus(), "a key press also stops the hover focus")
	options.free()


func _test_keyboard() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	_listen(options)
	await process_frame
	var hub := _walk_focus(options)
	for expected: String in ["SoundButton", "ControlsButton", "GraphicsButton", "AccessibilityButton", "BackButton"]:
		_check(hub.has(expected), "the keyboard reaches the hub entry %s" % expected)
	var pages: Dictionary[StringName, Array] = {
		&"sound": ["MasterSlider", "MusicSlider", "SfxSlider", "CrewsSlider", "BackButton"],
		&"controls": ["MouseSensitivitySlider", "InvertY", "BackButton"],
		&"graphics": ["PresetLow", "PresetMedium", "PresetHigh", "PresetEpic", "MsaaOff", "Msaa2x", "Msaa4x", "Msaa8x", "ShadowQualityLow", "ShadowQualityMedium", "ShadowQualityHigh", "FovSlider", "UiScaleSlider", "ShadowDistanceSlider", "RenderScaleSlider", "FpsCap0", "FpsCap1", "FpsCap2", "FpsCap3", "WindowSize0", "WindowSize1", "WindowSize2", "Fullscreen", "Vsync", "ShadowsEnabled", "BackButton"],
		&"accessibility": ["Subtitles", "ReduceMotion", "BackButton"],
	}
	for page: StringName in pages:
		options.open_page(page)
		await process_frame
		var visited := _walk_focus(options)
		for expected: String in pages[page]:
			_check(visited.has(expected), "the keyboard reaches %s on the %s page" % [expected, page])
		if page == &"graphics":
			var graphics_scroll: ScrollContainer = options.get_node("%GraphicsScroll")
			var shadows_toggle: Button = options.get_node("%ShadowsEnabled")
			shadows_toggle.grab_focus()
			await process_frame
			_check(graphics_scroll.scroll_vertical > 0 and graphics_scroll.get_global_rect().encloses(shadows_toggle.get_global_rect()), "the graphics page scrolls lower focused options into view")
	_check(_events.is_empty(), "walking through the options emits nothing")
	options.free()


## Tab through the visible controls of the current page once; returns the names seen.
func _walk_focus(options: Control) -> Array[String]:
	var visited: Array[String] = []
	for i in 64:
		var focused: Control = root.gui_get_focus_owner()
		if focused == null or visited.has(String(focused.name)):
			break
		if not options.is_ancestor_of(focused):
			break
		visited.append(String(focused.name))
		_push_key(KEY_TAB)
	return visited


## "Escala del HUD": slider with the value written as text, keyboard and pad.
func _test_ui_scale() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	_listen(options)
	options.open_page(&"graphics")
	await process_frame
	var grid: Control = options.get_node("%SettingsGrid")
	_check(grid.has_node("UiScaleSlider") and grid.has_node("UiScaleValue"), "the options have the interface scale row")
	var slider: HSlider = grid.get_node("UiScaleSlider")
	var value_label: Label = grid.get_node("UiScaleValue")
	var caption_found: bool = false
	for child: Node in grid.get_children():
		if child is Label and (child as Label).text == "Escala del HUD":
			caption_found = true
	_check(caption_found, "the row says «Escala del HUD», what it scales (A14-006)")
	_check(is_equal_approx(options.get_ui_scale(), 1.0) and value_label.text == "100%", "the scale starts at 100% and says it with text")
	_check(is_equal_approx(slider.min_value, options.ui_scale_min) and is_equal_approx(slider.max_value, options.ui_scale_max) and options.ui_scale_min < 1.0 and options.ui_scale_max > 1.0, "the slider covers the exported range around 100%")
	_check(_events.is_empty(), "opening the options emits no scale")
	slider.value = 0.8
	_check(_events.size() == 1 and _events[0][0] == &"ui_scale_change_requested" and is_equal_approx(_events[0][1], 0.8), "moving the scale emits its intent once, as a factor")
	_check(value_label.text == "80%", "the value text follows the slider")
	_events.clear()
	grid.get_node("FovSlider").grab_focus()
	_push_action(&"ui_down")
	await process_frame
	_check(slider.has_focus(), "ui_down (arrow or d-pad) goes from the field of view to the scale")
	_push_action(&"ui_down")
	await process_frame
	var below: Control = root.gui_get_focus_owner()
	_check(below != null and below.name in [&"ShadowDistanceSlider", &"Fullscreen", &"Vsync"], "ui_down leaves the scale towards the shadow slider or the graphics toggles")
	_check(_events.is_empty(), "moving the focus emits nothing")
	slider.grab_focus()
	_push_action(&"ui_right")
	await process_frame
	_check(is_equal_approx(options.get_ui_scale(), 0.8 + slider.step) and _events.size() == 1, "ui_right on the focused slider raises the scale one step")
	_events.clear()
	await _push_joy(JOY_BUTTON_DPAD_LEFT)
	_check(is_equal_approx(options.get_ui_scale(), 0.8) and _events.size() == 1 and value_label.text == "80%", "the pad d-pad lowers it again")
	_check(slider.has_focus(), "the d-pad changes the value without leaving the slider")
	_events.clear()
	options.set_ui_scale(1.1)
	_check(is_equal_approx(options.get_ui_scale(), 1.1) and value_label.text == "110%" and _events.is_empty(), "set_ui_scale shows the value without emitting")
	options.set_ui_scale(9.0)
	_check(is_equal_approx(options.get_ui_scale(), options.ui_scale_max), "out of range scales are clamped")
	options.set_ui_scale(NAN)
	_check(is_equal_approx(options.get_ui_scale(), options.ui_scale_max) and _events.is_empty(), "NaN is ignored")
	options.free()


## Team feedback: the headers are the whole word in one color (no tinted tail).
func _test_headers() -> void:
	for path: String in HEADER_TEXTS:
		var menu: Control = await _spawn(path)
		var header: Control = menu.get_node("%Header")
		var whole: String = header.first_word + header.second_word
		_check(whole == HEADER_TEXTS[path], "%s header reads «%s»" % [path.get_file(), HEADER_TEXTS[path]])
		_check(header.second_word.is_empty() or header.second_color == header.first_color, "%s header is a single color" % path.get_file())
		menu.free()


func _test_quit_warning() -> void:
	var pause: Control = await _spawn(PAUSE_PATH)
	var quits: Array[int] = [0]
	pause.quit_requested.connect(func() -> void: quits[0] += 1)
	var warning: Label = pause.get_node("%QuitWarning")
	_check(quits[0] == 0, "nothing quits before the player presses Salir")
	_check(warning.text.contains("guarda al dormir"), "it says that the game saves when sleeping")
	_check(warning.text.contains("pierde") and warning.text.contains("día actual"), "it says that the current day is lost")
	var idle: Color = warning.get_theme_color(&"font_color")
	var quit_button: Button = pause.get_node("%QuitButton")
	var title_button: Button = pause.get_node("%TitleButton")
	var load_button: Button = pause.get_node("%LoadGameButton")
	pause.set_can_load_game(true)
	quit_button.grab_focus()
	_check(warning.get_theme_color(&"font_color") != idle and warning.text == pause.QUIT_WARNING, "selecting Salir makes it stand out, with the same text")
	_check(pause.get_node("%Ring/Detail").text.contains("pierdes el día"), "selecting Salir warns in the middle of the ring (concept B)")
	title_button.grab_focus()
	_check(warning.get_theme_color(&"font_color") != idle, "selecting Título highlights the lost-day warning")
	load_button.grab_focus()
	_check(warning.get_theme_color(&"font_color") != idle, "selecting Cargar partida highlights the lost-day warning")
	pause.get_node("%ResumeButton").grab_focus()
	_check(warning.get_theme_color(&"font_color") == idle, "leaving Salir turns the highlight off")
	_check(quits[0] == 0, "the warning alone never emits quit_requested")
	pause.free()


func _test_pause_destructive_confirms() -> void:
	var pause: Control = await _spawn(PAUSE_PATH)
	pause.set_can_load_game(true)
	var actions: Array[StringName] = []
	pause.title_requested.connect(func() -> void: actions.append(&"title"))
	pause.quit_requested.connect(func() -> void: actions.append(&"quit"))
	pause.load_game_requested.connect(func() -> void: actions.append(&"load"))
	pause.resume_requested.connect(func() -> void: actions.append(&"resume"))
	var confirm := pause.get_node_or_null(^"Confirm") as Control
	_check(confirm != null, "the pause reuses the shared confirmation panel")
	if confirm == null:
		pause.free()
		return
	var message: Label = confirm.get_node("%Message")
	var cancel: Button = confirm.get_node("%CancelButton")
	var accept: Button = confirm.get_node("%AcceptButton")
	var title_button: Button = pause.get_node("%TitleButton")
	var quit_button: Button = pause.get_node("%QuitButton")
	var load_button: Button = pause.get_node("%LoadGameButton")
	var buttons: Array[Button] = [title_button, quit_button, load_button]
	var labels: Array[String] = ["Título", "Salir", "Cargar partida"]
	var names: Array[StringName] = [&"title", &"quit", &"load"]
	for index in buttons.size():
		buttons[index].pressed.emit()
		_check(confirm.is_open() and actions.is_empty(), "%s asks before the action runs" % labels[index])
		_check(confirm.get_text().contains("progreso del día actual"), "%s explains that today's progress is lost" % labels[index])
		_check(message.text == "El juego guarda al dormir." and confirm.get_node("%Detail").visible and confirm.get_node("%Detail").text.begins_with("Si continúas"), "%s states the fact in bold and the consequence under it" % labels[index])
		_check(accept.danger and not cancel.danger, "%s marks only the destructive answer in coral" % labels[index])
		_check(cancel.text == "Cancelar" and cancel.has_focus(), "%s defaults to Cancelar" % labels[index])
		if index == buttons.size() - 1:
			_push_action(&"ui_cancel")
			await process_frame
		else:
			cancel.pressed.emit()
		_check(not confirm.is_open() and actions.is_empty() and buttons[index].has_focus(), "%s can be cancelled without losing the day" % labels[index])
		buttons[index].pressed.emit()
		accept.pressed.emit()
		_check(actions == [names[index]], "confirming %s emits its intent once" % labels[index])
		actions.clear()
	pause.free()


## The ring aims with the mouse from _input: while the confirmation locks the focus
## behind it, moving the mouse over the band must not try to focus a locked entry.
func _test_ring_aim_behind_confirm() -> void:
	var pause: Control = await _spawn(PAUSE_PATH)
	var ring: Control = pause.get_node("%Ring")
	var quit_button: Button = pause.get_node("%QuitButton")
	var confirm: Control = pause.get_node("Confirm")
	var counter := FocusWarningCounter.new()
	OS.add_logger(counter)
	quit_button.pressed.emit()
	await process_frame
	var center: Vector2 = ring.get_global_rect().get_center()
	var band: Vector2 = ring.get_band()
	var middle: float = (band.x + band.y) * 0.5
	for offset: Vector2 in [Vector2(0, -middle), Vector2(middle, 0), Vector2(0, middle), Vector2(-middle, 0)]:
		var motion := InputEventMouseMotion.new()
		motion.position = center + offset
		motion.global_position = center + offset
		root.push_input(motion, true)
		await process_frame
	OS.remove_logger(counter)
	_check(confirm.is_open() and confirm.get_node("%CancelButton").has_focus(), "the mouse over the ring keeps Cancelar selected while the confirmation is open")
	_check(counter.count == 0, "aiming at the locked ring does not try to grab the focus (got %d warnings)" % counter.count)
	confirm.get_node("%CancelButton").pressed.emit()
	await process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = center + Vector2(0, -middle)
	motion.global_position = motion.position
	root.push_input(motion, true)
	await process_frame
	_check(pause.get_node("%ResumeButton").has_focus(), "once the confirmation closes the mouse aims at the ring again")
	pause.free()


func _test_pause_forwarding() -> void:
	var pause: Control = await _spawn(PAUSE_PATH)
	_listen(pause)
	await _check_forwarding(pause, "pause")
	pause.free()


## R1 (session_flow) wires the graphics intents straight to the embedded
## OptionsMenu, so the title and the pause must not grow that contract.
func _test_direct_options_wiring() -> void:
	for path: String in [TITLE_PATH, PAUSE_PATH]:
		var menu: Control = await _spawn(path)
		var options: Control = menu.get_node("OptionsMenu")
		var label := path.get_file()
		for intent: StringName in GRAPHICS_INTENTS:
			_check(options.has_signal(intent), "%s exposes %s on its embedded options" % [label, intent])
			_check(not menu.has_signal(intent), "%s does not forward %s" % [label, intent])
		for setter: StringName in GRAPHICS_SETTERS:
			_check(options.has_method(setter), "%s exposes %s on its embedded options" % [label, setter])
			_check(not menu.has_method(setter), "%s does not forward %s" % [label, setter])
		var events: Array = []
		options.quality_preset_change_requested.connect(func(preset: StringName) -> void: events.append([&"quality_preset", preset]))
		options.msaa_change_requested.connect(func(level: int) -> void: events.append([&"msaa", level]))
		options.shadow_distance_change_requested.connect(func(meters: float) -> void: events.append([&"distance", meters]))
		options.shadow_quality_change_requested.connect(func(level: int) -> void: events.append([&"quality", level]))
		options.get_node("%PresetLow").button_pressed = true
		options.get_node("%Msaa8x").button_pressed = true
		options.get_node("%SettingsGrid").get_node("ShadowDistanceSlider").value = 95.0
		options.get_node("%ShadowQualityHigh").button_pressed = true
		_check(events.size() == 4, "%s: the embedded options emit the four graphics intents" % label)
		_check(events == [
			[&"quality_preset", &"low"], [&"msaa", 3], [&"distance", 95.0], [&"quality", 2],
		], "%s: the graphics intents keep their payloads" % label)
		options.set_quality_preset(&"low")
		_check(options.get_msaa() == 0 and is_equal_approx(options.get_shadow_distance(), 40.0) and options.get_shadow_quality() == 0, "%s applies a preset through the embedded options" % label)
		options.set_msaa(3)
		options.set_shadow_distance(100.0)
		options.set_shadow_quality(2)
		_check(options.get_msaa() == 3 and is_equal_approx(options.get_shadow_distance(), 100.0) and options.get_shadow_quality() == 2, "%s applies the graphics setters through the embedded options" % label)
		events.clear()
		options.set_quality_preset(&"high")
		options.set_msaa(2)
		options.set_shadow_distance(80.0)
		options.set_shadow_quality(1)
		_check(events.is_empty(), "%s: the graphics setters emit nothing" % label)
		menu.free()


## The rail revision: aligned blades, the glass slider and the two control families
## (quiet on/off rows with a switch, segmented cells with one green choice).
func _test_classic_option_controls() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	var grid: Container = options.get_node("%VolumeGrid")
	var caption: Label = null
	for child: Node in grid.get_children():
		if child is Label and (child as Label).text == "Volumen general":
			caption = child as Label
	var slider: HSlider = grid.get_node("MasterSlider")
	var value: Label = grid.get_node("MasterValue")
	# One glass blade per setting (caption | value over the slider), aligned on one rail.
	_check(grid.get_script() == load(BLADES_PATH) and grid.get_blade_count() == 5, "the volume grid lays out five rows")
	_check(grid.cells and grid.CELL_PAD_X > 0.0 and caption != null and caption.position.x >= grid.CELL_PAD_X,
		"each slider row sits in a padded glass cell, like the on/off rows")
	_check(caption != null and caption.get_theme_font_size(&"font_size") == 22, "slider captions use 22 px type")
	_check(slider.get_script() == load(SLIDER_PATH) and slider.custom_minimum_size == Vector2(300, 36), "sliders are the 300x36 shaped slider")
	var track := slider.get_theme_stylebox(&"slider") as StyleBoxFlat
	_check(track != null and not track.draw_center and track.border_width_left == 0 and track.corner_radius_top_left == 0 and is_equal_approx(track.content_margin_top, 12.0), "the theme track box is empty: the glass pill track is drawn by the slider")
	_check(slider.get_theme_stylebox(&"grabber_area") is StyleBoxEmpty, "no rounded fill box under the drawn fill")
	var fill: Color = slider.get_fill_color()
	_check(fill.g > fill.r and fill.g > fill.b and fill.s < Palette.BUTTON.s, "the filled track is the calm green of the glass buttons")
	_check(slider.get_heat() < 0.01, "a resting slider shows the rhombus knob (heat 0)")
	slider.mouse_entered.emit()
	await create_timer(0.4).timeout
	_check(slider.get_heat() > 0.99, "hovering the slider rounds the knob into a circle")
	slider.mouse_exited.emit()
	await create_timer(0.4).timeout
	_check(slider.get_heat() < 0.01, "leaving the slider turns the knob back into the rhombus")
	_check(value.custom_minimum_size == Vector2(88, 0) and value.get_theme_font_size(&"font_size") == 24 and value.get_theme_color(&"font_color") == Palette.TEXT and value.get_theme_constant(&"outline_size") == 0, "the value labels keep a fixed column and plain text")
	var toggles: Array[Button] = []
	for node: Node in options.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null and button.toggle_mode:
			toggles.append(button)
	_check(toggles.size() == 27, "the options keep nine on/off rows (T-310 adds the bar values, T-306 the objective markers, T-320 hold/toggle) and eighteen graphics cells")
	for toggle: Button in toggles:
		var normal := toggle.get_theme_stylebox(&"normal") as StyleBoxFlat
		var focus := toggle.get_theme_stylebox(&"focus") as StyleBoxFlat
		_check(toggle.has_method(&"is_hot") and toggle.get_script() == load(JUICE_PATH), "%s still uses the shared juicy_button" % toggle.name)
		_check(focus != null and not focus.draw_center and focus.border_width_left == 2 and focus.corner_radius_top_left >= 12 and focus.corner_detail > 1, "%s keeps the thin light ring with round corners" % toggle.name)
		if toggle.button_group != null:
			# Segmented cell: quiet glass at rest, brand-green when chosen, never a figure.
			var chosen := toggle.get_theme_stylebox(&"pressed") as StyleBoxFlat
			_check(normal != null and normal.corner_radius_top_left >= 10 and normal.corner_detail > 1 and normal.bg_color.a < 0.1 and normal.border_width_left == 1, "%s is a quiet rounded glass cell" % toggle.name)
			_check(chosen != null and _is_calm_green(chosen.bg_color) and chosen.border_width_left == 2, "%s is the calm green cell when chosen" % toggle.name)
			_check(toggle.get_node_or_null("StateFigure") == null, "%s shows its choice with the cell, not a figure" % toggle.name)
		else:
			# On/off row: a quiet cell that is always visible (the explicit click area);
			# only the switch is green when on.
			_check(normal != null and normal.bg_color.a > 0.0 and normal.bg_color.a < 0.1 and normal.border_width_left == 1 and normal.corner_detail > 1, "%s is a visible quiet row" % toggle.name)
			_check(toggle.alignment == HORIZONTAL_ALIGNMENT_LEFT, "%s reads as a settings row" % toggle.name)
			var figure: Control = toggle.get_node_or_null("StateFigure")
			_check(figure != null and figure.is_on() == toggle.button_pressed, "%s shows its state with the switch" % toggle.name)
			var row_title := toggle.get_node_or_null("RowText/RowTitle") as Label
			_check(row_title != null and row_title.text == toggle.text, "%s shows its title in the row" % toggle.name)
	options.open_page(&"graphics")
	await process_frame
	var focused_toggle: Button = options.get_node("%Fullscreen")
	focused_toggle.grab_focus()
	await process_frame
	var hot := focused_toggle.get_theme_stylebox(&"normal") as StyleBoxFlat
	_check(focused_toggle.is_hot() and hot != null and hot.bg_color.a > 0.0 and not Color(hot.bg_color, 1.0).is_equal_approx(Palette.BUTTON), "a focused row lifts with a quiet veil, not a green fill")
	var category: Button = options.get_node("%SoundButton")
	var category_style := category.get_theme_stylebox(&"normal") as StyleBoxFlat
	var back: Button = options.get_node("%BackButton")
	var back_style := back.get_theme_stylebox(&"normal") as StyleBoxFlat
	# Concept B (7/12): the categories are glass figures on a ring; Volver is the calm
	# purple glass on the shared rounded silhouette (C1, 8/12).
	_check(category.glass and not category_style.draw_center and back_style.bg_color.a < 0.3 and back_style.corner_detail > 1
		and back_style.bg_color.b > back_style.bg_color.g, "Volver is calm purple rounded glass, secondary to the ring categories")
	options.free()


## 7/12 redesign: glass figures instead of round pieces, figures follow every setter,
## the page entrance only animates drawing, and reduce_motion turns it off.
func _test_shaped_pages() -> void:
	var options: Control = await _spawn(OPTIONS_PATH)
	var msaa8: Button = options.get_node("%Msaa8x")
	options.set_msaa(3)
	await process_frame
	await process_frame
	_check(msaa8.button_pressed and not options.get_node("%Msaa4x").button_pressed, "set_msaa (no signal) selects the segment too")
	options.set_quality_preset(&"low")
	await process_frame
	await process_frame
	_check(options.get_node("%PresetLow").button_pressed and options.get_node("%MsaaOff").button_pressed and not msaa8.button_pressed, "a preset selects the cells of the knobs it sets")
	var chosen := options.get_node("%PresetLow").get_theme_stylebox(&"pressed") as StyleBoxFlat
	var quiet := options.get_node("%PresetHigh").get_theme_stylebox(&"normal") as StyleBoxFlat
	_check(chosen != null and _is_calm_green(chosen.bg_color) and quiet != null and quiet.bg_color.a < 0.1, "the chosen selector is the green cell, the others stay quiet")
	# Plain revision (8/12): no page title, badge or blade; the big header names the page.
	for page_name: String in ["SoundPage", "ControlsPage", "GraphicsPage", "AccessibilityPage"]:
		var page_node: Node = options.get_node("%" + page_name)
		_check(page_node.find_children("Badge", "", true, false).is_empty() and page_node.find_children("*Head", "", true, false).is_empty(),
			"%s has no title row or badge of its own" % page_name)
	var header: Control = options.get_node("%Header")
	for page_id: StringName in options.PAGE_TITLES:
		options.open_page(page_id)
		_check(header.first_word == options.PAGE_TITLES[page_id], "the header reads «%s» on %s" % [options.PAGE_TITLES[page_id], page_id])
	_check(header.first_word == "Accesibilidad", "the header follows the last page opened")
	var list: Control = options.get_node("%VolumeGrid")
	options.open_page(&"sound")
	await process_frame
	var slider: Control = list.get_node("MasterSlider")
	_check(list.is_entering(), "opening a page slides its blades in")
	var settled: Rect2 = list.get_blade_rect(0)
	for index in list.get_blade_count():
		var blade: Rect2 = list.get_blade_rect(index)
		_check(is_equal_approx(blade.position.x, settled.position.x) and is_equal_approx(blade.size.x, settled.size.x), "row %d shares the column and width" % index)
	await create_timer(0.8).timeout
	_check(not list.is_entering() and list.get_blade_rect(0) == settled and is_equal_approx(slider.modulate.a, 1.0), "the entrance settles without moving the layout")
	slider.grab_focus()
	await create_timer(0.5).timeout
	_check(slider.get_heat() > 0.9 and list.get_child(3 * 1 + 1).get_heat() < 0.1, "only the focused knob lights up; there is no blade behind the row")
	_check(not list.has_method(&"get_heat"), "the settings list draws no focus highlight of its own")
	options.open_page(&"accessibility")
	await process_frame
	await process_frame
	var subtitles: Button = options.get_node("%Subtitles")
	await create_timer(0.8).timeout
	_check(subtitles.has_focus() and is_equal_approx(subtitles.scale.x, subtitles.hot_scale), "the entrance keeps the focus pop of the first toggle")
	options.open_page(&"graphics")
	await create_timer(0.8).timeout
	var scale_slider: HSlider = options.get_node("%SettingsGrid").get_node("UiScaleSlider")
	_check(not scale_slider.scrollable and not (options.get_node("%ControlsGrid").get_node("MouseSensitivitySlider") as HSlider).scrollable, "the wheel scrolls the long pages instead of moving the slider under the cursor")
	options.set_reduce_motion(true)
	options.open_page(&"graphics")
	await process_frame
	_check(not options.get_node("%SettingsGrid").is_entering(), "reduce_motion opens pages without the entrance")
	options.free()
	var pause: Control = await _spawn(PAUSE_PATH)
	var embedded: Control = pause.get_node("OptionsMenu")
	var box := embedded.get_node("%Panel").get_theme_stylebox(&"panel") as StyleBoxFlat
	var title_menu: Control = await _spawn(TITLE_PATH)
	var title_box := title_menu.get_node("OptionsMenu/%Panel").get_theme_stylebox(&"panel") as StyleBoxFlat
	_check(box != null and title_box != null and box.corner_radius_top_left == title_box.corner_radius_top_left and box.corner_detail == title_box.corner_detail
		and box.bg_color == title_box.bg_color and embedded.get_node("%Panel").custom_minimum_size == title_menu.get_node("OptionsMenu/%Panel").custom_minimum_size,
		"inside the pause the options panel is the same as in the title (no octagon)")
	_check(embedded.find_children("RowDetail", "", true, false).is_empty(), "the on/off rows carry no description line")
	title_menu.free()
	pause.free()


## GDD 1.1.0 p. 35, UIX-002: new game, continue, options and exit.
func _test_title_entries() -> void:
	var title: Control = await _spawn(TITLE_PATH)
	_listen(title)
	var quits: Array[int] = [0]
	var starts: Array[int] = [0]
	title.quit_requested.connect(func() -> void: quits[0] += 1)
	title.start_requested.connect(func() -> void: starts[0] += 1)
	title.new_game_requested.connect(func() -> void: starts[0] += 1)
	title.continue_requested.connect(func() -> void: starts[0] += 1)
	title.set_save_status(&"READY")
	await process_frame
	var options_button: Button = title.get_node("%OptionsButton")
	for entry: String in ["ContinueButton", "NewGameButton", "OptionsButton", "QuitButton"]:
		_check(title.get_node("%" + entry).is_visible_in_tree(), "the title shows %s" % entry)
	options_button.grab_focus()
	_push_key(KEY_ENTER)
	await process_frame
	_check(title.is_options_open() and starts[0] == 0, "Opciones opens the options without starting")
	_check(root.gui_get_focus_owner() != null and title.get_node("OptionsMenu").is_ancestor_of(root.gui_get_focus_owner()), "the focus moves into the options")
	_push_key(KEY_ENTER)
	await process_frame
	_check(title.is_options_open() and starts[0] == 0, "Enter inside the options starts nothing behind")
	_check(title.get_node("%ContinueButton").get_focus_mode_with_override() == Control.FOCUS_NONE, "the entries behind the options cannot take the focus")
	_check(title.get_node("OptionsMenu").current_page() == &"sound", "Enter on the hub opens the first submenu")
	_events.clear()
	await _check_forwarding(title, "title")
	_push_action(&"ui_cancel")
	await process_frame
	_check(title.is_options_open() and title.get_node("OptionsMenu").current_page() == &"hub", "ui_cancel in a submenu returns to the options hub")
	_push_action(&"ui_cancel")
	await process_frame
	_check(not title.is_options_open() and options_button.has_focus(), "ui_cancel on the hub goes back to the Opciones entry")
	title.get_node("%QuitButton").pressed.emit()
	_check(quits[0] == 0 and title.is_confirm_open(), "Salir asks before closing the game")
	title.get_node("%Confirm").get_node("%AcceptButton").pressed.emit()
	_check(quits[0] == 1 and starts[0] == 0 and not title.is_exiting(), "confirming Salir emits quit_requested and nothing else")
	title.get_node("%ContinueButton").pressed.emit()
	(title.get_node("Center/Stack/SlotPicker/Slots/Slot1") as Button).pressed.emit()
	options_button.pressed.emit()
	title.get_node("%QuitButton").pressed.emit()
	_check(starts[0] == 1 and quits[0] == 1 and not title.is_options_open(), "during the exit transition the other entries do nothing")
	title.free()


func _check_forwarding(menu: Control, label: String) -> void:
	var options: Control = menu.get_node("OptionsMenu")
	menu.set_mouse_sensitivity(0.5)
	menu.set_fov(80.0)
	menu.set_subtitles(true)
	menu.set_volume(&"crews", 0.4)
	menu.set_ui_scale(0.9)
	menu.set_invert_y(false)
	menu.set_fullscreen(false)
	menu.set_vsync(true)
	_check(is_equal_approx(options.get_mouse_sensitivity(), 0.5) and is_equal_approx(options.get_fov(), 80.0) and options.is_subtitles() and is_equal_approx(options.get_volume(&"crews"), 0.4), "%s passes the values to its options" % label)
	_check(is_equal_approx(options.get_ui_scale(), 0.9), "%s passes the interface scale to its options" % label)
	_check(not options.is_invert_y() and not options.is_fullscreen() and options.is_vsync(), "%s passes the display and control values" % label)
	_check(_events.is_empty(), "%s: passing values emits nothing" % label)
	options.get_node("%VolumeGrid").get_node("CrewsSlider").value = 0.0
	options.get_node("%ControlsGrid").get_node("MouseSensitivitySlider").value = 1.5
	options.get_node("%SettingsGrid").get_node("FovSlider").value = 90.0
	options.get_node("%Subtitles").button_pressed = false
	options.get_node("%ReduceMotion").button_pressed = false
	options.get_node("%InvertY").button_pressed = true
	options.get_node("%Fullscreen").button_pressed = true
	options.get_node("%Vsync").button_pressed = false
	options.get_node("%SettingsGrid").get_node("UiScaleSlider").value = 1.2
	var scale_event: Array = _events.pop_back() if _events.size() == 9 else []
	_check(_events == [
		[&"volume_change_requested", &"crews", 0.0],
		[&"mouse_sensitivity_change_requested", 1.5],
		[&"fov_change_requested", 90.0],
		[&"subtitles_change_requested", false],
		[&"reduce_motion_change_requested", true],
		[&"invert_y_change_requested", true],
		[&"fullscreen_change_requested", true],
		[&"vsync_change_requested", false],
	], "%s forwards every intent once" % label)
	# The slider snaps 1.2 to min + n * step, so compare the float approximately.
	_check(scale_event.size() == 2 and scale_event[0] == &"ui_scale_change_requested" and is_equal_approx(scale_event[1], 1.2), "%s forwards the interface scale once" % label)
	_events.clear()


## The credits belong to #139: no credits scene exists yet, so it is not checked here.
func _test_shared_style() -> void:
	var boxes: Array[StyleBox] = []
	for path: String in [OPTIONS_PATH, PAUSE_PATH, CONFIRM_PATH]:
		var menu: Control = await _spawn(path)
		boxes.append(menu.get_node("%Panel").get_theme_stylebox(&"panel"))
		_check(menu.theme == load(THEME_PATH), "%s uses the shared theme" % path.get_file())
		_check(menu.get_node("%Header").get_script() == load("res://game/presentation/menus/scripts/title_logo.gd"), "%s uses the animated header" % path.get_file())
		for node: Node in menu.find_children("*", "Button", true, false):
			_check(node.has_method(&"is_hot"), "%s/%s reacts like the other buttons" % [path.get_file(), node.name])
		menu.free()
	var title: Control = await _spawn(TITLE_PATH)
	boxes.append(title.get_node("%Notice").get_theme_stylebox(&"panel"))
	title.free()
	# The options panel is the same glass, rounded like the buttons (8/12); the title
	# notice, pause and confirmation keep the rounded panel.
	var options_box := boxes[0] as StyleBoxFlat
	var rounded := boxes[1] as StyleBoxFlat
	_check(options_box != null and rounded != null and options_box.corner_detail > 1 and options_box.corner_radius_top_left == 20 and options_box.bg_color == rounded.bg_color and options_box.border_color == rounded.border_color, "the options panel keeps the shared glass with round corners")
	_check(boxes.slice(1).all(func(box: StyleBox) -> bool: return box == boxes[1]), "title notice, pause and confirmation share the rounded panel")


func _test_layout() -> void:
	for container_size in LAYOUT_SIZES:
		for path: String in [OPTIONS_PATH, PAUSE_PATH]:
			var holder := Control.new()
			holder.size = container_size
			root.add_child(holder)
			var menu: Control = (load(path) as PackedScene).instantiate()
			holder.add_child(menu)
			menu.set_reduce_motion(true)
			await process_frame
			await process_frame
			menu.hide()
			menu.show()  # replayed with reduce motion: no entrance scale
			await process_frame
			var pages: Array[StringName] = [&"hub"]
			if path == OPTIONS_PATH:
				pages = [&"hub", &"sound", &"controls", &"graphics", &"accessibility"]
			for page: StringName in pages:
				if menu.has_method(&"open_page"):
					menu.open_page(page)
					await process_frame
				var panel: Control = menu.get_node("%Panel")
				_check(Rect2(Vector2.ZERO, container_size).encloses(panel.get_global_rect()), "%s/%s fits in %s (%s)" % [path.get_file(), page, container_size, panel.size])
				if path == OPTIONS_PATH and page == &"hub":
					_check_hub_hint_clear(menu, container_size)
				for node: Node in menu.find_children("*", "Button", true, false):
					var button := node as Button
					if button.is_visible_in_tree() and not button.get("glass"):  # ring segments: the name shows in the middle of the ring
						var text_width: float = button.get_theme_font(&"font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x
						_check(text_width <= button.size.x - 24.0, "%s/%s: the text of %s is not cut in %s" % [path.get_file(), page, button.name, container_size])
			holder.free()


## The bottom segment (Gráficos) pops out toward the hint under the ring: with its
## glow it must still leave a visible gap above «Los cambios se aplican…».
func _check_hub_hint_clear(menu: Control, container_size: Vector2) -> void:
	var ring: Control = menu.get_node("%HubGrid")
	var hint: Control = menu.get_node("HubHint") if menu.has_node("HubHint") else menu.find_child("HubHint", true, false)
	var band: Vector2 = ring.get_band()
	var thickness: float = band.y - band.x
	var glow_half: float = 6.0
	var popped_bottom: float = ring.get_global_rect().get_center().y + band.y + thickness * (RingBand.POP_SHIFT + RingBand.POP_GROW) + glow_half
	var gap: float = hint.get_global_rect().position.y - popped_bottom
	_check(gap >= 8.0, "options hub: the popped Gráficos segment leaves room above the hint in %s (gap %.1f px)" % [container_size, gap])


func _test_playground() -> void:
	var playground: Control = await _spawn(PLAYGROUND_PATH)
	var pause: Control = playground.get_node("PauseMenu")
	var options: Control = pause.get_node("OptionsMenu")
	var log_label: Label = playground.get_node("%IntentLog")
	options.get_node("%SettingsGrid").get_node("FovSlider").value = 95.0
	_check(log_label.text.contains("fov_change_requested(95"), "the playground logs the field of view")
	options.get_node("%ControlsGrid").get_node("MouseSensitivitySlider").value = 1.25
	_check(log_label.text.contains("mouse_sensitivity_change_requested(1.25"), "the playground logs the sensitivity")
	options.get_node("%Subtitles").button_pressed = false
	_check(log_label.text.contains("subtitles_change_requested(false"), "the playground logs the subtitles")
	options.get_node("%VolumeGrid").get_node("CrewsSlider").value = 0.0
	_check(log_label.text.contains("volume_change_requested(&\"crews\", 0.00"), "the playground logs the Crews volume")
	options.get_node("%SettingsGrid").get_node("UiScaleSlider").value = 0.85
	_check(log_label.text.contains("ui_scale_change_requested(0.85"), "the playground logs the interface scale")
	options.get_node("%InvertY").button_pressed = true
	_check(log_label.text.contains("invert_y_change_requested(true"), "the playground logs invert-Y")
	options.get_node("%Fullscreen").button_pressed = true
	_check(log_label.text.contains("fullscreen_change_requested(true"), "the playground logs fullscreen")
	options.get_node("%Vsync").button_pressed = false
	_check(log_label.text.contains("vsync_change_requested(false"), "the playground logs VSync")
	var title_options: Control = playground.get_node("TitleMenu/OptionsMenu")
	_check(is_equal_approx(title_options.get_fov(), 95.0) and is_zero_approx(title_options.get_volume(&"crews")), "the playground keeps the options of the title and the pause in sync")
	_check(is_equal_approx(title_options.get_ui_scale(), 0.85), "the playground keeps the interface scale in sync")
	_check(title_options.is_invert_y() and title_options.is_fullscreen() and not title_options.is_vsync(), "the playground keeps the display and control options in sync")
	playground.free()


func _spawn(path: String) -> Control:
	var scene: Control = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	return scene


func _listen(menu: Control) -> void:
	_events.clear()
	for intent: StringName in INTENTS + GRAPHICS_INTENTS:
		if not menu.has_signal(intent):
			continue
		if intent == &"volume_change_requested":
			menu.connect(intent, func(c: StringName, v: float) -> void: _events.append([intent, c, v]))
		else:
			menu.connect(intent, func(v: Variant) -> void: _events.append([intent, v]))


func _push_key(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event)


## Through the Input singleton (not root.push_input): Slider reads the pad state there
## to step and repeat, so a pushed-only pad event would not move it.
func _push_joy(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _push_action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


## True when a visible Label of the options shows exactly [param text].
func _has_label(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return true
	return false


## Lowercased text of every label and button on screen, for the copy checks.
func _visible_text(root: Node) -> String:
	var parts := PackedStringArray()
	for node: Node in root.find_children("*", "Control", true, false):
		if node is Label:
			parts.append((node as Label).text)
		elif node is Button:
			parts.append((node as Button).text)
	return "\n".join(parts).to_lower()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


## A green glass pulled toward TEXT_MUTED (calm, 8/12): green leads, but it is no slab.
func _is_calm_green(color: Color) -> bool:
	return color.g > color.r and color.g > color.b and color.a < 0.5
