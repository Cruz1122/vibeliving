extends SceneTree
## Proves that the options signals reach session graphics, including deferred saves.

const OPTIONS_PATH := "res://game/presentation/menus/options_menu.tscn"
const PlayerPreferences := preload("res://game/core/settings/player_preferences.gd")
const SessionFlow := preload("res://game/app/session/session_flow.gd")

class CountingPreferences:
	extends PlayerPreferences
	var save_count := 0

	func _save() -> Error:
		save_count += 1
		return _config.save(_path)


## Stands for the title: it records the quality its 3D room receives.
class MenuStub:
	extends Control
	var render_scale := 0.0

	func set_render_quality(_msaa: int, scale_3d: float) -> void:
		render_scale = scale_3d


var _failures := 0


func _initialize() -> void:
	await _test_window_size_policy()
	await _test_graphics_session_wiring()
	if _failures == 0:
		print("test_graphics_preferences: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_window_size_policy() -> void:
	var flow := SessionFlow.new()
	if not flow.has_method(&"window_rect_for_usable_rect"):
		_check(false, "session clamps and centres a requested window rect")
		flow.free()
		return
	var usable := Rect2i(Vector2i(120, 40), Vector2i(1366, 728))
	var clamped: Rect2i = flow.call(&"window_rect_for_usable_rect", Vector2i(1920, 1080), usable)
	_check(clamped == usable, "a 1920x1080 request clamps to a 1366x728 usable screen")
	var centred: Rect2i = flow.call(&"window_rect_for_usable_rect", Vector2i(1280, 720), usable)
	_check(centred == Rect2i(Vector2i(163, 44), Vector2i(1280, 720)), "a fitting window is centred inside the usable screen")
	if not flow.has_method(&"apply_saved_window_size"):
		_check(false, "session exposes saved-window-size application")
	else:
		var path := "user://test_session_window_size_%d.cfg" % Time.get_ticks_usec()
		var prefs := PlayerPreferences.new(path)
		_check(not prefs.has_key(&"window_size"), "a default size is not an explicit player choice")
		_check(not bool(flow.call(&"apply_saved_window_size", prefs, "headless")), "session does not apply a window size without a saved key")
		_remove(path)
	_check(flow.window_mode_allows_resize(DisplayServer.WINDOW_MODE_WINDOWED), "windowed mode allows a window-size change")
	_check(not flow.window_mode_allows_resize(DisplayServer.WINDOW_MODE_FULLSCREEN), "fullscreen mode blocks a window-size change")
	_check(not flow.window_mode_allows_resize(DisplayServer.WINDOW_MODE_MAXIMIZED), "maximized mode blocks a window-size change")
	flow.free()


func _test_graphics_session_wiring() -> void:
	var flow := SessionFlow.new()
	if not flow.has_method(&"_wire_graphics_options"):
		_check(false, "SessionFlow uses its production graphics signal wiring helper")
		flow.free()
		return
	var path := "user://test_session_graphics_preferences_%d.cfg" % Time.get_ticks_usec()
	var prefs := CountingPreferences.new(path)
	flow._preferences = prefs

	var title_menu := _menu_with_options("TitleMenu")
	var pause_menu := _menu_with_options("PauseMenu")
	root.add_child(title_menu)
	root.add_child(pause_menu)
	await process_frame
	flow._title = title_menu
	flow._pause = pause_menu
	var title_options: Control = title_menu.get_node(^"OptionsMenu")
	var pause_options: Control = pause_menu.get_node(^"OptionsMenu")
	flow.call(&"_wire_graphics_options", title_options)
	flow.call(&"_wire_graphics_options", pause_options)
	flow.call(&"_set_window_size_hint_visible", true)
	var window_hint := title_options.find_child("WindowSizeHint", true, false) as Label
	_check(window_hint != null and window_hint.visible, "session shows a hint when the current mode blocks window resizing")
	flow.call(&"_set_window_size_hint_visible", false)

	var old_profile := _light_profile("OldProfile")
	root.add_child(old_profile)
	flow.call(&"_refresh_shadow_lights", self)
	_check(flow._cached_shadow_lights.size() == 2, "session caches both directional lights after a world mount")
	old_profile.free()
	var profile := _light_profile("RebuiltProfile")
	root.add_child(profile)
	flow.call(&"_refresh_shadow_lights", self)
	var sun: DirectionalLight3D = profile.get_node(^"Sun")
	var moon: DirectionalLight3D = profile.get_node(^"Moon")
	_check(flow._cached_shadow_lights.size() == 2 and flow._cached_shadow_lights.has(sun) and flow._cached_shadow_lights.has(moon), "session refreshes its shadow cache after a world rebuild")

	var forest := MeadowForest.new()
	root.add_child(forest)
	forest.plant([], PackedVector3Array(), func(_point: Vector2) -> float: return 0.0)
	flow.call(&"_refresh_shadow_receivers", self)
	_check(flow._cached_shadow_receivers.has(forest), "session caches MeadowForest as a shadow-distance receiver")
	var initial_forest_casters := forest.get_shadow_caster_count()
	_check(initial_forest_casters > 0, "synthetic MeadowForest starts with near shadow casters (%d)" % initial_forest_casters)

	var original_fps_cap := Engine.max_fps
	var fps_button := title_options.find_child("FpsCap1", true, false) as Button
	_check(fps_button != null, "the FPS cap choice is available in OptionsMenu")
	if fps_button != null:
		fps_button.button_pressed = true
		_check(Engine.max_fps == 60, "the FPS cap option reaches Engine.max_fps through session wiring")
	var shadows_button := title_options.find_child("ShadowsEnabled", true, false) as Button
	_check(shadows_button != null, "the shadows toggle is available in OptionsMenu")
	if shadows_button != null:
		shadows_button.button_pressed = false
		_check(not sun.shadow_enabled and not moon.shadow_enabled, "the shadows-off option reaches the current scene lights")
		_check(forest.get_shadow_caster_count() == 0, "the shadows-off option disables MeadowForest shadow casters")
		shadows_button.button_pressed = true
		_check(forest.get_shadow_caster_count() == initial_forest_casters, "re-enabling shadows restores MeadowForest shadow casters")

	var shadow_distance_slider := title_options.find_child("ShadowDistanceSlider", true, false) as HSlider
	_check(shadow_distance_slider != null, "the shadow-distance slider is available in OptionsMenu")
	if shadow_distance_slider != null:
		shadow_distance_slider.value = 60.0
		var casters_60 := forest.get_shadow_caster_count()
		shadow_distance_slider.value = 100.0
		var casters_100 := forest.get_shadow_caster_count()
		_check(casters_100 > casters_60,
			"raising shadow distance through OptionsMenu increases MeadowForest casters (%d -> %d)" % [casters_60, casters_100])

	var render_scale := title_options.find_child("RenderScaleSlider", true, false) as HSlider
	_check(render_scale != null, "the render-scale slider is available in OptionsMenu")
	if render_scale != null:
		var saves_before_ticks := prefs.save_count
		for value: float in [0.8, 0.75, 0.7, 0.65, 0.6]:
			render_scale.value = value
		_check(prefs.save_count == saves_before_ticks, "slider ticks through session wiring do not write settings")
		var final_scale := render_scale.value
		_check(is_equal_approx(title_menu.get(&"render_scale"), final_scale), "the render scale also reaches the room behind the title")
		flow._exit_tree()
		_check(prefs.save_count == saves_before_ticks + 1, "SessionFlow._exit_tree flushes the pending slider value once")
		var reloaded := PlayerPreferences.new(path)
		_check(is_equal_approx(float(reloaded.read(&"render_scale")), final_scale), "the _exit_tree flush persists the final slider value")

	Engine.max_fps = original_fps_cap
	flow.free()
	title_menu.free()
	pause_menu.free()
	profile.free()
	forest.free()
	_remove(path)
	await process_frame


func _menu_with_options(menu_name: String) -> Control:
	var menu := MenuStub.new()
	menu.name = menu_name
	menu.size = Vector2(1920, 1080)
	var options := (load(OPTIONS_PATH) as PackedScene).instantiate() as Control
	options.name = "OptionsMenu"
	options.set("show_backdrop", false)
	menu.add_child(options)
	return menu


func _light_profile(profile_name: String) -> Node3D:
	var profile := Node3D.new()
	profile.name = profile_name
	profile.add_to_group(&"vibeliving_visual_profile")
	for light_name: String in ["Sun", "Moon"]:
		var light := DirectionalLight3D.new()
		light.name = light_name
		light.shadow_enabled = true
		profile.add_child(light)
	return profile


func _remove(path: String) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		var candidate := path + suffix
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
