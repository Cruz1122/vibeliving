extends Node3D
## Living low-poly bedroom behind the title screen (GCD title mockup: purple room
## at night, window with the city, bed, desk with a glowing monitor, shelf,
## checklist and a ceiling lamp). Built from Godot primitives at runtime, so it
## needs no external assets. Decorative only: the camera drifts slowly, the lamp
## breathes, the monitor flickers, dust floats and the city windows blink.
## It is NOT the game world (R3): it is a module-private menu backdrop.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

const WALL := Color(0.29, 0.208, 0.439)       # 4A3570
const WALL_DARK := Color(0.2, 0.145, 0.31)
const FLOOR := Color(0.42, 0.267, 0.212)      # 6B4436
const WOOD := Color(0.478, 0.29, 0.227)
const WOOD_DARK := Color(0.29, 0.169, 0.161)
const BED := Color(0.18, 0.204, 0.439)
const SHEET := Color(0.72, 0.72, 0.85)
const LAMP_COLOR := Color(1.0, 0.851, 0.541)
const SCREEN_A := Color(0.545, 0.36, 1.0)
const SCREEN_B := Color(0.133, 0.827, 0.933)
const NIGHT := Color(0.165, 0.227, 0.478)
const CITY := Color(0.07, 0.07, 0.16)

## Turns off every movement (camera drift, flicker, dust, blinking windows).
@export var reduce_motion: bool = false:
	set(value):
		reduce_motion = value
		if _dust != null:
			_dust.emitting = not value
## Seconds for one full camera drift cycle. # PROVISIONAL (R5: title animation)
@export var drift_period: float = 26.0

## 0..1: how far the camera has moved into the room (exit transition).
var push: float = 0.0:
	set(value):
		push = value
		_place_camera()

var _t: float = 0.0
var _parallax: Vector2 = Vector2.ZERO
var _parallax_smooth: Vector2 = Vector2.ZERO
var _camera: Camera3D
var _lamp: OmniLight3D
var _screen_light: OmniLight3D
var _screen_mat: StandardMaterial3D
var _city_windows: Array[StandardMaterial3D] = []
var _dust: CPUParticles3D
var _rng := RandomNumberGenerator.new()

const CAMERA_BASE := Vector3(0.2, 1.75, 3.9)
const CAMERA_TARGET := Vector3(0.0, 1.45, -2.0)


func _ready() -> void:
	# The camera, lamp and windows change every frame in _process: physics
	# interpolation would only warn about a camera moved outside the physics step.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 7
	_build_environment()
	_build_room()
	_build_furniture()
	_build_window()
	_build_lights()
	_build_dust()
	_camera = Camera3D.new()
	_camera.fov = 58.0
	_camera.current = true
	add_child(_camera)
	_place_camera()


## -1..1 on each axis (mouse position); the camera leans a little toward it.
func set_parallax(value: Vector2) -> void:
	_parallax = value.clamp(Vector2(-1, -1), Vector2(1, 1))


func _process(delta: float) -> void:
	if reduce_motion:
		return
	_t += delta
	_parallax_smooth = _parallax_smooth.lerp(_parallax, clampf(delta * 2.0, 0.0, 1.0))
	_place_camera()
	# Lamp breathing and a tiny flicker; the monitor pulses between purple and cyan.
	_lamp.light_energy = 2.2 + 0.15 * sin(_t * 1.3) + (0.25 if _rng.randf() < 0.01 else 0.0)
	var k: float = 0.5 + 0.5 * sin(_t * 0.7)
	var screen_color: Color = SCREEN_A.lerp(SCREEN_B, k)
	_screen_mat.emission = screen_color
	_screen_light.light_color = screen_color
	if _rng.randf() < 0.02 and not _city_windows.is_empty():
		var mat: StandardMaterial3D = _city_windows[_rng.randi() % _city_windows.size()]
		mat.emission_energy_multiplier = 0.0 if mat.emission_energy_multiplier > 0.5 else 2.0


func _place_camera() -> void:
	if _camera == null:
		return
	var phase: float = _t / maxf(drift_period, 1.0) * TAU
	var drift := Vector3(sin(phase) * 0.45, sin(phase * 2.0) * 0.06, cos(phase) * 0.15)
	var lean := Vector3(_parallax_smooth.x * 0.25, -_parallax_smooth.y * 0.12, 0.0)
	var forward: Vector3 = (CAMERA_TARGET - CAMERA_BASE).normalized() * 2.2 * push
	_camera.position = CAMERA_BASE + drift + lean + forward
	_camera.look_at(CAMERA_TARGET + Vector3(sin(phase * 0.5) * 0.2, 0, 0), Vector3.UP)


## Moves the camera into the room over [param duration] seconds (exit transition).
func push_in(duration: float) -> void:
	create_tween().tween_property(self, "push", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.06, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.33, 0.7)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.3, 0.2, 0.45)
	env.fog_density = 0.025
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _build_room() -> void:
	_box(Vector3(9, 0.2, 9), Vector3(0, -0.1, 0), FLOOR)
	_box(Vector3(9, 0.2, 9), Vector3(0, 3.3, 0), WALL_DARK)
	_box(Vector3(9, 3.4, 0.2), Vector3(0, 1.6, -4), WALL)
	_box(Vector3(0.2, 3.4, 9), Vector3(-4, 1.6, 0), WALL.darkened(0.1))
	_box(Vector3(0.2, 3.4, 9), Vector3(4, 1.6, 0), WALL.darkened(0.1))
	# Floor planks and a skirting board for a bit of detail.
	for i in 9:
		_box(Vector3(0.04, 0.01, 9), Vector3(-4 + i, 0.005, 0), FLOOR.darkened(0.2))
	_box(Vector3(9, 0.15, 0.06), Vector3(0, 0.075, -3.88), WOOD_DARK)
	# Rug.
	_box(Vector3(2.6, 0.02, 1.8), Vector3(0.3, 0.01, -0.6), Color(0.55, 0.25, 0.45))
	_box(Vector3(2.2, 0.025, 1.4), Vector3(0.3, 0.012, -0.6), Color(0.7, 0.35, 0.55))


func _build_furniture() -> void:
	# Bed (left).
	_box(Vector3(2.0, 0.45, 3.0), Vector3(-2.9, 0.25, -2.4), WOOD_DARK)
	_box(Vector3(1.9, 0.25, 2.9), Vector3(-2.9, 0.6, -2.4), SHEET)
	_box(Vector3(1.95, 0.2, 1.9), Vector3(-2.9, 0.78, -1.95), BED)
	_box(Vector3(0.9, 0.22, 0.5), Vector3(-2.9, 0.86, -3.55), Color(0.85, 0.85, 0.95), Vector3(-10, 0, 0))
	_box(Vector3(2.0, 1.1, 0.12), Vector3(-2.9, 0.75, -3.94), WOOD)
	# Desk with monitor, keyboard, mug and a can (right).
	_box(Vector3(2.4, 0.08, 1.0), Vector3(2.6, 0.95, -3.2), WOOD)
	for x in [1.5, 3.7]:
		_box(Vector3(0.08, 0.95, 0.9), Vector3(x, 0.47, -3.2), WOOD_DARK)
	_box(Vector3(1.3, 0.8, 0.08), Vector3(2.6, 1.55, -3.55), Color(0.08, 0.08, 0.1))
	_screen_mat = _box(Vector3(1.18, 0.68, 0.02), Vector3(2.6, 1.55, -3.5), Color.BLACK).material_override
	_screen_mat.emission_enabled = true
	_screen_mat.emission = SCREEN_A
	_screen_mat.emission_energy_multiplier = 1.6
	for i in 5:
		var line := _box(Vector3(0.2 + 0.12 * (i % 3), 0.035, 0.01), Vector3(2.15 + 0.1 * (i % 2), 1.78 - i * 0.1, -3.485), Color.BLACK)
		var m: StandardMaterial3D = line.material_override
		m.emission_enabled = true
		m.emission = Palette.BUTTON if i % 2 == 0 else Color.WHITE
		m.emission_energy_multiplier = 1.4
	_box(Vector3(0.12, 0.25, 0.12), Vector3(2.6, 1.1, -3.55), Color(0.08, 0.08, 0.1))
	_box(Vector3(0.9, 0.04, 0.3), Vector3(2.5, 1.01, -2.95), Color(0.15, 0.15, 0.2))
	_cylinder(0.08, 0.16, Vector3(1.8, 1.07, -2.9), Color(0.95, 0.92, 0.9))
	_cylinder(0.06, 0.2, Vector3(3.35, 1.09, -2.9), Palette.BRAND_YELLOW)
	# Chair.
	_box(Vector3(0.7, 0.1, 0.7), Vector3(2.4, 0.55, -2.2), Color(0.16, 0.13, 0.22))
	_box(Vector3(0.7, 0.9, 0.1), Vector3(2.4, 1.05, -1.85), Color(0.16, 0.13, 0.22), Vector3(-8, 0, 0))
	_box(Vector3(0.08, 0.5, 0.08), Vector3(2.4, 0.25, -2.2), Color(0.1, 0.1, 0.12))
	# Shelf with books and a box (right wall, high).
	_box(Vector3(0.35, 0.06, 1.8), Vector3(3.8, 2.3, -1.4), WOOD)
	var book_colors: Array[Color] = [Color(0.6, 0.3, 0.32), Color(0.4, 0.28, 0.5), Color(0.75, 0.5, 0.3), Color(0.3, 0.45, 0.6)]
	for i in book_colors.size():
		_box(Vector3(0.25, 0.4 - i * 0.04, 0.12), Vector3(3.8, 2.53 - i * 0.02, -1.9 + i * 0.16), book_colors[i])
	_box(Vector3(0.3, 0.3, 0.45), Vector3(3.8, 2.48, -0.9), Color(0.14, 0.11, 0.18))
	# Checklist frame on the back wall.
	_box(Vector3(0.9, 1.1, 0.05), Vector3(0.9, 2.0, -3.88), WOOD_DARK)
	_box(Vector3(0.78, 0.98, 0.02), Vector3(0.9, 2.0, -3.85), Color(0.8, 0.74, 0.78))
	for i in 3:
		_box(Vector3(0.1, 0.1, 0.01), Vector3(0.62, 2.3 - i * 0.28, -3.835), Color(0.25, 0.2, 0.3))
		_box(Vector3(0.4, 0.04, 0.01), Vector3(0.98, 2.3 - i * 0.28, -3.835), Color(0.25, 0.2, 0.3))
	# Plant in the corner.
	_box(Vector3(0.45, 0.5, 0.45), Vector3(-1.4, 0.25, -3.5), Color(0.85, 0.75, 0.7))
	for i in 5:
		var angle: float = i * TAU / 5.0
		_box(Vector3(0.12, 0.7, 0.04), Vector3(-1.4 + cos(angle) * 0.12, 0.85, -3.5 + sin(angle) * 0.12), Color(0.45, 0.6, 0.25), Vector3(cos(angle) * 25, rad_to_deg(angle), sin(angle) * 25))


func _build_window() -> void:
	# Window on the back wall, left of center: frame, night sky and the city.
	var center := Vector3(-1.2, 1.9, -3.9)
	_box(Vector3(1.9, 1.5, 0.12), center, WOOD_DARK)
	var sky := _box(Vector3(1.7, 1.3, 0.02), center + Vector3(0, 0, 0.05), Color.BLACK)
	var sky_mat: StandardMaterial3D = sky.material_override
	sky_mat.emission_enabled = true
	sky_mat.emission = NIGHT
	sky_mat.emission_energy_multiplier = 0.9
	var heights: Array[float] = [0.55, 0.85, 0.4, 0.7, 0.95, 0.5]
	for i in heights.size():
		var w: float = 0.26
		var x: float = center.x - 0.72 + i * 0.29
		var h: float = heights[i]
		_box(Vector3(w, h, 0.01), Vector3(x, center.y - 0.65 + h * 0.5, center.z + 0.065), CITY)
		for row in int(h / 0.18):
			for col in 2:
				var lit := _box(Vector3(0.05, 0.06, 0.005), Vector3(x - 0.06 + col * 0.12, center.y - 0.58 + row * 0.18, center.z + 0.072), Color.BLACK)
				var m: StandardMaterial3D = lit.material_override
				m.emission_enabled = true
				m.emission = LAMP_COLOR
				m.emission_energy_multiplier = 2.0 if _rng.randf() < 0.45 else 0.0
				_city_windows.append(m)
	_box(Vector3(0.06, 1.3, 0.04), center + Vector3(0, 0, 0.08), WOOD_DARK)
	_box(Vector3(2.1, 0.08, 0.25), center + Vector3(0, -0.78, 0.1), WOOD)


func _build_lights() -> void:
	# Ceiling lamp.
	var lamp_box := _box(Vector3(1.0, 0.12, 0.6), Vector3(0, 3.12, -1.2), Color.BLACK)
	var lamp_mat: StandardMaterial3D = lamp_box.material_override
	lamp_mat.emission_enabled = true
	lamp_mat.emission = LAMP_COLOR
	lamp_mat.emission_energy_multiplier = 3.0
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0, 2.8, -1.2)
	_lamp.light_color = LAMP_COLOR
	_lamp.light_energy = 2.2
	_lamp.omni_range = 9.0
	_lamp.omni_attenuation = 1.4
	add_child(_lamp)
	_screen_light = OmniLight3D.new()
	_screen_light.position = Vector3(2.6, 1.6, -3.0)
	_screen_light.light_color = SCREEN_A
	_screen_light.light_energy = 1.4
	_screen_light.omni_range = 3.0
	add_child(_screen_light)
	var moon := OmniLight3D.new()
	moon.position = Vector3(-1.2, 1.9, -3.4)
	moon.light_color = Color(0.4, 0.5, 1.0)
	moon.light_energy = 0.8
	moon.omni_range = 3.5
	add_child(moon)


func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.amount = 70
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.position = Vector3(0, 1.6, -1.2)
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(3.5, 1.3, 2.2)
	_dust.direction = Vector3(0.2, 1, 0)
	_dust.spread = 60.0
	_dust.gravity = Vector3.ZERO
	_dust.initial_velocity_min = 0.02
	_dust.initial_velocity_max = 0.08
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.3
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.9, 0.7, 0.55)
	quad.material = mat
	_dust.mesh = quad
	_dust.emitting = not reduce_motion
	add_child(_dust)


func _box(box_size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	return _add_mesh(mesh, pos, color, rot_deg)


func _cylinder(radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	return _add_mesh(mesh, pos, color, Vector3.ZERO)


func _add_mesh(mesh: Mesh, pos: Vector3, color: Color, rot_deg: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rot_deg
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	node.material_override = mat
	add_child(node)
	return node
