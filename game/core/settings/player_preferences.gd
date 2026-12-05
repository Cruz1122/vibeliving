class_name PlayerPreferences
extends RefCounted

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "options"
const DEFAULTS := {
	&"master": 0.8, &"music": 0.8, &"sfx": 0.8, &"crews": 0.8,
	&"sensitivity": 1.0, &"fov": 75.0, &"ui_scale": 1.0,
	&"subtitles": true, &"reduce_motion": false,
	&"invert_y": false, &"fullscreen": false, &"vsync": true,
}

var _path: String
var _config := ConfigFile.new()


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	if FileAccess.file_exists(path):
		var error := _config.load(path)
		if error != OK:
			push_warning("Could not load preferences at %s: %s" % [path, error_string(error)])


func read(key: StringName) -> Variant:
	var fallback: Variant = DEFAULTS[key]
	var value: Variant = _config.get_value(SECTION, key, fallback)
	return value if typeof(value) == typeof(fallback) else fallback


func write(key: StringName, value: Variant) -> void:
	_config.set_value(SECTION, key, value)
	var error := _config.save(_path)
	if error != OK:
		push_warning("Could not save preferences at %s: %s" % [_path, error_string(error)])
