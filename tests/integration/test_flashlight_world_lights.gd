extends SceneTree
## The phone flashlight must reach the ground and grass. In GL Compatibility a
## mesh only receives up to `max_lights_per_object` lights, and the big lawn,
## canyon and grass meshes overlap every street lamp of the map, so a low limit
## silently drops the flashlight there. Also guards the terrain shaders against
## `unshaded` (they must stay lit by spot/omni lights).
##
## Run with:
##   godot --headless --path . -s res://tests/integration/test_flashlight_world_lights.gd

const SHADERS := [
	"res://game/world/visuals/lawn_ground.gdshader",
	"res://game/world/visuals/grass_blade.gdshader",
	"res://game/world/visuals/canyon_ground.gdshader",
]
## Street lamps in the map plus the flashlight, with headroom.
const MIN_LIGHTS_PER_OBJECT := 32

var _failures := 0


func _initialize() -> void:
	for path: String in SHADERS:
		var code := (load(path) as Shader).code
		var unshaded := RegEx.create_from_string("render_mode[^;]*unshaded")
		_check(unshaded.search(code) == null, "%s is not unshaded" % path)
		_check(not code.contains("void light()"), "%s has no custom light() that ignores spot lights" % path)
	_check(int(ProjectSettings.get_setting("rendering/limits/opengl/max_lights_per_object", 8)) >= MIN_LIGHTS_PER_OBJECT,
		"max_lights_per_object lets large terrain meshes receive the flashlight")
	_check(int(ProjectSettings.get_setting("rendering/limits/opengl/max_renderable_lights", 32)) >= 64,
		"max_renderable_lights covers the map lamps plus the flashlight")
	if _failures == 0:
		print("PASS test_flashlight_world_lights: terrain shaders are lit and the light limits cover the flashlight")
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
