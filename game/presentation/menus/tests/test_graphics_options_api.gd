extends SceneTree
## Covers the public graphics controls added for low-end PCs.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_graphics_options_api.gd

const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const GRAPHICS_SIGNALS: Array[StringName] = [
	&"render_scale_change_requested",
	&"shadows_enabled_change_requested",
	&"fps_cap_change_requested",
	&"window_size_change_requested",
	&"preferences_commit_requested",
]
const GRAPHICS_METHODS: Array[StringName] = [
	&"set_render_scale",
	&"get_render_scale",
	&"set_shadows_enabled",
	&"are_shadows_enabled",
	&"set_fps_cap",
	&"get_fps_cap",
	&"set_window_size",
	&"get_window_size",
	&"set_window_size_hint_visible",
]

var _failures := 0


func _initialize() -> void:
	await _test_graphics_options_api()
	if _failures == 0:
		print("test_graphics_options_api: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_graphics_options_api() -> void:
	var options: Control = (load(OPTIONS_PATH) as PackedScene).instantiate()
	root.add_child(options)
	await process_frame
	for signal_name: StringName in GRAPHICS_SIGNALS:
		_check(options.has_signal(signal_name), "OptionsMenu exposes %s" % signal_name)
	for method_name: StringName in GRAPHICS_METHODS:
		_check(options.has_method(method_name), "OptionsMenu exposes %s" % method_name)
	_check(options.find_child("ShadowsEnabled", true, false) != null, "OptionsMenu has the shadow toggle")
	_check(options.find_child("RenderScaleSlider", true, false) != null, "OptionsMenu has the render-scale slider")
	_check(options.find_child("FpsCapChoices", true, false) != null, "OptionsMenu has the FPS cap selector")
	_check(options.find_child("WindowSizeChoices", true, false) != null, "OptionsMenu has the window-size selector")
	var hint: Control = options.find_child("WindowSizeHint", true, false) as Control
	_check(hint != null, "OptionsMenu has a window-size mode hint")
	if options.has_method(&"set_window_size_hint_visible") and hint != null:
		options.call(&"set_window_size_hint_visible", true)
		_check(hint.visible, "OptionsMenu shows the window-size mode hint")
		options.call(&"set_window_size_hint_visible", false)
		_check(not hint.visible, "OptionsMenu hides the window-size mode hint")
	options.free()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
