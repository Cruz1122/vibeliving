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
## The FOV slider is horizontal degrees (the player camera keeps the width).
const FOV_MIN: float = 70.0
const FOV_MAX: float = 110.0
const DEFAULT_FOV: float = 90.0
## 1.0 stored the vertical FOV of a 16:9 view; this is the aspect used to convert it once.
const LEGACY_FOV_ASPECT: float = 16.0 / 9.0
const PAD_SENSITIVITY_MIN: float = 0.25
const PAD_SENSITIVITY_MAX: float = 3.0
const DEFAULTS := {
	&"master": 0.8, &"music": 0.8, &"sfx": 0.8, &"crews": 0.8, &"ambience": 0.8,
	&"sensitivity": 1.0, &"fov": DEFAULT_FOV, &"ui_scale": 1.0,
	&"pad_sensitivity": 1.0, &"hold_toggle": false,
	&"subtitles": true, &"reduce_motion": false, &"bar_values": false, &"objective_markers": true,
	&"invert_y": false, &"fullscreen": false, &"vsync": true,
	&"quality_preset": &"medium", &"msaa": 1, &"shadow_distance": 60.0,
	&"shadow_quality": 1, &"render_scale": 0.92, &"shadows_enabled": true,
	&"quality_auto": false, &"quality_adapter": "",
	&"fps_cap": 0, &"window_size": Vector2i(1920, 1080),
	# Absent in v1.0 settings files: the first launch after the update shows the card once.
	&"content_warning_acknowledged": false,
}
## HUD scale range. The floor keeps quick-slot names and the notices readable.
const UI_SCALE_MIN: float = 0.8
const UI_SCALE_MAX: float = 1.25
const FPS_CAP_OPTIONS: Array[int] = [30, 60, 120, 0]
const WINDOW_SIZE_OPTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
]
const GRAPHICS_OPTION_KEYS: Array[StringName] = [
	&"msaa", &"shadow_distance", &"shadow_quality", &"render_scale", &"shadows_enabled",
	&"fps_cap", &"window_size",
]

## Quality presets, from cheapest to heaviest. `msaa` is the Viewport.MSAA level
## (0 off, 1 2x, 2 4x, 3 8x), `shadow_quality` indexes SHADOW_MODE_BY_QUALITY and
## SHADOW_BLUR_BY_QUALITY, and `render_scale` is Viewport.scaling_3d_scale.
const QUALITY_PRESETS: Dictionary[StringName, Dictionary] = {
	&"low": {&"msaa": 0, &"shadow_distance": 40.0, &"shadow_quality": 0, &"render_scale": 0.67, &"shadows_enabled": false},
	&"medium": {&"msaa": 1, &"shadow_distance": 60.0, &"shadow_quality": 1, &"render_scale": 0.92, &"shadows_enabled": true},
	&"high": {&"msaa": 2, &"shadow_distance": 80.0, &"shadow_quality": 1, &"render_scale": 1.0, &"shadows_enabled": true},
	&"epic": {&"msaa": 3, &"shadow_distance": 100.0, &"shadow_quality": 2, &"render_scale": 1.0, &"shadows_enabled": true},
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
## Directional and positional shadow atlas sizes (px) for quality 0/1/2.
const DIRECTIONAL_SHADOW_SIZE_BY_QUALITY: Array[int] = [1024, 2048, 4096]
const POSITIONAL_SHADOW_ATLAS_SIZE_BY_QUALITY: Array[int] = [1024, 2048, 2048]
## SceneTree group for world nodes (such as MeadowForest) that adjust shadow
## casters when the active preset or shadow distance changes.
const SHADOW_DISTANCE_RECEIVER_GROUP: StringName = &"shadow_distance_receiver"

var _path: String
var _config := ConfigFile.new()
var _dirty: bool = false


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	if FileAccess.file_exists(path):
		var error := _config.load(path)
		if error != OK:
			push_warning("Could not load preferences at %s: %s" % [path, error_string(error)])
	_migrate_vertical_fov()


func read(key: StringName) -> Variant:
	var fallback: Variant = DEFAULTS[key]
	var value: Variant = _config.get_value(SECTION, key, fallback)
	# ConfigFile stores a StringName as a String; keep the declared type so a reloaded
	# preset still compares equal to &"high" and friends.
	if typeof(fallback) == TYPE_STRING_NAME and typeof(value) == TYPE_STRING:
		return StringName(value)
	if typeof(value) != typeof(fallback):
		return fallback
	if key == &"fps_cap" and not FPS_CAP_OPTIONS.has(int(value)):
		return fallback
	if key == &"window_size" and not WINDOW_SIZE_OPTIONS.has(value):
		return fallback
	if key == &"render_scale":
		return clampf(float(value), 0.5, 1.0)
	if key == &"fov":
		return clampf(float(value), FOV_MIN, FOV_MAX)
	if key == &"pad_sensitivity":
		return clampf(float(value), PAD_SENSITIVITY_MIN, PAD_SENSITIVITY_MAX)
	if key == &"ui_scale":
		# A v1.0.0 save may hold the old 0.6 floor.
		return clampf(float(value), UI_SCALE_MIN, UI_SCALE_MAX)
	return value


## Horizontal degrees that give the same view as [param vertical] degrees on a 16:9
## screen, rounded to the slider step and kept inside the slider.
static func vertical_to_horizontal_fov(vertical: float) -> float:
	var half := tan(deg_to_rad(clampf(vertical, 1.0, 179.0)) * 0.5)
	var horizontal := rad_to_deg(2.0 * atan(half * LEGACY_FOV_ASPECT))
	return clampf(roundf(horizontal), FOV_MIN, FOV_MAX)


## Whether [param key] exists in the loaded settings file, independent of its fallback.
func has_key(key: StringName) -> bool:
	return _config.has_section_key(SECTION, key)


func write(key: StringName, value: Variant) -> void:
	set_value(key, value)
	flush()


## Updates the in-memory setting. Call [method flush] after the interaction commits.
func set_value(key: StringName, value: Variant) -> void:
	_config.set_value(SECTION, key, value)
	_dirty = true
	if key == &"quality_preset":
		_config.set_value(SECTION, &"quality_auto", false)
		_config.set_value(SECTION, &"quality_adapter", "")
	elif key == &"shadow_quality" and int(value) > 0:
		_config.set_value(SECTION, &"shadows_enabled", true)


## Updates a graphics option and clears the preset label without writing to disk.
func set_graphics_value(key: StringName, value: Variant) -> bool:
	if not GRAPHICS_OPTION_KEYS.has(key):
		return false
	set_value(key, value)
	set_value(&"quality_preset", CUSTOM_PRESET)
	return true


## Writes all pending settings once. Returns false when nothing is dirty or saving fails.
func flush() -> bool:
	if not _dirty:
		return false
	if _save() != OK:
		return false
	_dirty = false
	return true


## Values of [param preset], or an empty Dictionary for an unknown/custom preset.
static func preset_values(preset: StringName) -> Dictionary:
	return (QUALITY_PRESETS[preset] as Dictionary).duplicate() if QUALITY_PRESETS.has(preset) else {}


## Adapter data is injected as {type: int, vendor: String, name: String}; drivers using
## GL Compatibility may return DEVICE_TYPE_OTHER, so vendor/name rules remain necessary.
func recommended_preset(adapter: Dictionary) -> StringName:
	var adapter_type := int(adapter.get("type", RenderingDevice.DEVICE_TYPE_OTHER))
	if adapter_type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return &"low"
	if adapter_type == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return &"high"

	var vendor := String(adapter.get("vendor", "")).to_lower()
	var name := String(adapter.get("name", "")).to_lower()
	if (vendor.contains("intel") or name.contains("intel")) and name.contains("arc"):
		return &"high"
	if vendor.contains("nvidia") or name.contains("geforce") or name.contains("nvidia"):
		return &"high"
	if vendor.contains("intel") or name.contains("mesa intel") or name.contains("uhd graphics") or name.contains("iris"):
		return &"low"
	if _is_amd_apu_name(name):
		return &"low"
	if (vendor.contains("amd") or vendor.contains("advanced micro devices")) \
			and (name.contains("radeon rx") or name.contains("radeon pro")):
		return &"high"
	return &"medium"


## Keeps saved or manual choices. An automatic choice is refreshed only after the
## adapter name changes; a missing preset is the only first-run case.
func resolve_quality_preset(adapter: Dictionary) -> StringName:
	var adapter_name := String(adapter.get("name", "")).strip_edges()
	if has_key(&"quality_preset"):
		var is_automatic := bool(read(&"quality_auto"))
		var previous_adapter := String(read(&"quality_adapter"))
		if not is_automatic or previous_adapter == adapter_name:
			return StringName(read(&"quality_preset"))
	var preset := recommended_preset(adapter)
	var values := preset_values(preset)
	values[&"quality_preset"] = preset
	values[&"quality_auto"] = true
	values[&"quality_adapter"] = adapter_name
	_write_values(values)
	return preset


## Stores [param preset] and every knob it sets. False (and no write) when unknown.
func write_preset(preset: StringName) -> bool:
	var values := preset_values(preset)
	if values.is_empty():
		return false
	values[&"quality_preset"] = preset
	values[&"quality_auto"] = false
	values[&"quality_adapter"] = ""
	_write_values(values)
	return true


static func directional_shadow_size_for_quality(shadow_quality: int) -> int:
	var quality := clampi(shadow_quality, 0, DIRECTIONAL_SHADOW_SIZE_BY_QUALITY.size() - 1)
	return DIRECTIONAL_SHADOW_SIZE_BY_QUALITY[quality]


static func positional_shadow_atlas_size_for_quality(shadow_quality: int) -> int:
	var quality := clampi(shadow_quality, 0, POSITIONAL_SHADOW_ATLAS_SIZE_BY_QUALITY.size() - 1)
	return POSITIONAL_SHADOW_ATLAS_SIZE_BY_QUALITY[quality]


static func _apply_shadow_atlas_sizes(viewport: Viewport, quality: int) -> void:
	RenderingServer.directional_shadow_atlas_set_size(DIRECTIONAL_SHADOW_SIZE_BY_QUALITY[quality], true)
	if viewport != null:
		viewport.positional_shadow_atlas_size = POSITIONAL_SHADOW_ATLAS_SIZE_BY_QUALITY[quality]


## Applies the effective directional shadow cutoff to world shadow receivers
## (such as MeadowForest). When shadows are disabled, the cutoff drops to 0.
static func apply_shadow_distance(receivers: Array[Node], shadow_distance: float, shadows_enabled: bool = true) -> void:
	var cutoff := clampf(shadow_distance, 10.0, 200.0) if shadows_enabled else 0.0
	for receiver: Node in receivers:
		if is_instance_valid(receiver) and receiver.has_method(&"apply_shadow_distance"):
			receiver.call(&"apply_shadow_distance", cutoff)


## Applies a graphics profile. [param viewport] is the 3D viewport of the game
## (MSAA and render scale); [param lights] are the shadow-casting sun and moon;
## [param shadow_receivers] are world nodes that gate shadow casters by distance.
static func apply_graphics(
	viewport: Viewport,
	lights: Array[DirectionalLight3D],
	msaa: int,
	shadow_distance: float,
	shadow_quality: int,
	render_scale: float,
	shadows_enabled: bool = true,
	shadow_receivers: Array[Node] = [],
) -> void:
	if viewport != null:
		viewport.msaa_3d = clampi(msaa, Viewport.MSAA_DISABLED, Viewport.MSAA_8X)
		viewport.scaling_3d_scale = clampf(render_scale, 0.5, 1.0)
	var quality := clampi(shadow_quality, 0, SHADOW_MODE_BY_QUALITY.size() - 1)
	_apply_shadow_atlas_sizes(viewport, quality)
	var clamped_distance := clampf(shadow_distance, 10.0, 200.0)
	for light: DirectionalLight3D in lights:
		if not is_instance_valid(light):
			continue
		light.shadow_enabled = shadows_enabled
		light.directional_shadow_max_distance = clamped_distance
		light.directional_shadow_mode = SHADOW_MODE_BY_QUALITY[quality]
		light.shadow_blur = SHADOW_BLUR_BY_QUALITY[quality]
	apply_shadow_distance(shadow_receivers, clamped_distance, shadows_enabled)


## Applies one graphics preference to the supplied runtime objects only.
static func apply_graphics_setting(
	viewport: Viewport,
	lights: Array[DirectionalLight3D],
	key: StringName,
	value: Variant,
	shadow_receivers: Array[Node] = [],
) -> bool:
	match key:
		&"fps_cap":
			var fps_cap := int(value)
			Engine.max_fps = fps_cap if FPS_CAP_OPTIONS.has(fps_cap) else 0
		&"msaa":
			if viewport != null:
				viewport.msaa_3d = clampi(int(value), Viewport.MSAA_DISABLED, Viewport.MSAA_8X)
		&"render_scale":
			if viewport != null:
				viewport.scaling_3d_scale = clampf(float(value), 0.5, 1.0)
		&"shadow_distance":
			var clamped_distance := clampf(float(value), 10.0, 200.0)
			for light: DirectionalLight3D in lights:
				if is_instance_valid(light):
					light.directional_shadow_max_distance = clamped_distance
			apply_shadow_distance(shadow_receivers, clamped_distance, _lights_shadows_enabled(lights))
		&"shadow_quality":
			var quality := clampi(int(value), 0, SHADOW_MODE_BY_QUALITY.size() - 1)
			_apply_shadow_atlas_sizes(viewport, quality)
			for light: DirectionalLight3D in lights:
				if is_instance_valid(light):
					if quality > 0:
						light.shadow_enabled = true
					light.directional_shadow_mode = SHADOW_MODE_BY_QUALITY[quality]
					light.shadow_blur = SHADOW_BLUR_BY_QUALITY[quality]
			if quality > 0 and not shadow_receivers.is_empty():
				apply_shadow_distance(shadow_receivers, _lights_shadow_distance(lights), true)
		&"shadows_enabled":
			var enabled := bool(value)
			for light: DirectionalLight3D in lights:
				if is_instance_valid(light):
					light.shadow_enabled = enabled
			if not shadow_receivers.is_empty():
				apply_shadow_distance(shadow_receivers, _lights_shadow_distance(lights), enabled)
		_:
			return false
	return true


static func _lights_shadows_enabled(lights: Array[DirectionalLight3D]) -> bool:
	var found_valid := false
	for light: DirectionalLight3D in lights:
		if not is_instance_valid(light):
			continue
		found_valid = true
		if light.shadow_enabled:
			return true
	return not found_valid


static func _lights_shadow_distance(lights: Array[DirectionalLight3D]) -> float:
	for light: DirectionalLight3D in lights:
		if is_instance_valid(light):
			return light.directional_shadow_max_distance
	return float(DEFAULTS[&"shadow_distance"])


## A 1.0 file stored the vertical FOV; the slider now reads horizontal degrees. The
## marker key makes the conversion run once, so a later choice is never converted.
func _migrate_vertical_fov() -> void:
	if has_key(&"fov_horizontal"):
		return
	var has_fov := has_key(&"fov")
	var stored: Variant = _config.get_value(SECTION, &"fov") if has_fov else 0.0
	_config.set_value(SECTION, &"fov_horizontal", true)
	if not has_fov or (typeof(stored) != TYPE_FLOAT and typeof(stored) != TYPE_INT):
		return
	_config.set_value(SECTION, &"fov", vertical_to_horizontal_fov(float(stored)))
	_dirty = true
	flush()


func _is_amd_apu_name(name: String) -> bool:
	if name.contains("apu") or name.contains("radeon(tm) graphics") or name.contains("radeon graphics"):
		return true
	for marker: String in [
		"radeon 680m", "radeon 690m", "radeon 740m", "radeon 760m", "radeon 780m",
		"radeon 840m", "radeon 860m", "radeon 880m", "radeon 890m", "vega 3", "vega 8", "vega 11",
	]:
		if name.contains(marker):
			return true
	return false


func _write_values(values: Dictionary) -> void:
	for key: StringName in values:
		_config.set_value(SECTION, key, values[key])
	_dirty = true
	flush()


func _save() -> Error:
	var error := _config.save(_path)
	if error != OK:
		push_warning("Could not save preferences at %s: %s" % [_path, error_string(error)])
	return error
