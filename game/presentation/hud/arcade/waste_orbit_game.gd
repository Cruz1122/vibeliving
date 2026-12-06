extends Node3D
## Órbita Neón: fixed camera-relative controls through a 3D obstacle course.
## Five levels. The player orb evolves toward a fairy as levels are cleared:
## core, wings, body, trail, and the full fairy. Every level is longer, the
## platforms are smaller and the gaps are wider.
##
## API kept for waste_station_screen.gd: start(camera), stop(), status(),
## jump(), step(delta, direction). The step loop only moves pooled nodes.

const JUMP := preload("res://game/presentation/hud/arcade/sounds/arcade_jump.wav")
const COLLECT := preload("res://game/presentation/hud/arcade/sounds/arcade_pulse.wav")
const HIT := preload("res://game/presentation/hud/arcade/sounds/arcade_hit.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/arcade_clear.wav")
const BLUE := Color("54ceff")
const PINK := Color("e965fc")
const GOLD := Color("ffdc52")
const RADIUS := 0.35
const LEVELS := 5
const MAX_PLATFORMS := 10
const MAX_FRAGMENTS := 9
const PLATFORM_COUNTS: Array[int] = [6, 7, 8, 9, 10]
const STAGE_NAMES: Array[String] = ["Núcleo", "Alas", "Cuerpo", "Estela", "Hada"]

var _camera: Camera3D
var _environment := Environment.new()
var _ball: MeshInstance3D
var _aura: Node3D
var _wings: Node3D
var _wing_left: Node3D
var _wing_right: Node3D
var _body_parts: Node3D
var _halo: MeshInstance3D
var _sparkles: Array[MeshInstance3D] = []
var _trail_nodes: Array[MeshInstance3D] = []
var _trail_dir := Vector3(0, 0, 1)
var _portal: Node3D
var _platform_bases: Array[MeshInstance3D] = []
var _platform_meshes: Array[BoxMesh] = []
var _platform_rims: Array[MeshInstance3D] = []
var _rim_meshes: Array[BoxMesh] = []
var _tops := PackedVector3Array()
var _halves := PackedVector2Array()
var _platform_count := 0
var _pieces: Array[MeshInstance3D] = []
var _fragment_count := 0
var _sound := AudioStreamPlayer.new()
var _velocity := Vector3.ZERO
var _grounded := false
var _checkpoint := 0
var _collected := 0
var _falls := 0
var _level := 1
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
	_tops.resize(MAX_PLATFORMS)
	_halves.resize(MAX_PLATFORMS)
	_build_platforms()
	_build_fragments()
	_build_ball()
	_build_scenery()
	_sound.volume_db = -11.0
	add_child(_sound)
	hide()


# --- Public API -------------------------------------------------------------------

func start(camera: Camera3D) -> void:
	_camera = camera
	if is_instance_valid(_camera):
		_camera.environment = _environment
		_camera.fov = 50.0
	_level = 1
	_checkpoint = 0
	_collected = 0
	_falls = 0
	_time = 0.0
	_finished = false
	_build_level(_level)
	_apply_evolution(_level)
	_respawn()
	show()
	_follow(1.0)


func stop() -> void:
	_sound.stop()
	if visible and is_instance_valid(_camera):
		_camera.environment = null
	hide()


func status() -> String:
	if _finished:
		return "Hada completa · Nivel %d/%d · R para reintentar" % [_level, LEVELS]
	return "Nivel %d/%d · %s · Fragmentos %d/%d · Caídas %d" % [
		_level, LEVELS, STAGE_NAMES[_level - 1], _collected, _fragment_count, _falls]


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
		for i in _platform_count:
			var top: Vector3 = _tops[i]
			var half: Vector2 = _halves[i]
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
	_aura.position = _ball.position
	_animate_fairy(delta)
	for i in _fragment_count:
		var fragment := _pieces[i]
		if not fragment.visible:
			continue
		fragment.position.y = _tops[i].y + 0.79 + sin(_time * 3.5 + i) * 0.08
		fragment.rotation.y += delta * 2.2
		if _ball.position.distance_squared_to(fragment.position) < 0.52:
			fragment.hide()
			_collected += 1
			_play(COLLECT, 1.5)
			if _collected == _fragment_count:
				_set_portal(true)
	if _ball.position.y < -3.0:
		_falls += 1
		_respawn()
		_play(HIT)
	if _grounded and _collected == _fragment_count and _ball.position.distance_to(_portal.position) < 0.91:
		_clear_level()
	_follow(minf(delta * 6.0, 1.0))


func get_level() -> int:
	return _level


func get_stage_name() -> String:
	return STAGE_NAMES[_level - 1]


func get_fragment_count() -> int:
	return _fragment_count


func is_finished() -> bool:
	return _finished


# --- Levels and evolution ---------------------------------------------------------

func _build_level(level: int) -> void:
	_platform_count = PLATFORM_COUNTS[level - 1]
	var at := Vector3.ZERO
	var footprint_scale := maxf(3.6 - level * 0.18, 2.35)
	for i in MAX_PLATFORMS:
		if i >= _platform_count:
			_platform_bases[i].hide()
			_platform_rims[i].hide()
			continue
		if i > 0:
			at.z -= 3.15 + level * 0.24
			at.x = clampf(sin(i * 1.9 + level * 0.6) * (0.8 + i * 0.08), -2.05, 2.05)
			at.y += 0.24 + level * 0.035
		var footprint := Vector2(
			maxf(footprint_scale - i * 0.035, 2.3),
			maxf(footprint_scale - 0.1 - i * 0.035, 2.25))
		_tops[i] = at
		_halves[i] = footprint * 0.5
		_platform_bases[i].position = at - Vector3.UP * 0.16
		_platform_meshes[i].size = Vector3(footprint.x, 0.32, footprint.y)
		_platform_bases[i].visible = true
		_platform_rims[i].position = at + Vector3.UP * 0.012
		_rim_meshes[i].size = Vector3(footprint.x + 0.04, 0.024, footprint.y + 0.04)
		_platform_rims[i].visible = true
	_fragment_count = _platform_count - 1
	for i in MAX_FRAGMENTS:
		if i >= _fragment_count:
			_pieces[i].hide()
			continue
		_pieces[i].position = _tops[i] + Vector3.UP * 0.8
		_pieces[i].rotation = Vector3(0.48, 0.0, PI * 0.25)
		_pieces[i].visible = true
	var goal: Vector3 = _tops[_platform_count - 1]
	_portal.position = goal + Vector3(0, 0.8, -0.45)
	_set_portal(false)


## Core is always the rolling orb. Each level adds one visible fairy part.
func _apply_evolution(level: int) -> void:
	_wings.visible = level >= 2
	_body_parts.visible = level >= 3
	var trail_on := level >= 4
	for node in _trail_nodes:
		node.visible = trail_on
	_halo.visible = level >= 5
	for node in _sparkles:
		node.visible = level >= 5
	var wing_scale := 1.0 + maxf(level - 2, 0) * 0.12
	_wings.scale = Vector3.ONE * wing_scale
	var ball_mat := _ball.material_override as StandardMaterial3D
	ball_mat.emission_energy_multiplier = 0.6 + level * 0.35
	ball_mat.albedo_color = BLUE.lerp(Color("e7f3ff"), (level - 1) * 0.12)


func _animate_fairy(delta: float) -> void:
	if _wings.visible:
		_wing_left.rotation.z = 0.5 + sin(_time * 7.5) * 0.32
		_wing_right.rotation.z = -_wing_left.rotation.z
	if _halo.visible:
		_halo.rotation.y += delta * 2.4
	for i in _sparkles.size():
		var phase := _time * 2.2 + i * 2.1
		_sparkles[i].position = Vector3(cos(phase) * 0.42, 0.42 + sin(phase * 1.7) * 0.12, sin(phase) * 0.42)
	if _trail_nodes.is_empty() or not _trail_nodes[0].visible:
		return
	var back := -_velocity
	back.y = 0.0
	if back.length_squared() > 0.01:
		_trail_dir = back.normalized()
	for i in _trail_nodes.size():
		_trail_nodes[i].position = _ball.position + _trail_dir * (0.28 + i * 0.2) + Vector3(0, 0.02 * i, 0)
		_trail_nodes[i].scale = Vector3.ONE * (1.6 - i * 0.3)


func _clear_level() -> void:
	_play(CLEAR)
	if _level >= LEVELS:
		_finished = true
		return
	_level += 1
	_collected = 0
	_checkpoint = 0
	_build_level(_level)
	_apply_evolution(_level)
	_respawn()


func _respawn() -> void:
	_ball.position = _tops[_checkpoint] + Vector3.UP * RADIUS
	_ball.rotation = Vector3.ZERO
	_aura.position = _ball.position
	_trail_dir = Vector3(0, 0, 1)
	_grounded = true
	_velocity = Vector3.ZERO


func _follow(weight: float) -> void:
	if not is_instance_valid(_camera):
		return
	var at := _ball.position + Vector3(3.7, 5.8, 7.0)
	_camera.position = _camera.position.lerp(at, weight)
	_camera.look_at(_ball.position + Vector3(0, 0, -2.5))


# --- Build ------------------------------------------------------------------------

func _build_platforms() -> void:
	for i in MAX_PLATFORMS:
		var base := MeshInstance3D.new()
		base.name = "Platform%d" % i
		var mesh := BoxMesh.new()
		mesh.size = Vector3(3.6, 0.32, 3.5)
		base.mesh = mesh
		base.material_override = _material(Color("233657"), false)
		base.hide()
		add_child(base)
		_platform_bases.append(base)
		_platform_meshes.append(mesh)
		var rim := MeshInstance3D.new()
		rim.name = "Rim%d" % i
		var rim_mesh := BoxMesh.new()
		rim_mesh.size = Vector3(3.7, 0.024, 3.6)
		rim.mesh = rim_mesh
		rim.material_override = _material(PINK if i % 2 else BLUE, true)
		rim.hide()
		add_child(rim)
		_platform_rims.append(rim)
		_rim_meshes.append(rim_mesh)


func _build_fragments() -> void:
	for i in MAX_FRAGMENTS:
		var gem := BoxMesh.new()
		gem.size = Vector3.ONE * 0.32
		var piece := _mesh(gem, Vector3.ZERO, GOLD, true)
		piece.name = "Fragment%d" % i
		piece.hide()
		_pieces.append(piece)


func _build_ball() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.radial_segments = 20
	sphere.rings = 9
	_ball = _mesh(sphere, Vector3.ZERO, BLUE, false)
	_ball.name = "Ball"
	var stripe := TorusMesh.new()
	stripe.inner_radius = 0.344
	stripe.outer_radius = 0.365
	stripe.rings = 24
	stripe.ring_segments = 7
	var band := _mesh(stripe, Vector3.ZERO, Color("bceeff"), true)
	band.reparent(_ball, false)
	_aura = Node3D.new()
	_aura.name = "Fairy"
	add_child(_aura)
	_build_wings()
	_build_body()
	_halo = _mesh(SphereMesh.new(), Vector3.ZERO, GOLD, true)
	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 0.28
	halo_mesh.outer_radius = 0.36
	halo_mesh.rings = 24
	halo_mesh.ring_segments = 6
	_halo.mesh = halo_mesh
	_halo.position = Vector3(0, 0.62, 0)
	_halo.rotation.x = PI * 0.5
	remove_child(_halo)
	_aura.add_child(_halo)
	for i in 3:
		var sparkle := _mesh(SphereMesh.new(), Vector3.ZERO, GOLD, true)
		var sparkle_mesh := SphereMesh.new()
		sparkle_mesh.radius = 0.045
		sparkle_mesh.height = 0.09
		sparkle_mesh.radial_segments = 6
		sparkle_mesh.rings = 3
		sparkle.mesh = sparkle_mesh
		remove_child(sparkle)
		_aura.add_child(sparkle)
		_sparkles.append(sparkle)
	for i in 4:
		var trail := _mesh(SphereMesh.new(), Vector3.ZERO, BLUE.lerp(PINK, i / 4.0), true)
		var trail_mesh := SphereMesh.new()
		trail_mesh.radius = 0.09
		trail_mesh.height = 0.18
		trail_mesh.radial_segments = 6
		trail_mesh.rings = 3
		trail.mesh = trail_mesh
		trail.hide()
		_trail_nodes.append(trail)


func _build_wings() -> void:
	_wings = Node3D.new()
	_wings.name = "Wings"
	_aura.add_child(_wings)
	_wing_left = _wing("WingL", -1.0)
	_wing_right = _wing("WingR", 1.0)


func _wing(node_name: String, side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = Vector3(side * 0.1, 0.1, -0.02)
	_wings.add_child(pivot)
	var wing := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.52, 0.035, 0.3)
	wing.mesh = mesh
	wing.position = Vector3(side * 0.28, 0.14, 0)
	wing.rotation.z = side * 0.25
	var material := _material(PINK, true)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.91, 0.4, 0.99, 0.72)
	material.emission_energy_multiplier = 0.9
	wing.material_override = material
	pivot.add_child(wing)
	return pivot


func _build_body() -> void:
	_body_parts = Node3D.new()
	_body_parts.name = "Body"
	_aura.add_child(_body_parts)
	var torso := _mesh_box(Vector3(0.2, 0.26, 0.16), Vector3(0, -0.4, 0), Color("f6d8ff"))
	_body_parts.add_child(torso)
	for side in [-1.0, 1.0]:
		var arm := _mesh_box(Vector3(0.07, 0.2, 0.07), Vector3(side * 0.15, -0.4, 0), Color("d8b4f8"))
		arm.rotation.z = side * 0.35
		_body_parts.add_child(arm)
	var skirt := _mesh_box(Vector3(0.3, 0.12, 0.24), Vector3(0, -0.57, 0), PINK)
	_body_parts.add_child(skirt)


func _build_scenery() -> void:
	var goal: Vector3 = Vector3(0, 1.95, -21.8)
	var portal_mesh := TorusMesh.new()
	portal_mesh.inner_radius = 0.59
	portal_mesh.outer_radius = 0.71
	_portal = _mesh(portal_mesh, goal + Vector3(0, 0.8, -0.45), PINK, true)
	_portal.name = "Portal"
	_portal.rotation.x = PI * 0.5
	for i in 12:
		var x := -5.1 if i % 2 == 0 else 6.5
		var z := 1.0 - i * 2.4
		var pillar := _box(Vector3(0.35, 1.3, 0.35), Vector3(x, -0.2, z), Color("233255"))
		pillar.name = "Pillar%d" % i
		_box(Vector3(0.36, 0.035, 0.36), Vector3(x, 0.46, z), Color("446caa"), true)


func _set_portal(open: bool) -> void:
	var portal := _portal as MeshInstance3D
	var mat := portal.material_override as StandardMaterial3D
	mat.albedo_color = GOLD if open else PINK.darkened(0.51)
	mat.emission = mat.albedo_color


func _mesh_box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	node.material_override = _material(color, true)
	return node


func _mesh(mesh: Mesh, at: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(color, glow)
	node.position = at
	add_child(node)
	return node


func _box(dimensions: Vector3, at: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _mesh(mesh, at, color, glow)


func _material(color: Color, glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.35
	mat.emission_enabled = glow
	mat.emission = color
	mat.emission_energy_multiplier = 0.7
	return mat


func _play(stream: AudioStream, pitch: float = 1.0) -> void:
	_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.play()
