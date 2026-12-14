extends SceneTree
## Proves first-run quality recommendations and the compatibility rules for saved choices.
## Adapter data is injected as {type: int, vendor: String, name: String} so GL Compatibility
## can be tested even when the driver reports DEVICE_TYPE_OTHER.
## Run: godot --headless --path . -s res://game/presentation/menus/tests/test_quality_autodetect.gd

var _failures: int = 0


func _initialize() -> void:
	_test_recommendations()
	_test_first_run_and_missing_key()
	_test_discrete_first_run()
	_test_v1_settings_preserve_preset()
	_test_manual_preset_is_not_replaced()
	_test_automatic_pick_updates_when_adapter_changes()
	if _failures == 0:
		print("test_quality_autodetect: all checks passed")
	quit(0 if _failures == 0 else 1)


func _test_recommendations() -> void:
	var prefs := PlayerPreferences.new()
	var cases: Array[Dictionary] = [
		{
			"adapter": {"type": RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "vendor": "Intel", "name": "Intel UHD Graphics 630"},
			"expected": &"low",
			"label": "integrated adapter recommends the lowest-cost intended preset",
		},
		{
			"adapter": {"type": RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "vendor": "NVIDIA", "name": "NVIDIA GeForce GTX 1650"},
			"expected": &"high",
			"label": "discrete adapter recommends high",
		},
		{
			"adapter": {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "Intel", "name": "Mesa Intel(R) UHD Graphics (CML GT2)"},
			"expected": &"low",
			"label": "Mesa Intel under GL Compatibility is treated as integrated",
		},
		{
			"adapter": {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "Generic", "name": "Mesa iNtEl(R) UHD graphics (CML GT2)"},
			"expected": &"low",
			"label": "adapter-name matching is case-insensitive and uses substrings",
		},
		{
			"adapter": {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "NVIDIA", "name": "NVIDIA GeForce GTX 1650"},
			"expected": &"high",
			"label": "NVIDIA adapter reported as OTHER is treated as discrete",
		},
		{
			"adapter": {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "AMD", "name": "AMD Radeon 780M Graphics"},
			"expected": &"low",
			"label": "AMD APU graphics are treated as integrated",
		},
		{
			"adapter": {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "Unknown Vendor", "name": "Unknown Adapter"},
			"expected": &"medium",
			"label": "unrecognized adapter uses the medium fallback",
		},
	]
	if not prefs.has_method(&"recommended_preset"):
		_check(false, "PlayerPreferences exposes recommended_preset(adapter)")
		return
	for test_case: Dictionary in cases:
		var actual := StringName(prefs.call(&"recommended_preset", test_case["adapter"]))
		_check(actual == test_case["expected"], test_case["label"])


func _test_first_run_and_missing_key() -> void:
	var path := _test_path("first_run")
	var config := ConfigFile.new()
	config.set_value("options", "master", 0.65)
	_check(config.save(path) == OK, "an existing settings file without a preset can be written")
	var prefs := PlayerPreferences.new(path)
	_check(prefs.has_method(&"has_key"), "PlayerPreferences exposes has_key(key)")
	if not prefs.has_method(&"has_key") or not prefs.has_method(&"resolve_quality_preset"):
		_check(false, "PlayerPreferences resolves a missing preset from an injected adapter")
		_remove(path)
		return
	_check(not prefs.call(&"has_key", &"quality_preset"), "an existing file with no preset key remains a first-run choice")
	var adapter := {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "Intel", "name": "Mesa Intel(R) UHD Graphics (CML GT2)"}
	var selected := StringName(prefs.call(&"resolve_quality_preset", adapter))
	_check(selected == &"low", "first-run integrated adapter selects the iGPU preset")
	_check(prefs.read(&"quality_preset") == &"low", "first-run preset is persisted")
	_check(bool(prefs.read(&"quality_auto")), "first-run selection is marked automatic")
	_check(String(prefs.read(&"quality_adapter")) == adapter["name"], "first-run selection stores the detected adapter name")
	_check(is_equal_approx(float(prefs.read(&"master")), 0.65), "first-run selection preserves other saved settings")
	_remove(path)


func _test_v1_settings_preserve_preset() -> void:
	var path := _test_path("v1_settings")
	var config := ConfigFile.new()
	config.set_value("options", "quality_preset", &"high")
	config.set_value("options", "msaa", 2)
	config.set_value("options", "shadow_distance", 80.0)
	config.set_value("options", "shadow_quality", 1)
	config.set_value("options", "render_scale", 1.0)
	_check(config.save(path) == OK, "a v1.0 settings file can be written")
	var prefs := PlayerPreferences.new(path)
	if not prefs.has_method(&"resolve_quality_preset"):
		_check(false, "v1.0 settings preserve their saved preset")
		_remove(path)
		return
	var adapter := {"type": RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "vendor": "Intel", "name": "Intel UHD Graphics 630"}
	var selected := StringName(prefs.call(&"resolve_quality_preset", adapter))
	_check(selected == &"high", "a v1.0 saved preset is kept without adapter detection")
	_check(not bool(prefs.read(&"quality_auto")), "a legacy preset defaults to a manual choice")
	_check(String(prefs.read(&"quality_adapter")).is_empty(), "legacy settings do not invent a detected adapter")
	_check(bool(prefs.read(&"shadows_enabled")), "legacy settings default new shadow options to enabled")
	_remove(path)


func _test_discrete_first_run() -> void:
	var path := _test_path("discrete_first_run")
	var prefs := PlayerPreferences.new(path)
	if not prefs.has_method(&"resolve_quality_preset"):
		_check(false, "first-run discrete adapter selects and persists high")
		return
	var adapter := {"type": RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "vendor": "NVIDIA", "name": "NVIDIA GeForce GTX 1650"}
	var selected := StringName(prefs.call(&"resolve_quality_preset", adapter))
	var reloaded := PlayerPreferences.new(path)
	_check(selected == &"high", "first-run discrete adapter selects high")
	_check(reloaded.read(&"quality_preset") == &"high", "first-run discrete preset is persisted")
	_check(String(reloaded.read(&"quality_adapter")) == adapter["name"], "first-run discrete adapter name is persisted")
	_remove(path)


func _test_manual_preset_is_not_replaced() -> void:
	var path := _test_path("manual_choice")
	var prefs := PlayerPreferences.new(path)
	if not prefs.has_method(&"resolve_quality_preset"):
		_check(false, "a manual preset is not replaced")
		return
	var integrated := {"type": RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "vendor": "Intel", "name": "Intel UHD Graphics 630"}
	var discrete := {"type": RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "vendor": "NVIDIA", "name": "NVIDIA GeForce GTX 1650"}
	prefs.call(&"resolve_quality_preset", integrated)
	_check(prefs.write_preset(&"medium"), "a manual preset can be selected")
	var selected := StringName(prefs.call(&"resolve_quality_preset", discrete))
	_check(selected == &"medium", "manual preset stays selected after changing adapters")
	_check(not bool(prefs.read(&"quality_auto")), "manual preset disables future auto-detection")
	_remove(path)


func _test_automatic_pick_updates_when_adapter_changes() -> void:
	var path := _test_path("adapter_change")
	var prefs := PlayerPreferences.new(path)
	if not prefs.has_method(&"resolve_quality_preset"):
		_check(false, "automatic preset follows an adapter change")
		return
	var integrated := {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "Intel", "name": "Mesa Intel(R) UHD Graphics (CML GT2)"}
	var discrete := {"type": RenderingDevice.DEVICE_TYPE_OTHER, "vendor": "NVIDIA", "name": "NVIDIA GeForce GTX 1650"}
	_check(StringName(prefs.call(&"resolve_quality_preset", integrated)) == &"low", "initial integrated adapter selects low")
	var reloaded := PlayerPreferences.new(path)
	_check(StringName(reloaded.call(&"resolve_quality_preset", discrete)) == &"high", "automatic choice is recalculated for a changed adapter")
	_check(String(reloaded.read(&"quality_adapter")) == discrete["name"], "changed adapter name replaces the stored adapter")
	_check(bool(reloaded.read(&"quality_auto")), "adapter change keeps the choice automatic")
	_remove(path)


func _test_path(label: String) -> String:
	return "user://test_quality_autodetect_%s_%d.cfg" % [label, Time.get_ticks_usec()]


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)
