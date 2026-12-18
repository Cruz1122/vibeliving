extends SceneTree
## Headless proof that the four quality presets are real: the table is monotonic,
## `PlayerPreferences.apply_graphics` writes the viewport MSAA/render scale and the
## sun/moon directional shadows, and every knob survives save/reload.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_graphics_quality.gd

class CountingPreferences extends PlayerPreferences:
	var save_count: int = 0

	func _save() -> Error:
		save_count += 1
		return super()

var _failures: int = 0
var _path: String


func _initialize() -> void:
	_path = "user://test_graphics_quality_%d.cfg" % Time.get_ticks_usec()
	_remove(_path)
	_test_defaults()
	_test_preset_table()
	_test_apply_preset()
	_test_apply_individual_settings()
	_test_persistence()
	_test_graphics_option_persistence()
	_remove(_path)
	if _failures == 0:
		print("test_graphics_quality: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_defaults() -> void:
	var prefs := PlayerPreferences.new(_path)
	_check(prefs.read(&"quality_preset") == &"medium", "the default preset is Medio")
	_check(prefs.read(&"msaa") == 1, "the default MSAA is 2x")
	_check(is_equal_approx(prefs.read(&"shadow_distance"), 60.0), "the default shadow distance is 60 m")
	_check(prefs.read(&"shadow_distance") > 40.0, "the default shadow distance stays above 40 m")
	_check(prefs.read(&"shadow_quality") == 1, "the default shadow quality is medium")
	_check(is_equal_approx(prefs.read(&"render_scale"), 0.92), "the default render scale is 0.92")
	_check(prefs.read(&"shadows_enabled"), "shadows are enabled by default")
	var default_quality := PlayerPreferences.preset_values(prefs.read(&"quality_preset"))
	for key: StringName in default_quality:
		_check(PlayerPreferences.DEFAULTS[key] == default_quality[key], "the defaults match the %s preset row" % key)
	for key: StringName in [&"quality_preset", &"msaa", &"shadow_distance", &"shadow_quality", &"render_scale", &"shadows_enabled", &"quality_auto", &"quality_adapter"]:
		_check(PlayerPreferences.DEFAULTS.has(key), "the preferences declare %s" % key)


func _test_preset_table() -> void:
	var previous_msaa := -1
	var previous_distance := 0.0
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		var values := PlayerPreferences.preset_values(preset)
		_check(values.size() == 5, "%s defines the graphics knobs" % preset)
		_check(values.has_all([&"msaa", &"shadow_distance", &"shadow_quality", &"render_scale", &"shadows_enabled"]), "%s has the full key set" % preset)
		_check(values[&"msaa"] > previous_msaa, "%s raises the MSAA level" % preset)
		_check(values[&"shadow_distance"] > previous_distance, "%s raises the shadow distance" % preset)
		_check(values[&"shadow_quality"] >= 0 and values[&"shadow_quality"] <= 2, "%s has a valid shadow quality" % preset)
		_check(values[&"render_scale"] >= 0.5 and values[&"render_scale"] <= 1.0, "%s has a sane render scale" % preset)
		_check(typeof(values[&"shadows_enabled"]) == TYPE_BOOL, "%s declares whether shadows are enabled" % preset)
		previous_msaa = values[&"msaa"]
		previous_distance = values[&"shadow_distance"]
	_check(PlayerPreferences.preset_values(&"epic")[&"shadow_distance"] >= 80.0, "Épico keeps the long shadow distance")
	_check(PlayerPreferences.preset_values(&"low")[&"shadow_quality"] == 0 and PlayerPreferences.preset_values(&"epic")[&"shadow_quality"] == 2, "the shadow quality spans its range")
	var scales := {}
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		scales[PlayerPreferences.preset_values(preset)[&"render_scale"]] = true
	_check(scales.size() > 1, "the presets change the render scale too")
	var integrated := PlayerPreferences.preset_values(&"low")
	_check(integrated[&"msaa"] == 0 and not integrated[&"shadows_enabled"], "the integrated preset disables MSAA and shadows")
	_check(is_equal_approx(integrated[&"render_scale"], 0.67), "the integrated preset renders at 0.67 scale")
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
		PlayerPreferences.apply_graphics(viewport, lights, values[&"msaa"], values[&"shadow_distance"], values[&"shadow_quality"], values[&"render_scale"], values[&"shadows_enabled"])
		var quality: int = values[&"shadow_quality"]
		_check(viewport.msaa_3d == values[&"msaa"], "%s applies the MSAA level" % preset)
		_check(is_equal_approx(viewport.scaling_3d_scale, values[&"render_scale"]), "%s applies the render scale" % preset)
		for light: DirectionalLight3D in lights:
			_check(light.shadow_enabled == values[&"shadows_enabled"], "%s applies shadow enablement to %s" % [preset, light.name])
			_check(is_equal_approx(light.directional_shadow_max_distance, values[&"shadow_distance"]), "%s applies the shadow distance to %s" % [preset, light.name])
			_check(light.directional_shadow_mode == expected_modes[quality], "%s applies the engine shadow mode" % preset)
			_check(is_equal_approx(light.shadow_blur, PlayerPreferences.SHADOW_BLUR_BY_QUALITY[quality]), "%s applies the shadow blur" % preset)
	_check(sun.directional_shadow_max_distance > 40.0 and moon.directional_shadow_max_distance > 40.0, "both sun and moon get the long distance")
	_check(sun.directional_shadow_mode in [0, 1, 2], "the last preset writes a valid shadow mode")
	viewport.free()
	sun.free()
	moon.free()


func _test_apply_individual_settings() -> void:
	var viewport := SubViewport.new()
	viewport.msaa_3d = 2
	viewport.scaling_3d_scale = 0.9
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	sun.directional_shadow_max_distance = 72.0
	var lights: Array[DirectionalLight3D] = [sun]
	var quality_applied := PlayerPreferences.apply_graphics_setting(viewport, lights, &"shadow_quality", 1)
	_check(quality_applied, "a shadow-quality change is accepted")
	_check(sun.shadow_enabled, "raising shadow quality re-enables the directional shadow")
	_check(is_equal_approx(sun.directional_shadow_max_distance, 72.0), "a shadow-quality change preserves shadow distance")
	_check(viewport.msaa_3d == 2 and is_equal_approx(viewport.scaling_3d_scale, 0.9), "a shadow-quality change preserves viewport settings")
	var scale_applied := PlayerPreferences.apply_graphics_setting(viewport, lights, &"render_scale", 0.75)
	_check(scale_applied and is_equal_approx(viewport.scaling_3d_scale, 0.75), "a render-scale change updates the viewport scale")
	_check(viewport.msaa_3d == 2 and sun.shadow_enabled and is_equal_approx(sun.directional_shadow_max_distance, 72.0), "a render-scale change preserves unrelated graphics settings")
	_check(not PlayerPreferences.apply_graphics_setting(viewport, lights, &"unknown", 1), "an unknown graphics setting is rejected")
	viewport.free()
	sun.free()


func _test_persistence() -> void:
	var counted_path := _path + "_counted"
	var counted := CountingPreferences.new(counted_path)
	_check(counted.write_preset(&"epic"), "write_preset accepts a known preset")
	_check(counted.save_count == 1, "write_preset saves all preset knobs once")
	_remove(counted_path)
	var prefs := PlayerPreferences.new(_path)
	_check(prefs.write_preset(&"epic"), "write_preset stores a known preset")
	var reloaded := PlayerPreferences.new(_path)
	_check(reloaded.read(&"quality_preset") == &"epic", "the preset id survives save/reload as the same type")
	_check(not reloaded.read(&"quality_auto"), "a manually selected preset disables auto-detection")
	var epic := PlayerPreferences.preset_values(&"epic")
	for key: StringName in epic:
		var stored: Variant = reloaded.read(key)
		var expected: Variant = epic[key]
		var matches: bool = is_equal_approx(float(stored), float(expected)) if typeof(expected) == TYPE_FLOAT else stored == expected
		_check(matches, "%s survives save/reload" % key)
	_check(not reloaded.write_preset(&"nope"), "write_preset rejects an unknown preset")
	_check(reloaded.read(&"quality_preset") == &"epic", "a rejected preset leaves the stored one untouched")
	reloaded.write(&"shadow_distance", 92.5)
	reloaded.write(&"quality_preset", PlayerPreferences.CUSTOM_PRESET)
	var custom := PlayerPreferences.new(_path)
	_check(custom.read(&"quality_preset") == PlayerPreferences.CUSTOM_PRESET, "the custom marker survives save/reload")
	_check(is_equal_approx(custom.read(&"shadow_distance"), 92.5), "a hand-tuned value survives even with a custom preset")
	var low := PlayerPreferences.new(_path)
	_check(low.write_preset(&"low"), "the integrated preset can be selected before tuning shadows")
	_check(not low.read(&"shadows_enabled"), "the low preset turns shadows off")
	low.write(&"shadow_quality", 1)
	var raised_shadows := PlayerPreferences.new(_path)
	_check(raised_shadows.read(&"shadows_enabled"), "raising shadow quality by hand turns shadows back on")


func _test_graphics_option_persistence() -> void:
	var path := _path + "_options"
	_remove(path)
	var prefs := CountingPreferences.new(path)
	_check(prefs.write_preset(&"medium"), "a preset can be set before customizing graphics options")
	prefs.save_count = 0
	_check(prefs.set_graphics_value(&"render_scale", 0.75), "render scale accepts a custom value")
	_check(prefs.set_graphics_value(&"shadows_enabled", false), "shadow enablement accepts a custom value")
	_check(prefs.set_graphics_value(&"fps_cap", 60), "FPS cap accepts a custom value")
	_check(prefs.set_graphics_value(&"window_size", Vector2i(1600, 900)), "window size accepts a custom value")
	_check(prefs.read(&"quality_preset") == PlayerPreferences.CUSTOM_PRESET, "a manual graphics option marks the preset custom")
	_check(prefs.save_count == 0, "custom graphics options wait for a commit before saving")
	_check(prefs.flush(), "the graphics commit saves pending options")
	_check(prefs.save_count == 1, "one graphics commit writes settings.cfg once")
	var reloaded := PlayerPreferences.new(path)
	_check(is_equal_approx(float(reloaded.read(&"render_scale")), 0.75), "render scale survives save/reload")
	_check(not reloaded.read(&"shadows_enabled"), "shadow enablement survives save/reload")
	_check(reloaded.read(&"fps_cap") == 60, "FPS cap survives save/reload")
	_check(reloaded.read(&"window_size") == Vector2i(1600, 900), "window size survives save/reload")
	_check(reloaded.read(&"quality_preset") == PlayerPreferences.CUSTOM_PRESET, "the custom preset survives save/reload")
	_remove(path)


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
