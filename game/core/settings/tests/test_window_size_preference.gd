extends SceneTree
## A window size is applied only after a player has saved one.

const PlayerPreferences := preload("res://game/core/settings/player_preferences.gd")

var _failures := 0


func _initialize() -> void:
	var path := "user://test_window_size_preference_%d.cfg" % Time.get_ticks_usec()
	var prefs := PlayerPreferences.new(path)
	_check(not prefs.has_key(&"window_size"), "a missing window-size key stays distinguishable from its fallback")
	_check(prefs.read(&"window_size") == Vector2i(1920, 1080), "a missing window-size key still reads the fallback")
	_check(prefs.set_graphics_value(&"window_size", Vector2i(1280, 720)), "a chosen window size is accepted")
	_check(prefs.has_key(&"window_size"), "a chosen window size becomes an explicit key")
	_check(prefs.flush(), "a chosen window size is saved")
	var reloaded := PlayerPreferences.new(path)
	_check(reloaded.has_key(&"window_size") and reloaded.read(&"window_size") == Vector2i(1280, 720), "the explicit window size survives reload")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if _failures == 0:
		print("test_window_size_preference: all checks passed")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
