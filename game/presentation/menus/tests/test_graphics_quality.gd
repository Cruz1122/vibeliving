extends SceneTree
## Headless proof that the four quality presets are real: the table is monotonic,
## `PlayerPreferences.apply_graphics` writes the viewport MSAA/render scale and the
## sun/moon directional shadows, and every knob survives save/reload.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_graphics_quality.gd

var _failures: int = 0
var _path: String


func _initialize() -> void:
	_path = "user://test_graphics_quality_%d.cfg" % Time.get_ticks_usec()
	_remove(_path)
	_test_defaults()
	_test_preset_table()
	_test_apply_preset()
	_test_persistence()
	_remove(_path)
	if _failures == 0:
		print("test_graphics_quality: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_defaults() -> void:
	var prefs := PlayerPreferences.new(_path)
	_check(prefs.read(&"quality_preset") == &"high", "the default preset is Alto")
	_check(prefs.read(&"msaa") == 2, "the default MSAA is 4x")
	_check(is_equal_approx(prefs.read(&"shadow_distance"), 80.0), "the default shadow distance is 80 m")
	_check(prefs.read(&"shadow_distance") > 40.0, "the default shadow distance beats the old 40 m cutoff")
	_check(prefs.read(&"shadow_quality") == 1, "the default shadow quality is medium")
	_check(is_equal_approx(prefs.read(&"render_scale"), 1.0), "the default render scale is 1.0")
	for key: StringName in [&"quality_preset", &"msaa", &"shadow_distance", &"shadow_quality", &"render_scale"]:
		_check(PlayerPreferences.DEFAULTS.has(key), "the preferences declare %s" % key)


func _test_preset_table() -> void:
	var previous_msaa := -1
	var previous_distance := 0.0
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		var values := PlayerPreferences.preset_values(preset)
		_check(values.size() == 4, "%s defines the four knobs" % preset)
		_check(values.has_all([&"msaa", &"shadow_distance", &"shadow_quality", &"render_scale"]), "%s has the full key set" % preset)
		_check(values[&"msaa"] > previous_msaa, "%s raises the MSAA level" % preset)
		_check(values[&"shadow_distance"] > previous_distance, "%s raises the shadow distance" % preset)
		_check(values[&"shadow_quality"] >= 0 and values[&"shadow_quality"] <= 2, "%s has a valid shadow quality" % preset)
		_check(values[&"render_scale"] >= 0.5 and values[&"render_scale"] <= 1.0, "%s has a sane render scale" % preset)
		previous_msaa = values[&"msaa"]
		previous_distance = values[&"shadow_distance"]
	_check(PlayerPreferences.preset_values(&"epic")[&"shadow_distance"] >= 80.0, "Épico keeps the long shadow distance")
	_check(PlayerPreferences.preset_values(&"low")[&"shadow_quality"] == 0 and PlayerPreferences.preset_values(&"epic")[&"shadow_quality"] == 2, "the shadow quality spans its range")
	var scales := {}
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		scales[PlayerPreferences.preset_values(preset)[&"render_scale"]] = true
	_check(scales.size() > 1, "the presets change the render scale too")
	_check(PlayerPreferences.preset_values(&"nope").is_empty(), "an unknown preset has no values")


func _test_apply_preset() -> void:
	var expected_modes: Array[int] = [
		DirectionalLight3D.SHADOW_ORTHOGONAL,
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
	]
	_check(PlayerPreferences.SHADOW_MODE_BY_QUALITY == expected_modes, "the shadow-mode table matches the engine enum")
	_check(DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS == 2, "the repo's engine numbers 4 splits as 2")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	root.add_child(viewport)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	root.add_child(sun)
	root.add_child(moon)
	var lights: Array[DirectionalLight3D] = [sun, moon]
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		var values := PlayerPreferences.preset_values(preset)
		PlayerPreferences.apply_graphics(viewport, lights, values[&"msaa"], values[&"shadow_distance"], values[&"shadow_quality"], values[&"render_scale"])
		var quality: int = values[&"shadow_quality"]
		_check(viewport.msaa_3d == values[&"msaa"], "%s applies the MSAA level" % preset)
		_check(is_equal_approx(viewport.scaling_3d_scale, values[&"render_scale"]), "%s applies the render scale" % preset)
		for light: DirectionalLight3D in lights:
			_check(is_equal_approx(light.directional_shadow_max_distance, values[&"shadow_distance"]), "%s applies the shadow distance to %s" % [preset, light.name])
			_check(light.directional_shadow_mode == expected_modes[quality], "%s applies the engine shadow mode" % preset)
			_check(is_equal_approx(light.shadow_blur, PlayerPreferences.SHADOW_BLUR_BY_QUALITY[quality]), "%s applies the shadow blur" % preset)
	_check(sun.directional_shadow_max_distance > 40.0 and moon.directional_shadow_max_distance > 40.0, "both sun and moon get the long distance")
	_check(sun.directional_shadow_mode in [0, 1, 2], "the last preset writes a valid shadow mode")
	viewport.free()
	sun.free()
	moon.free()


func _test_persistence() -> void:
	var prefs := PlayerPreferences.new(_path)
	_check(prefs.write_preset(&"epic"), "write_preset stores a known preset")
	var reloaded := PlayerPreferences.new(_path)
	_check(reloaded.read(&"quality_preset") == &"epic", "the preset id survives save/reload as the same type")
	var epic := PlayerPreferences.preset_values(&"epic")
	for key: StringName in epic:
		var stored: Variant = reloaded.read(key)
		var expected: Variant = epic[key]
		_check(stored == expected if typeof(expected) == TYPE_INT else is_equal_approx(stored, expected), "%s survives save/reload" % key)
	_check(not reloaded.write_preset(&"nope"), "write_preset rejects an unknown preset")
	_check(reloaded.read(&"quality_preset") == &"epic", "a rejected preset leaves the stored one untouched")
	reloaded.write(&"shadow_distance", 92.5)
	reloaded.write(&"quality_preset", PlayerPreferences.CUSTOM_PRESET)
	var custom := PlayerPreferences.new(_path)
	_check(custom.read(&"quality_preset") == PlayerPreferences.CUSTOM_PRESET, "the custom marker survives save/reload")
	_check(is_equal_approx(custom.read(&"shadow_distance"), 92.5), "a hand-tuned value survives even with a custom preset")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
