extends SceneTree
## Headless proof that every option survives save/reload in PlayerPreferences and
## that the grouped options controls reach that storage (#153, options groups).
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_options_persistence.gd
##
## The display calls stay inside game/app/session (guarded for headless), so here we
## test the stored values on both sides of the contract: the options intents and the file.

const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"

const VALUES := {
	&"master": 0.35, &"music": 0.4, &"sfx": 0.55, &"crews": 0.2,
	&"sensitivity": 1.6, &"fov": 88.0, &"ui_scale": 1.15,
	&"subtitles": false, &"reduce_motion": true, &"bar_values": true,
	&"invert_y": true, &"fullscreen": true, &"vsync": false,
	&"pad_sensitivity": 1.8, &"hold_toggle": true,
	&"quality_preset": &"epic", &"msaa": 3, &"shadow_distance": 95.0,
	&"shadow_quality": 2, &"render_scale": 0.88,
}

var _failures: int = 0
var _roundtrip_path: String
var _wiring_path: String


func _initialize() -> void:
	var stamp := Time.get_ticks_usec()
	_roundtrip_path = "user://test_options_roundtrip_%d.cfg" % stamp
	_wiring_path = "user://test_options_wiring_%d.cfg" % stamp
	_remove(_roundtrip_path)
	_remove(_wiring_path)
	_test_preference_roundtrip()
	_test_old_settings_file()
	await _test_options_reach_preferences()
	await _test_objective_markers_option()
	await _test_pad_and_hold_options()
	_remove(_roundtrip_path)
	_remove(_wiring_path)
	if _failures == 0:
		print("test_options_persistence: all checks passed")
	quit(0 if _failures == 0 else 1)


## Every default and every stored key survives a fresh PlayerPreferences.
func _test_preference_roundtrip() -> void:
	var defaults := PlayerPreferences.new(_roundtrip_path)
	for key: StringName in PlayerPreferences.DEFAULTS:
		_check(defaults.read(key) == PlayerPreferences.DEFAULTS[key], "default %s is %s" % [key, PlayerPreferences.DEFAULTS[key]])
	for key: StringName in VALUES:
		defaults.write(key, VALUES[key])
	var reloaded := PlayerPreferences.new(_roundtrip_path)
	for key: StringName in VALUES:
		_check(reloaded.read(key) == VALUES[key], "%s survives save/reload (%s)" % [key, VALUES[key]])


## A settings file saved before bar_values existed (v1.0.0) loads and reads it as off.
func _test_old_settings_file() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value(PlayerPreferences.SECTION, "subtitles", false)
	legacy.set_value(PlayerPreferences.SECTION, "master", 0.3)
	legacy.save(_roundtrip_path)
	var prefs := PlayerPreferences.new(_roundtrip_path)
	_check(prefs.read(&"bar_values") == false, "a file without bar_values reads it as off")
	_check(prefs.read(&"subtitles") == false and is_equal_approx(prefs.read(&"master"), 0.3), "the other saved values of that file are kept")
	_remove(_roundtrip_path)


## UX-D6: objective markers are on by default (also for a v1.0.0 settings file)
## and the Accesibilidad toggle turns them off.
func _test_objective_markers_option() -> void:
	_check(PlayerPreferences.DEFAULTS.get(&"objective_markers", false) == true, "objective markers default to on")
	if not PlayerPreferences.DEFAULTS.has(&"objective_markers"):
		return
	var legacy := ConfigFile.new()
	legacy.set_value(PlayerPreferences.SECTION, "subtitles", false)
	legacy.save(_wiring_path)
	_check(PlayerPreferences.new(_wiring_path).read(&"objective_markers") == true,
		"a settings file without the key shows objective markers")
	var prefs := PlayerPreferences.new(_wiring_path)
	var options: Control = (load(OPTIONS_PATH) as PackedScene).instantiate()
	root.add_child(options)
	await process_frame
	_check(options.has_signal(&"objective_markers_change_requested"), "the options screen offers the marker toggle")
	if options.has_signal(&"objective_markers_change_requested"):
		options.objective_markers_change_requested.connect(func(v: bool) -> void: prefs.write(&"objective_markers", v))
		options.set_objective_markers(true)
		var toggle: Button = options.get_node("%ObjectiveMarkers")
		_check(toggle.button_pressed and toggle.text.ends_with("Sí"), "the toggle starts on")
		toggle.button_pressed = false
		_check(toggle.text.ends_with("No") and not options.is_objective_markers(), "the toggle reads off")
	options.free()
	await process_frame
	_check(PlayerPreferences.new(_wiring_path).read(&"objective_markers") == false,
		"turning the toggle off stores objective_markers false")
	_remove(_wiring_path)


## T-320: the pad slider and the hold/toggle switch emit intents that reach storage.
func _test_pad_and_hold_options() -> void:
	var prefs := PlayerPreferences.new(_wiring_path)
	var options: Control = (load(OPTIONS_PATH) as PackedScene).instantiate()
	root.add_child(options)
	await process_frame
	options.pad_sensitivity_change_requested.connect(func(v: float) -> void: prefs.write(&"pad_sensitivity", v))
	options.hold_toggle_change_requested.connect(func(v: bool) -> void: prefs.write(&"hold_toggle", v))
	var slider: HSlider = options.get_node("%ControlsGrid").get_node("PadSensitivitySlider")
	_check(is_equal_approx(slider.value, 1.0), "the pad slider starts at 1x")
	slider.value = 2.0
	var toggle: Button = options.get_node("%HoldToggle")
	_check(toggle.text == "Alternar en vez de mantener: No", "the hold toggle starts off and reads in Spanish")
	toggle.button_pressed = true
	_check(toggle.text.ends_with("Sí") and options.is_hold_toggle(), "the toggle reads on")
	options.free()
	await process_frame
	var reloaded := PlayerPreferences.new(_wiring_path)
	_check(is_equal_approx(float(reloaded.read(&"pad_sensitivity")), 2.0), "the pad sensitivity is stored")
	_check(reloaded.read(&"hold_toggle") == true, "the hold toggle is stored")
	_remove(_wiring_path)


## Every visible control of the four groups reaches PlayerPreferences and survives.
func _test_options_reach_preferences() -> void:
	var prefs := PlayerPreferences.new(_wiring_path)
	var options: Control = (load(OPTIONS_PATH) as PackedScene).instantiate()
	root.add_child(options)
	await process_frame
	await process_frame
	options.volume_change_requested.connect(func(channel: StringName, v: float) -> void:
		prefs.write(channel, v))
	options.mouse_sensitivity_change_requested.connect(func(v: float) -> void: prefs.write(&"sensitivity", v))
	options.fov_change_requested.connect(func(v: float) -> void: prefs.write(&"fov", v))
	options.ui_scale_change_requested.connect(func(v: float) -> void: prefs.write(&"ui_scale", v))
	options.subtitles_change_requested.connect(func(v: bool) -> void: prefs.write(&"subtitles", v))
	options.reduce_motion_change_requested.connect(func(v: bool) -> void: prefs.write(&"reduce_motion", v))
	options.bar_values_change_requested.connect(func(v: bool) -> void: prefs.write(&"bar_values", v))
	options.invert_y_change_requested.connect(func(v: bool) -> void: prefs.write(&"invert_y", v))
	options.fullscreen_change_requested.connect(func(v: bool) -> void: prefs.write(&"fullscreen", v))
	options.vsync_change_requested.connect(func(v: bool) -> void: prefs.write(&"vsync", v))
	options.quality_preset_change_requested.connect(func(preset: StringName) -> void: prefs.write_preset(preset))
	options.msaa_change_requested.connect(func(level: int) -> void:
		prefs.write(&"msaa", level)
		prefs.write(&"quality_preset", PlayerPreferences.CUSTOM_PRESET))
	options.shadow_distance_change_requested.connect(func(meters: float) -> void:
		prefs.write(&"shadow_distance", meters)
		prefs.write(&"quality_preset", PlayerPreferences.CUSTOM_PRESET))
	options.shadow_quality_change_requested.connect(func(level: int) -> void:
		prefs.write(&"shadow_quality", level)
		prefs.write(&"quality_preset", PlayerPreferences.CUSTOM_PRESET))
	options.get_node("%VolumeGrid/MasterSlider").value = 0.25
	options.get_node("%VolumeGrid/MusicSlider").value = 0.45
	options.get_node("%VolumeGrid/SfxSlider").value = 0.65
	options.get_node("%VolumeGrid/CrewsSlider").value = 0.15
	options.get_node("%ControlsGrid/MouseSensitivitySlider").value = 1.5
	options.get_node("%SettingsGrid/FovSlider").value = 90.0
	options.get_node("%SettingsGrid/UiScaleSlider").value = 1.1
	options.get_node("%Subtitles").button_pressed = false
	options.get_node("%ReduceMotion").button_pressed = false
	options.get_node("%BarValues").button_pressed = true
	options.get_node("%InvertY").button_pressed = true
	options.get_node("%Fullscreen").button_pressed = true
	options.get_node("%Vsync").button_pressed = false
	options.get_node("%PresetEpic").button_pressed = true
	await process_frame
	options.get_node("%Msaa8x").button_pressed = true
	options.get_node("%ShadowQualityHigh").button_pressed = true
	options.get_node("%SettingsGrid").get_node("ShadowDistanceSlider").value = 95.0
	options.free()
	await process_frame
	var reloaded := PlayerPreferences.new(_wiring_path)
	_check(is_equal_approx(reloaded.read(&"master"), 0.25), "Sonido stores the master volume")
	_check(is_equal_approx(reloaded.read(&"music"), 0.45), "Sonido stores the music volume")
	_check(is_equal_approx(reloaded.read(&"sfx"), 0.65), "Sonido stores the effects volume")
	_check(is_equal_approx(reloaded.read(&"crews"), 0.15), "Sonido stores the Crews volume")
	_check(is_equal_approx(reloaded.read(&"sensitivity"), 1.5), "Controles stores the sensitivity")
	_check(reloaded.read(&"invert_y") == true, "Controles stores invert_y")
	_check(is_equal_approx(reloaded.read(&"fov"), 90.0), "Gráficos stores the field of view")
	_check(is_equal_approx(reloaded.read(&"ui_scale"), 1.1), "Gráficos stores the interface scale")
	_check(reloaded.read(&"fullscreen") == true, "Gráficos stores fullscreen")
	_check(reloaded.read(&"vsync") == false, "Gráficos stores vsync off")
	_check(reloaded.read(&"subtitles") == false, "Accesibilidad stores the subtitles")
	_check(reloaded.read(&"reduce_motion") == true, "Accesibilidad stores Reducir efectos visuales on as reduce_motion true")
	_check(reloaded.read(&"bar_values") == true, "Accesibilidad stores Mostrar valores de barras")
	_check(reloaded.read(&"msaa") == 3, "Gráficos stores the MSAA level")
	_check(is_equal_approx(reloaded.read(&"shadow_distance"), 95.0), "Gráficos stores the shadow distance")
	_check(reloaded.read(&"shadow_quality") == 2, "Gráficos stores the shadow quality")
	_check(reloaded.read(&"quality_preset") == PlayerPreferences.CUSTOM_PRESET, "moving a knob stores the custom preset")
	_check(reloaded.read(&"render_scale") is float, "Gráficos keeps the render scale as a float")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
