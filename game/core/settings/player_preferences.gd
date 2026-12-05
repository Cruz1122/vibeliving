class_name PlayerPreferences
extends RefCounted
## Values of the options screen, stored in `user://settings.cfg` by key.
##
## Besides the plain values this owns the graphics-quality table: the four named
## presets and the helper that applies a profile to the renderer (viewport MSAA and
## render scale) and to the shadow-casting directional lights. The menu only emits
## intents; `session_flow.gd` writes the key and calls `apply_graphics`.

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "options"
const DEFAULTS := {
	&"master": 0.8, &"music": 0.8, &"sfx": 0.8, &"crews": 0.8,
	&"sensitivity": 1.0, &"fov": 75.0, &"ui_scale": 1.0,
	&"subtitles": true, &"reduce_motion": false,
	&"invert_y": false, &"fullscreen": false, &"vsync": true,
	&"quality_preset": &"high", &"msaa": 2, &"shadow_distance": 80.0,
	&"shadow_quality": 1, &"render_scale": 1.0,
}

## Quality presets, from cheapest to heaviest. `msaa` is the Viewport.MSAA level
## (0 off, 1 2x, 2 4x, 3 8x), `shadow_quality` indexes SHADOW_MODE_BY_QUALITY and
## SHADOW_BLUR_BY_QUALITY, and `render_scale` is Viewport.scaling_3d_scale.
const QUALITY_PRESETS: Dictionary[StringName, Dictionary] = {
	&"low": {&"msaa": 0, &"shadow_distance": 40.0, &"shadow_quality": 0, &"render_scale": 0.85},
	&"medium": {&"msaa": 1, &"shadow_distance": 60.0, &"shadow_quality": 1, &"render_scale": 0.92},
	&"high": {&"msaa": 2, &"shadow_distance": 80.0, &"shadow_quality": 1, &"render_scale": 1.0},
	&"epic": {&"msaa": 3, &"shadow_distance": 100.0, &"shadow_quality": 2, &"render_scale": 1.0},
}
const PRESET_ORDER: Array[StringName] = [&"low", &"medium", &"high", &"epic"]
## A preset no longer describes the individual knobs after the player moves one.
const CUSTOM_PRESET: StringName = &"custom"
## Shadow modes for quality 0/1/2: no splits, two splits, four splits.
const SHADOW_MODE_BY_QUALITY: Array[int] = [
	DirectionalLight3D.SHADOW_ORTHOGONAL,
	DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
	DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
]
const SHADOW_BLUR_BY_QUALITY: Array[float] = [0.0, 0.8, 1.5]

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
	# ConfigFile stores a StringName as a String; keep the declared type so a reloaded
	# preset still compares equal to &"high" and friends.
	if typeof(fallback) == TYPE_STRING_NAME and typeof(value) == TYPE_STRING:
		return StringName(value)
	return value if typeof(value) == typeof(fallback) else fallback


func write(key: StringName, value: Variant) -> void:
	_config.set_value(SECTION, key, value)
	var error := _config.save(_path)
	if error != OK:
		push_warning("Could not save preferences at %s: %s" % [_path, error_string(error)])


## Values of [param preset], or an empty Dictionary for an unknown/custom preset.
static func preset_values(preset: StringName) -> Dictionary:
	return (QUALITY_PRESETS[preset] as Dictionary).duplicate() if QUALITY_PRESETS.has(preset) else {}


## Stores [param preset] and every knob it sets. False (and no write) when unknown.
func write_preset(preset: StringName) -> bool:
	var values := preset_values(preset)
	if values.is_empty():
		return false
	write(&"quality_preset", preset)
	for key: StringName in values:
		write(key, values[key])
	return true


## Applies a graphics profile. [param viewport] is the 3D viewport of the game
## (MSAA and render scale); [param lights] are the shadow-casting sun and moon.
static func apply_graphics(viewport: Viewport, lights: Array[DirectionalLight3D], msaa: int, shadow_distance: float, shadow_quality: int, render_scale: float) -> void:
	if viewport != null:
		viewport.msaa_3d = clampi(msaa, Viewport.MSAA_DISABLED, Viewport.MSAA_8X)
		viewport.scaling_3d_scale = clampf(render_scale, 0.5, 2.0)
	var quality := clampi(shadow_quality, 0, SHADOW_MODE_BY_QUALITY.size() - 1)
	for light: DirectionalLight3D in lights:
		if not is_instance_valid(light):
			continue
		light.directional_shadow_max_distance = clampf(shadow_distance, 10.0, 200.0)
		light.directional_shadow_mode = SHADOW_MODE_BY_QUALITY[quality]
		light.shadow_blur = SHADOW_BLUR_BY_QUALITY[quality]
