extends Node3D
## Órbita Neón. Fixed camera-relative controls through a 3D obstacle course.

const JUMP := preload("res://game/presentation/hud/arcade/sounds/arcade_jump.wav")
const COLLECT := preload("res://game/presentation/hud/arcade/sounds/arcade_pulse.wav")
const HIT := preload("res://game/presentation/hud/arcade/sounds/arcade_hit.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/arcade_clear.wav")
const BLUE := Color("54ceff")
const PINK := Color("e965fc")
const GOLD := Color("ffdc52")
const RADIUS := 0.35
const PLATFORMS := [
	[Vector3(0, 0, 0), Vector2(3.7, 3.6)],
	[Vector3(-0.95, 0.36, -4.0), Vector2(2.8, 2.7)],
	[Vector3(0.65, 0.72, -7.55), Vector2(2.5, 2.4)],
	[Vector3(2.60, 0.9, -10.75), Vector2(3.05, 2.65)],
	[Vector3(1.3, 1.25, -14.45), Vector2(2.6, 2.4)],
	[Vector3(-0.50, 1.63, -17.7), Vector2(2.55, 2.7)],
	[Vector3(0, 1.95, -21.8), Vector2(3.6, 3.6)],
]

var _camera: Camera3D
var _environment := Environment.new()
var _ball: MeshInstance3D
var _portal: Node3D
var _pieces: Array[Node3D] = []
var _sound := AudioStreamPlayer.new()
var _velocity := Vector3.ZERO
var _grounded := false
var _checkpoint := 0
var _collected := 0
var _falls := 0
var _time := 0.0
var _finished := false


func _ready() -> void:
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("10142d")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("a9b7ef")
	_environment.ambient_light_energy = 0.71
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("111b38")
	_environment.fog_density = 0.035
	for i in PLATFORMS.size():
		var top: Vector3 = PLATFORMS[i][0]
		var footprint: Vector2 = PLATFORMS[i][1]
		_tile(top, footprint, PINK if i % 2 else BLUE)
		if i < PLATFORMS.size() - 1:
			var gem := BoxMesh.new()
			gem.size = Vector3.ONE * 0.32
			var piece := _mesh(gem, top + Vector3.UP * 0.8, GOLD, true)
			piece.rotation = Vector3(0.48, 0.0, PI * 0.25)
			_pieces.append(piece)
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.radial_segments = 20
	sphere.rings = 9
	_ball = _mesh(sphere, Vector3.ZERO, BLUE, false)
	var stripe := TorusMesh.new()
	stripe.inner_radius = 0.344
	stripe.outer_radius = 0.365
	stripe.rings = 24
	stripe.ring_segments = 7
	var band := _mesh(stripe, Vector3.ZERO, Color("bceeff"), true)
	band.reparent(_ball, false)
	var goal: Vector3 = PLATFORMS.back()[0]
	var portal_mesh := TorusMesh.new()
	portal_mesh.inner_radius = 0.59
	portal_mesh.outer_radius = 0.71
	_portal = _mesh(portal_mesh, goal + Vector3(0, 0.8, -0.45), PINK, true)
	_portal.rotation.x = PI * 0.5
	for i in 14:
		var x := -5.1 if i % 2 == 0 else 6.5
		var z := 1.0 - i * 2.1
		_box(Vector3(0.35, 1.3, 0.35), Vector3(x, -0.2, z), Color("233255"))
		_box(Vector3(0.36, 0.035, 0.36), Vector3(x, 0.46, z), Color("446caa"), true)
	_sound.volume_db = -11.0
	add_child(_sound)
	hide()


func start(camera: Camera3D) -> void:
	_camera = camera
	_camera.environment = _environment
	_checkpoint = 0
	_collected = 0
	_falls = 0
	_time = 0.0
	_finished = false
	for fragment in _pieces:
		fragment.show()
	_set_portal(false)
	_respawn()
	show()
	_follow(1.0)


func stop() -> void:
	_sound.stop()
	if visible and is_instance_valid(_camera):
		_camera.environment = null
	hide()


func status() -> String:
	return "Circuito completado · R para reintentar" if _finished else "Fragmentos %d/%d · Caídas %d" % [_collected, _pieces.size(), _falls]


func jump() -> void:
	if _grounded and not _finished:
		_grounded = false
		_velocity.y = 6.4
		_play(JUMP)


func step(delta: float, direction: Vector2) -> void:
	if _finished:
		return
	delta = minf(delta, 0.04)
	_time += delta
	var before := _ball.position
	var drive := Vector3(direction.x, 0, direction.y) * 5.4
	_velocity.x = move_toward(_velocity.x, drive.x, delta * 29)
	_velocity.z = move_toward(_velocity.z, drive.z, delta * 29)
	_velocity.y -= 15.5 * delta
	_ball.position += _velocity * delta
	_grounded = false
	if _velocity.y <= 0:
		for i in PLATFORMS.size():
			var top: Vector3 = PLATFORMS[i][0]
			var half: Vector2 = PLATFORMS[i][1] * 0.5
			if before.y - RADIUS >= top.y - 0.02 and _ball.position.y - RADIUS <= top.y \
					and absf(_ball.position.x - top.x) <= half.x + 0.15 and absf(_ball.position.z - top.z) <= half.y + 0.15:
				_ball.position.y = top.y + RADIUS
				_velocity.y = 0
				_grounded = true
				_checkpoint = maxi(_checkpoint, i)
				break
	var roll := Vector3(_ball.position.x - before.x, 0, _ball.position.z - before.z)
	if roll.length_squared() > 0.00001:
		_ball.rotate(Vector3.UP.cross(roll).normalized(), roll.length() / RADIUS)
	for i in _pieces.size():
		var fragment := _pieces[i]
		if not fragment.visible:
			continue
		fragment.position.y = PLATFORMS[i][0].y + 0.79 + sin(_time * 3.5 + i) * 0.08
		fragment.rotation.y += delta * 2.2
		if _ball.position.distance_squared_to(fragment.position) < 0.52:
			fragment.hide()
			_collected += 1
			_play(COLLECT, 1.5)
			if _collected == _pieces.size():
				_set_portal(true)
	if _ball.position.y < -3.0:
		_falls += 1
		_respawn()
		_play(HIT)
	if _grounded and _collected == _pieces.size() and _ball.position.distance_to(_portal.position) < 0.91:
		_finished = true
		_play(CLEAR)
	_follow(minf(delta * 6.0, 1.0))


func _respawn() -> void:
	_ball.position = PLATFORMS[_checkpoint][0] + Vector3.UP * RADIUS
	_ball.rotation = Vector3.ZERO
	_grounded = true
	_velocity = Vector3.ZERO


func _follow(weight: float) -> void:
	var at := _ball.position + Vector3(3.7, 5.8, 7.0)
	_camera.position = _camera.position.lerp(at, weight)
	_camera.look_at(_ball.position + Vector3(0, 0, -2.5))


func _tile(top: Vector3, footprint: Vector2, edge: Color) -> void:
	_box(Vector3(footprint.x, 0.32, footprint.y), top - Vector3.UP * 0.16, Color("233657"))
	for side in [-1.0, 1.0]:
		_box(Vector3(footprint.x, 0.025, 0.036), top + Vector3(0, 0.019, side * (footprint.y * 0.5 - 0.04)), edge, true)
		_box(Vector3(0.036, 0.025, footprint.y), top + Vector3(side * (footprint.x * 0.5 - 0.04), 0.019, 0), edge, true)
		_box(Vector3(0.46, 0.014, 0.07), top + Vector3(side * 0.27, 0.012, 0), edge.darkened(0.35), true)


func _set_portal(open: bool) -> void:
	var portal := _portal as MeshInstance3D
	var mat := portal.material_override as StandardMaterial3D
	mat.albedo_color = GOLD if open else PINK.darkened(0.51)
	mat.emission = mat.albedo_color


func _box(dimensions: Vector3, at: Vector3, color: Color, glow: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	_mesh(mesh, at, color, glow)


func _mesh(mesh: Mesh, at: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.35
	mat.emission_enabled = glow
	mat.emission = color
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	add_child(node)
	return node


func _play(stream: AudioStream, pitch: float = 1.0) -> void:
	_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.play()
