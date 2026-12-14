extends SceneTree
## Covers graphics options that can be changed outside a quality preset.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_graphics_options.gd

class CountingPreferences:
	extends PlayerPreferences
	var save_count: int = 0

	func _save() -> Error:
		save_count += 1
		return _config.save(_path)


var _failures: int = 0


func _initialize() -> void:
	_test_defaults()
	_test_buffered_graphics_write()
	if _failures == 0:
		print("test_graphics_options: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_defaults() -> void:
	_check(PlayerPreferences.DEFAULTS.has(&"fps_cap"), "FPS cap has a saved preference key")
	_check(PlayerPreferences.DEFAULTS.get(&"fps_cap", -1) == 0, "FPS cap keeps the current uncapped default")
	_check(PlayerPreferences.DEFAULTS.has(&"window_size"), "windowed size has a saved preference key")
	_check(PlayerPreferences.DEFAULTS.get(&"window_size", Vector2i.ZERO) == Vector2i(1920, 1080), "window size keeps the current default")


func _test_buffered_graphics_write() -> void:
	var path := "user://test_graphics_options_%d.cfg" % Time.get_ticks_usec()
	var prefs := CountingPreferences.new(path)
	if not prefs.has_method(&"set_value") or not prefs.has_method(&"set_graphics_value") or not prefs.has_method(&"flush"):
		_check(false, "PlayerPreferences exposes deferred graphics writes")
		return
	for index in 20:
		prefs.call(&"set_value", &"render_scale", 0.5 + float(index % 10) * 0.05)
	_check(prefs.save_count == 0, "slider ticks do not write settings.cfg")
	_check(bool(prefs.call(&"set_graphics_value", &"render_scale", 0.75)), "a graphics change is accepted")
	_check(prefs.read(&"quality_preset") == PlayerPreferences.CUSTOM_PRESET, "a manual graphics change marks the preset custom")
	_check(bool(prefs.call(&"flush")), "a dirty graphics setting is saved on release")
	_check(prefs.save_count == 1, "one slider release writes settings.cfg once")
	_check(not bool(prefs.call(&"flush")), "a second release with no changes does not write again")
	_check(prefs.save_count == 1, "an unchanged setting does not add another write")
	var reloaded := PlayerPreferences.new(path)
	_check(is_equal_approx(float(reloaded.read(&"render_scale")), 0.75), "the final render scale survives save/reload")
	_check(reloaded.read(&"quality_preset") == PlayerPreferences.CUSTOM_PRESET, "the custom preset marker survives save/reload")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
