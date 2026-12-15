extends SceneTree
## A 1.0 settings file loads with the T-320 defaults, and its vertical FOV is
## migrated to the horizontal slider exactly once (A31-014).
## Run: godot --headless --path . -s res://game/core/settings/tests/test_pad_preferences.gd

const PATH := "user://test_pad_preferences.cfg"

var _failures: Array[String] = []


func _initialize() -> void:
	_remove()
	_test_defaults_for_a_1_0_file()
	_test_fov_migration_runs_once()
	_test_fresh_file_keeps_the_new_default()
	_test_migration_clamps_to_the_slider()
	_remove()
	if _failures.is_empty():
		print("[test_pad_preferences] PASS: new preferences are save-tolerant.")
		quit(0)
		return
	for failure in _failures:
		print("[test_pad_preferences] FAIL: %s" % failure)
	quit(1)


func _write_legacy(values: Dictionary) -> void:
	var legacy := ConfigFile.new()
	for key: String in values:
		legacy.set_value(PlayerPreferences.SECTION, key, values[key])
	legacy.save(PATH)


func _test_defaults_for_a_1_0_file() -> void:
	_write_legacy({"subtitles": false, "master": 0.3, "sensitivity": 1.4})
	var prefs := PlayerPreferences.new(PATH)
	_check(is_equal_approx(float(prefs.read(&"pad_sensitivity")), 1.0), "a 1.0 file reads pad_sensitivity 1.0")
	_check(prefs.read(&"hold_toggle") == false, "a 1.0 file reads hold_toggle off")
	_check(is_equal_approx(float(prefs.read(&"fov")), PlayerPreferences.DEFAULT_FOV),
		"a 1.0 file without fov reads the horizontal default")
	_check(prefs.read(&"subtitles") == false and is_equal_approx(float(prefs.read(&"sensitivity")), 1.4),
		"the other stored values are kept")
	_remove()


func _test_fov_migration_runs_once() -> void:
	# 75 was the default vertical FOV of 1.0; 16:9 makes that ~107 degrees across.
	_write_legacy({"fov": 75.0})
	var migrated := PlayerPreferences.new(PATH)
	var expected := PlayerPreferences.vertical_to_horizontal_fov(75.0)
	_check(is_equal_approx(float(migrated.read(&"fov")), expected),
		"a stored vertical FOV is converted (%.1f)" % float(migrated.read(&"fov")))
	var again := PlayerPreferences.new(PATH)
	_check(is_equal_approx(float(again.read(&"fov")), expected), "the converted value is persisted")
	again.write(&"fov", 80.0)
	_check(is_equal_approx(float(PlayerPreferences.new(PATH).read(&"fov")), 80.0),
		"a later choice is not migrated again")
	_remove()


func _test_fresh_file_keeps_the_new_default() -> void:
	var fresh := PlayerPreferences.new(PATH)
	fresh.write(&"fov", 90.0)
	_check(is_equal_approx(float(PlayerPreferences.new(PATH).read(&"fov")), 90.0),
		"a value written by a fresh install is not converted on the next launch")
	_remove()


func _test_migration_clamps_to_the_slider() -> void:
	_write_legacy({"fov": 100.0})
	var wide := float(PlayerPreferences.new(PATH).read(&"fov"))
	_check(wide <= PlayerPreferences.FOV_MAX and wide >= PlayerPreferences.FOV_MIN,
		"the converted value stays inside the slider (%.1f)" % wide)
	_remove()


func _remove() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
