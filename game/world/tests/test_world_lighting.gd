extends SceneTree
## Deterministic checks for the lawn material and the lit world (#grass-lighting).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_world_lighting.gd
##
## Three contracts:
##   1. The lawn albedo stays inside the tree-crown green family, not pale or
##      yellow, and keeps a surface texture instead of a flat color.
##   2. Every non-emissive world BaseMaterial3D is lit. Only the sky/contact
##      decal shaders, the first-person viewmodel/phone and the batching
##      helpers are exempt, and every exemption is a whole directory.
##   3. A model using the lawn and crown materials responds to a temporary
##      DirectionalLight3D: noon is bright and night is dark. `--headless` cannot
##      read viewport pixels, so the probe evaluates the same Lambert term the
##      renderer uses (albedo x light color x energy x N.L), reading the real
##      light transform instead of a constant.

const GRASS_PATH: String = "res://game/world/materials/grass.tres"
const PLANT_PATH: String = "res://game/world/materials/plant.tres"
const MATERIALS_DIR: String = "res://game/world/materials/"
const STREET_PATH: String = "res://game/world/environment/freelancer_street.tscn"
const WORLD_ROOT: String = "res://game/world"

## Hue travel accepted around the tree-crown green (0..1; 0.04 is about 14 deg).
const HUE_TOLERANCE: float = 0.04
const SATURATION_TOLERANCE: float = 0.12
const VALUE_TOLERANCE: float = 0.12
## A lawn this pale stops reading as grass under the tonemapper.
const MAX_GRASS_VALUE: float = 0.7
const MIN_GRASS_SATURATION: float = 0.4

## Directories that are not world surfaces and may use unshaded shaders or
## materials by design: the sky/contact decals (A owns them), the first-person
## viewmodel and phone screen, and the batching helpers. A world wall, floor,
## tree or prop may not live here.
const UNSHADED_EXEMPT_DIRS: Array[String] = [
	"res://game/world/visuals/",
	"res://game/world/first_person/",
	"res://game/world/performance/",
]
const WORLD_EMISSIVE: Array[String] = ["lamp", "screen"]

var _failures: Array[String] = []
var _unshaded_pattern := RegEx.new()


func _initialize() -> void:
	# Accept `shading_mode=0` with or without spaces, the GDScript enum and a
	# shader `render_mode ... unshaded` line, so the scan cannot false-pass on
	# formatting.
	_unshaded_pattern.compile(
		"(?i)(SHADING_MODE_UNSHADED|shading_mode\\s*=\\s*0|render_mode[^\\n]*\\bunshaded\\b)")
	_run.call_deferred()


func _run() -> void:
	_test_grass_matches_tree_crowns()
	_test_street_uses_the_lawn_material()
	_test_world_materials_are_lit()
	await _test_model_responds_to_temporary_light()
	if _failures.is_empty():
		print("[test_world_lighting] PASS: lawn in the crown green, world lit, light probe tracks the sun.")
		quit(0)
		return
	for failure in _failures:
		print("[test_world_lighting] FAIL: %s" % failure)
	quit(1)


func _test_grass_matches_tree_crowns() -> void:
	var grass := load(GRASS_PATH) as BaseMaterial3D
	var plant := load(PLANT_PATH) as BaseMaterial3D
	_assert(grass != null, "the lawn material loads")
	_assert(plant != null, "the tree-crown material loads")
	if grass == null or plant == null:
		return
	var lawn := grass.albedo_color
	var crown := plant.albedo_color
	var hue_gap := absf(lawn.h - crown.h)
	var rgb_gap := Vector3(lawn.r - crown.r, lawn.g - crown.g, lawn.b - crown.b).length()
	_assert(hue_gap <= HUE_TOLERANCE,
		"lawn hue %.3f stays within %.3f of the crown %.3f" % [lawn.h, HUE_TOLERANCE, crown.h])
	_assert(rgb_gap <= 0.12, "lawn and crown differ by less than 0.12 in RGB (got %.3f)" % rgb_gap)
	_assert(absf(lawn.s - crown.s) <= SATURATION_TOLERANCE,
		"lawn saturation %.2f stays near the crown %.2f" % [lawn.s, crown.s])
	_assert(absf(lawn.v - crown.v) <= VALUE_TOLERANCE,
		"lawn value %.2f stays near the crown %.2f" % [lawn.v, crown.v])
	_assert(lawn.h > 0.2 and lawn.h < 0.45, "lawn hue %.3f is green, not yellow or magenta" % lawn.h)
	_assert(lawn.s >= MIN_GRASS_SATURATION, "lawn saturation %.2f is not washed out" % lawn.s)
	_assert(lawn.v <= MAX_GRASS_VALUE, "lawn value %.2f is not pale" % lawn.v)
	_assert(grass.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED, "the lawn is lit, not unshaded")
	_assert(grass.albedo_texture != null, "the lawn carries a surface texture instead of one flat color")
	_assert(grass.roughness >= 0.85, "the lawn is matte (roughness %.2f)" % grass.roughness)
	var noise := grass.albedo_texture as NoiseTexture2D
	_assert(noise != null, "the lawn texture is the seeded noise, not an arbitrary image")
	if noise != null:
		_assert(noise.seamless, "the lawn texture tiles without a visible seam")
		_assert(noise.noise is FastNoiseLite, "the lawn noise is deterministic")
		var ramp := noise.color_ramp
		if ramp != null:
			var darkest := 1.0
			for point in ramp.get_point_count():
				darkest = minf(darkest, ramp.get_color(point).get_luminance())
			_assert(darkest >= 0.5, "the lawn ramp keeps the green instead of crushing it to black")


func _test_street_uses_the_lawn_material() -> void:
	var packed := load(STREET_PATH) as PackedScene
	_assert(packed != null, "the street scene loads")
	if packed == null:
		return
	var street := packed.instantiate()
	var lawn := street.get_node_or_null("Ground/Grass")
	_assert(lawn != null, "the street has a visible Ground/Grass node")
	if lawn != null:
		var material: Material = lawn.get("material")
		_assert(material != null and material.resource_path == GRASS_PATH,
			"Ground/Grass uses the shared grass material")
	street.free()


func _test_world_materials_are_lit() -> void:
	var dir := DirAccess.open(MATERIALS_DIR)
	_assert(dir != null, "the shared materials directory opens")
	if dir == null:
		return
	var names: PackedStringArray = dir.get_files()
	_assert(not names.is_empty(), "the shared materials directory is not empty")
	var checked: int = 0
	for file_name in names:
		if not file_name.ends_with(".tres"):
			continue
		var material := load(MATERIALS_DIR + file_name) as BaseMaterial3D
		_assert(material != null, "%s is a BaseMaterial3D" % file_name)
		if material == null:
			continue
		checked += 1
		var label := String(material.resource_name)
		if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			_assert(material.emission_enabled,
				"%s is unshaded but not emissive: world surfaces must be lit" % label)
		if label in WORLD_EMISSIVE:
			_assert(material.emission_enabled, "%s stays emissive" % label)
	_assert(checked >= 20, "the audit covers the shared world materials (got %d)" % checked)

	var sources := _audited_sources()
	_assert(sources.size() >= 20, "the audit scans the world sources (got %d)" % sources.size())
	var unlit: Array[String] = []
	for res_path in sources:
		if _unshaded_pattern.search(FileAccess.get_file_as_string(res_path)) != null:
			unlit.append(res_path)
	_assert(unlit.is_empty(), "no unintended unshaded world source: %s" % ", ".join(unlit))


func _test_model_responds_to_temporary_light() -> void:
	var grass := load(GRASS_PATH) as BaseMaterial3D
	var plant := load(PLANT_PATH) as BaseMaterial3D
	if grass == null or plant == null:
		return

	var probe := Node3D.new()
	root.add_child(probe)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(64, 64)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	probe.add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.8, 3.4)
	camera.current = true
	stage.add_child(camera)
	camera.look_at(Vector3(0.0, 0.2, 0.0))

	var lawn := _probe_box(stage, grass, Vector3(-1.1, 0.0, 0.0))
	var crown := _probe_box(stage, plant, Vector3(1.1, 0.55, 0.0))
	# Modeling control: the same lawn with UNSHADED must ignore the sun. If the
	# helper did not branch on shading_mode, an unlit surface would fake a gap.
	var unlit_grass := grass.duplicate() as BaseMaterial3D
	unlit_grass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var control := _probe_box(stage, unlit_grass, Vector3(0.0, -1.1, 0.0))
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	stage.add_child(sun)
	await process_frame

	_assert(stage.get_viewport() == viewport, "the probe renders in its own SubViewport")
	_assert(sun.is_inside_tree(), "the probe light is in the probe world")
	_assert(lawn.material_override.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED,
		"the lawn probe is a lit material")
	_assert(crown.material_override.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED,
		"the crown probe is a lit material")

	# Noon: the temporary sun shines straight down on the top face.
	sun.rotation = Vector3(deg_to_rad(-75.0), deg_to_rad(30.0), 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.3
	var noon_lawn := _probe_luminance(lawn, sun)
	var noon_crown := _probe_luminance(crown, sun)
	var noon_control := _probe_luminance(control, sun)
	_assert(noon_lawn > 0.15, "the lawn answers noon light (%.3f)" % noon_lawn)
	_assert(noon_crown > 0.15, "the crown answers noon light (%.3f)" % noon_crown)

	# A nearby angle must change the response: the probe follows the light basis.
	sun.rotation = Vector3(deg_to_rad(-60.0), deg_to_rad(30.0), 0.0)
	var tilted_lawn := _probe_luminance(lawn, sun)
	_assert(tilted_lawn < noon_lawn and tilted_lawn > 0.05,
		"the lawn response follows the sun angle (%.3f < %.3f)" % [tilted_lawn, noon_lawn])

	# Moon above the horizon but dim: this exercises the night color and energy,
	# not just the below-horizon clamp.
	sun.rotation = Vector3(deg_to_rad(-30.0), deg_to_rad(-150.0), 0.0)
	sun.light_color = Color(0.36, 0.48, 0.72)
	sun.light_energy = 0.05
	var moon_lawn := _probe_luminance(lawn, sun)
	var moon_crown := _probe_luminance(crown, sun)
	_assert(moon_lawn > 0.001 and moon_lawn < noon_lawn * 0.05,
		"the dim moon barely lights the lawn (%.4f vs %.3f)" % [moon_lawn, noon_lawn])
	_assert(moon_crown > 0.001 and moon_crown < noon_crown * 0.05,
		"the dim moon barely lights the crown (%.4f vs %.3f)" % [moon_crown, noon_crown])

	# Sun below the horizon: the same model must fall to black.
	sun.rotation = Vector3(deg_to_rad(75.0), deg_to_rad(-150.0), 0.0)
	var night_lawn := _probe_luminance(lawn, sun)
	var night_crown := _probe_luminance(crown, sun)
	var night_control := _probe_luminance(control, sun)
	_assert(is_equal_approx(noon_control, night_control),
		"the unshaded control ignores the sun (%.3f vs %.3f)" % [noon_control, night_control])
	_assert(night_lawn <= 0.0 and night_crown <= 0.0,
		"both models go black with the sun below the horizon (%.4f, %.4f)" % [night_lawn, night_crown])
	_assert(night_lawn < moon_lawn and night_crown < moon_crown,
		"below the horizon is darker than the dim moon (%.4f < %.4f)" % [night_lawn, moon_lawn])

	probe.queue_free()
	await process_frame


func _probe_box(parent: Node3D, material: BaseMaterial3D, offset: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.4, 1.2, 1.4)
	instance.mesh = box
	instance.material_override = material
	instance.position = offset
	parent.add_child(instance)
	return instance


## The top face of the probe boxes is a flat surface facing up. The renderer
## shades it with the light direction, so reading `basis.z` from the real light
## node is the same N.L the GPU computes.
func _probe_luminance(instance: MeshInstance3D, light: DirectionalLight3D) -> float:
	var material := instance.material_override as BaseMaterial3D
	if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return material.albedo_color.get_luminance()
	var to_light := light.global_transform.basis.z.normalized()
	var ndotl := maxf(Vector3.UP.dot(to_light), 0.0)
	return material.albedo_color.get_luminance() * light.light_color.get_luminance() * light.light_energy * ndotl


func _audited_sources() -> Array[String]:
	var sources: Array[String] = []
	for res_path in _source_files(WORLD_ROOT):
		if res_path.contains("/tests/") or _is_exempt(res_path):
			continue
		sources.append(res_path)
	return sources


func _is_exempt(res_path: String) -> bool:
	for exempt_dir in UNSHADED_EXEMPT_DIRS:
		if res_path.begins_with(exempt_dir):
			return true
	return false


func _source_files(root_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(root_path)
	if dir == null:
		return found
	for sub in dir.get_directories():
		found.append_array(_source_files(root_path.path_join(sub)))
	for file_name in dir.get_files():
		var lower := file_name.to_lower()
		if lower.ends_with(".gd") or lower.ends_with(".tscn") or lower.ends_with(".tres") \
				or lower.ends_with(".gdshader"):
			found.append(root_path.path_join(file_name))
	return found


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
