extends SceneTree
## Sun glare on/off/occlusion without reading pixels.
## Run: godot --headless --path . -s res://game/presentation/hud/tests/test_sun_glare.gd

const GLARE_SCENE := preload("res://game/presentation/hud/sun_glare.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var glare := GLARE_SCENE.instantiate() as SunGlare
	root.add_child(glare)
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.current = true
	camera.look_at(Vector3(0.0, 0.0, -10.0))
	await process_frame
	await physics_frame

	var sun := Vector3(0.0, 0.0, -1.0)
	var warm := Color(1.0, 0.92, 0.80)
	glare.update_sun(camera, sun, warm, 1.25, false, 0.2, true)
	_check(glare.get_target_strength() > 0.99, "looking at the sun targets full glare")
	_check(glare.get_strength() > 0.99, "the immediate sample is full strength")
	_check(not glare.is_occluded(), "open sky does not occlude")
	var material := (glare.get_node("Glow") as ColorRect).material as ShaderMaterial
	var center: Variant = material.get_shader_parameter(&"sun_uv")
	_check(center is Vector2 and (center as Vector2).distance_to(Vector2(0.5, 0.5)) < 0.02,
		"the sun projects near the screen center (%s)" % center)
	_check(is_equal_approx(float(material.get_shader_parameter(&"intensity")), 1.0),
		"the shader receives the strength")

	camera.rotation_degrees.y = -8.0
	glare.update_sun(camera, sun, warm, 1.25, false, 0.2, true)
	_check(glare.get_target_strength() > 0.0 and glare.get_target_strength() < 1.0,
		"an 8 degree offset fades the glare (%.3f)" % glare.get_target_strength())

	camera.rotation_degrees.y = -60.0
	glare.update_sun(camera, sun, warm, 1.25, false, 0.2, true)
	_check(glare.get_target_strength() == 0.0, "past 42 degrees the glare is off")
	_check(not (glare.get_node("Glow") as ColorRect).visible, "the glow quad hides when off")

	camera.rotation_degrees.y = 180.0
	glare.update_sun(camera, sun, warm, 1.25, false, 0.2, true)
	_check(glare.get_target_strength() == 0.0, "the sun behind the camera is off")
	_check(camera.is_position_behind(camera.global_position + sun * 100.0),
		"the behind test uses the camera projection")

	# A fast turn that leaves the sun behind must not write the mirrored
	# unprojection into the shader while the strength fades out.
	camera.rotation_degrees.y = 0.0
	glare.update_sun(camera, sun, warm, 1.25, false, 0.2, true)
	var last_uv: Vector2 = material.get_shader_parameter(&"sun_uv")
	camera.rotation_degrees.y = 150.0
	glare.update_sun(camera, sun, warm, 1.25, false, 1.0 / 60.0, false)
	var behind_uv: Vector2 = material.get_shader_parameter(&"sun_uv")
	_check(glare.get_strength() > 0.0, "the fading flash is still alive for the check")
	_check(behind_uv.distance_to(last_uv) < 0.001,
		"a behind-camera turn keeps the last valid screen position (%.3f, %.3f)" % [behind_uv.x, behind_uv.y])

	# Smooth fade in: one small step must not snap to full.
	camera.rotation_degrees.y = 0.0
	glare.update_sun(camera, sun, warm, 1.25, false, 1.0 / 60.0, false)
	_check(glare.get_strength() > 0.0 and glare.get_strength() < 1.0,
		"the first fade frame is intermediate (%.3f)" % glare.get_strength())
	for index in 120:
		glare.update_sun(camera, sun, warm, 1.25, false, 1.0 / 60.0)
	_check(is_equal_approx(glare.get_strength(), 1.0), "the fade settles at full")

	# A wall between the camera and the sun turns the glare off.
	var wall := _wall(Vector3(0.0, 0.0, -3.0))
	stage.add_child(wall)
	await physics_frame
	await physics_frame
	glare.update_sun(camera, sun, warm, 1.25, false, 1.0 / 60.0)
	_check(glare.is_occluded(), "a wall in front of the sun is detected")
	_check(glare.get_target_strength() == 0.0, "the glare is off behind a wall")
	_check(not (glare.get_node("Glow") as ColorRect).visible,
		"crossing behind a wall hides an already visible flash in one update")

	# Interior gate: a room blocks the glare even if the ray would escape.
	glare.update_sun(camera, sun, warm, 1.25, true, 0.2, true)
	_check(glare.is_indoor() and glare.get_target_strength() == 0.0, "indoors forces the glare off")

	wall.free()
	await physics_frame
	await physics_frame
	glare.update_sun(camera, sun, warm, 1.25, false, 0.2, true)
	_check(not glare.is_occluded(), "removing the wall clears the occlusion")
	_check(glare.get_target_strength() > 0.99, "the glare returns with open sky")

	glare.update_sun(camera, sun, warm, 0.0, false, 0.2, true)
	_check(glare.get_target_strength() == 0.0, "a sun with no energy does not glare")

	glare.update_sun(camera, sun, warm, 1.25, false, 0.2, true)
	glare.reset()
	_check(glare.get_strength() == 0.0, "reset drops a paused flash to zero")
	_check(not (glare.get_node("Glow") as ColorRect).visible, "reset hides the glow quad")

	if _failures.is_empty():
		print("[test_sun_glare] PASS: angle fade, wall occlusion and indoor gate.")
		quit(0)
		return
	for failure in _failures:
		print("[test_sun_glare] FAIL: %s" % failure)
	quit(1)


func _wall(position: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = position
	body.collision_layer = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(30.0, 30.0, 0.3)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures.append(label)
		printerr("  FAIL ", label)
