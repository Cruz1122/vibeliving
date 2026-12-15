extends SceneTree
## Integration: the sun glare reads the real visual-profile sky uniforms, so
## the lens flash lines up with the visible sun disk.
## Run: godot --headless --path . -s res://tests/integration/test_sun_glare_profile.gd

const GLARE_SCENE := preload("res://game/presentation/hud/sun_glare.tscn")
const PROFILE_PATH := "res://game/world/visuals/vibeliving_visual_profile.tscn"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var glare := GLARE_SCENE.instantiate() as SunGlare
	root.add_child(glare)
	var profile := (load(PROFILE_PATH) as PackedScene).instantiate()
	root.add_child(profile)
	var camera := Camera3D.new()
	# The game's player camera lives under AppRoot, which opts out of physics interpolation
	# (T-321). Match it, or look_at only reaches the rendered transform on the next tick.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	profile.add_child(camera)
	camera.current = true
	await process_frame
	await process_frame

	var cycle := profile.get_node("DayNightCycle")
	var environment := (profile.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sky := environment.sky.sky_material as ShaderMaterial

	cycle.set_time_of_day(8.0)
	var sun: Vector3 = sky.get_shader_parameter(&"sun_direction")
	var up := Vector3.UP if absf(sun.dot(Vector3.UP)) < 0.99 else Vector3.BACK
	camera.look_at(camera.global_position + sun, up)
	glare.update_from_profile(camera, profile, false, 0.2, true)
	_check(glare.get_target_strength() > 0.9,
		"the 08:00 sun drives the glare (%.3f)" % glare.get_target_strength())
	var material := (glare.get_node("Glow") as ColorRect).material as ShaderMaterial
	var uv: Variant = material.get_shader_parameter(&"sun_uv")
	_check(uv is Vector2 and (uv as Vector2).distance_to(Vector2(0.5, 0.5)) < 0.02,
		"the projected sun sits where the camera looks (%s)" % uv)

	cycle.set_time_of_day(0.0)
	glare.update_from_profile(camera, profile, false, 0.2, true)
	_check(glare.get_target_strength() == 0.0, "midnight has no sun glare")
	_check(not glare.is_occluded() or glare.get_target_strength() == 0.0,
		"the night target is off regardless of the last ray")

	profile.free()
	if _failures.is_empty():
		print("[test_sun_glare_profile] PASS: the glare follows the real sky sun.")
		quit(0)
		return
	for failure in _failures:
		print("[test_sun_glare_profile] FAIL: %s" % failure)
	quit(1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
