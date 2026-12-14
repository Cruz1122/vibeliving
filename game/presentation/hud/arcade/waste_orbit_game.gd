extends Node3D
## Órbita Neón: fixed camera-relative controls through a 3D obstacle course.
## Five levels. The player orb evolves toward a fairy as levels are cleared:
## core, wings, a girl, a trail, and the full fairy. Every level is longer, the
## platforms are smaller and the gaps are wider. Level 2 adds a double jump
## and raises some platforms above a single jump. Level 3 adds a dash and
## puts walls with a hole between platforms. The sky and the gates are built
## once; step() only moves pooled nodes.

const JUMP := preload("res://game/presentation/hud/arcade/sounds/orbita/jump.wav")
const DOUBLE_JUMP := preload("res://game/presentation/hud/arcade/sounds/orbita/double_jump.wav")
const DASH := preload("res://game/presentation/hud/arcade/sounds/orbita/dash.wav")
const COLLECT := preload("res://game/presentation/hud/arcade/sounds/orbita/collect.wav")
const HIT := preload("res://game/presentation/hud/arcade/sounds/orbita/hurt.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/orbita/clear.wav")
const BLUE := Color("54ceff")
const PINK := Color("e965fc")
const GOLD := Color("ffdc52")
const RADIUS := 0.35
const LEVELS := 5
const MAX_PLATFORMS := 10
const MAX_FRAGMENTS := 9
const GATE_COUNT := 3
const JUMP_SPEED := 6.4
const GRAVITY := 15.5
const HIGH_RISE := 1.75
const DASH_SPEED := 9.0
const DASH_TIME := 0.14
const DASH_COOLDOWN := 0.55
const HOLE_HALF_X := 1.15
const WALL_FACE := 0.18
## Posts reach well below the hole so a fall cannot slip through the barrier.
const POST_BOTTOM := -2.6
const POST_TOP := 2.55
const HEADER_BOTTOM := 1.46
const HEADER_TOP := 1.82
const PLATFORM_THICK := 0.32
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
var _sky: Node3D
var _gates: Array[Node3D] = []
var _gate_half := PackedFloat32Array()
var _air_used := false
var _dash_time := 0.0
var _dash_cooldown := 0.0
var _dash_dir := Vector3(0, 0, -1)
var _wish := Vector3(0, 0, -1)
var _finale_ring: MeshInstance3D
var _finale_mat: StandardMaterial3D
var _finale_time := 0.0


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
	_gate_half.resize(GATE_COUNT)
	_build_platforms()
	_build_fragments()
	_build_ball()
	_build_scenery()
	_build_gates()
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


func restart() -> void:
	start(_camera)


func stop() -> void:
	_sound.stop()
	if is_instance_valid(_camera):
		_camera.environment = null
	hide()


func status() -> String:
	if _finished:
		return "Hada completa · Nivel %d/%d · R para reintentar" % [_level, LEVELS]
	return "Nivel %d/%d · %s · %s · %d/%d · Caídas %d" % [
		_level, LEVELS, STAGE_NAMES[_level - 1], _skill_name(), _collected, _fragment_count, _falls]


func jump() -> void:
	if _finished:
		return
	if _grounded:
		_grounded = false
		_air_used = false
		_velocity.y = JUMP_SPEED
		_play(JUMP)
	elif _level >= 2 and not _air_used:
		_air_used = true
		_grounded = false
		_velocity.y = JUMP_SPEED
		_play(DOUBLE_JUMP)


## Short burst through a gate. Locked until level 3. Uses the last move
## direction, or straight down the course when the orb is standing still.
func dash() -> bool:
	if _finished or _level < 3 or _dash_time > 0.0 or _dash_cooldown > 0.0:
		return false
	var dir := _wish
	if dir.length_squared() < 0.01:
		dir = Vector3(0, 0, -1)
	_dash_dir = dir.normalized()
	_dash_time = DASH_TIME
	_dash_cooldown = DASH_COOLDOWN
	_grounded = false
	_play(DASH)
	return true


func _skill_name() -> String:
	if _level >= 3:
		return "Dash"
	if _level >= 2:
		return "Doble salto"
	return "Salto"


func step(delta: float, direction: Vector2) -> void:
	if _finished:
		delta = minf(delta, 0.04)
		_time += delta
		_tick_finale(delta)
		_follow(minf(delta * 4.0, 1.0))
		return
	delta = minf(delta, 0.04)
	_time += delta
	var before := _ball.position
	var drive := Vector3(direction.x, 0, direction.y) * 5.4
	if direction.length_squared() > 0.04:
		_wish = Vector3(direction.x, 0, direction.y).normalized()
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
	if _dash_time > 0.0:
		_dash_time = maxf(_dash_time - delta, 0.0)
		_velocity.x = _dash_dir.x * DASH_SPEED
		_velocity.z = _dash_dir.z * DASH_SPEED
		_velocity.y -= GRAVITY * delta
	else:
		_velocity.x = move_toward(_velocity.x, drive.x, delta * 29)
		_velocity.z = move_toward(_velocity.z, drive.z, delta * 29)
		_velocity.y -= GRAVITY * delta
	_ball.position += _velocity * delta
	_grounded = false
	if _velocity.y <= 0.0 and _dash_time <= 0.0:
		for i in _platform_count:
			var top: Vector3 = _tops[i]
			var half: Vector2 = _halves[i]
			if before.y - RADIUS >= top.y - 0.02 and _ball.position.y - RADIUS <= top.y \
					and absf(_ball.position.x - top.x) <= half.x + 0.15 and absf(_ball.position.z - top.z) <= half.y + 0.15:
				_ball.position.y = top.y + RADIUS
				_velocity.y = 0
				_grounded = true
				_air_used = false
				_checkpoint = maxi(_checkpoint, i)
				break
	_bonk_underside(before)
	_solve_gates(before)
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
			_play(COLLECT)
			if _collected == _fragment_count:
				_set_portal(true)
	if _ball.position.y < -3.0:
		_falls += 1
		_respawn()
		_play(HIT)
	if _grounded and _collected == _fragment_count and _ball.position.distance_to(_portal.position) < 0.91:
		_clear_level()
	_sky.rotation.y += delta * 0.05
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
	for gate in _gates:
		gate.hide()
	var at := Vector3.ZERO
	var gate_i := 0
	var footprint_scale := maxf(3.6 - level * 0.18, 2.35)
	for i in MAX_PLATFORMS:
		if i >= _platform_count:
			_platform_bases[i].hide()
			_platform_rims[i].hide()
			continue
		if i > 0:
			var gated := level >= 3 and (i == 3 or i == 6) and gate_i < GATE_COUNT
			var high := level >= 2 and i % 2 == 0 and not gated
			var previous := at
			at.z -= 3.85 if gated else (3.15 + level * 0.24)
			at.x = clampf(sin(i * 1.9 + level * 0.6) * (0.8 + i * 0.08), -2.05, 2.05)
			at.y += HIGH_RISE if high else (0.22 + level * 0.03)
			if gated:
				_place_gate(gate_i, previous, at)
				gate_i += 1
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
	_wings.position = Vector3(0, 0.2 if level >= 3 else 0.0, 0.04)
	_ball.scale = Vector3.ONE if level < 3 else Vector3.ONE * 0.36
	var ball_mat := _ball.material_override as StandardMaterial3D
	ball_mat.emission_energy_multiplier = 0.45 if level >= 3 else 0.6 + level * 0.35
	ball_mat.albedo_color = PINK.lerp(Color("ffd6f4"), 0.45) if level >= 3 else BLUE.lerp(Color("e7f3ff"), (level - 1) * 0.12)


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
		_finale_time = 0.0
		_tick_finale(0.0)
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
	_air_used = false
	_dash_time = 0.0
	_dash_cooldown = 0.0
	_wish = Vector3(0, 0, -1)
	_aura.rotation = Vector3.ZERO
	_finale_time = 0.0
	if _finale_ring != null:
		_finale_ring.hide()


## The finished girl rises, turns, and opens a ring of light. Nodes already exist.
func _tick_finale(delta: float) -> void:
	_finale_time += delta
	var rise := minf(_finale_time, 1.15) * 1.25
	_aura.position = _ball.position + Vector3(0, rise, 0)
	_aura.rotation.y += delta * 1.15
	var flap := sin(_finale_time * 5.5) * 0.16
	_wing_left.rotation.z = 0.95 + flap
	_wing_right.rotation.z = -0.95 - flap
	_halo.rotation.y += delta * 3.2
	for i in _sparkles.size():
		var phase := _finale_time * 2.4 + i * 2.1
		var radius := 0.55 + i * 0.12
		_sparkles[i].position = Vector3(cos(phase) * radius, 0.55 + sin(phase * 1.4) * 0.18, sin(phase) * radius)
	var span := minf(0.4 + _finale_time * 1.7, 2.0)
	_finale_ring.scale = Vector3(span, span, span)
	_finale_ring.position = _aura.position + Vector3(0, 0.15, 0)
	_finale_ring.visible = true
	var alpha := clampf(1.15 - _finale_time * 0.28, 0.18, 0.9)
	_finale_mat.albedo_color.a = alpha


func _follow(weight: float) -> void:
	if not is_instance_valid(_camera):
		return
	var focus := _ball.position
	var offset := Vector3(3.7, 5.8, 7.0)
	if _finished:
		focus.y += minf(_finale_time, 1.15) * 1.25
		offset = Vector3(2.6, 3.4, 5.4)
	var at := focus + offset
	_camera.position = _camera.position.lerp(at, weight)
	_camera.look_at(focus + Vector3(0, 0.2 if _finished else 0.0, -2.5))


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
	_halo.position = Vector3(0, 0.9, 0)
	_halo.rotation.x = PI * 0.5
	remove_child(_halo)
	_aura.add_child(_halo)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 0.8
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 6
	_finale_ring = _mesh(ring_mesh, Vector3.ZERO, GOLD, true)
	_finale_ring.name = "FinaleRing"
	_finale_ring.rotation.x = PI * 0.5
	_finale_mat = _finale_ring.material_override as StandardMaterial3D
	_finale_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_finale_mat.albedo_color = Color(1.0, 0.86, 0.45, 0.0)
	_finale_ring.hide()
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
	pivot.position = Vector3(side * 0.12, 0.16, 0.02)
	_wings.add_child(pivot)
	_wing_panel(pivot, side, Vector3(0.62, 0.03, 0.34), Vector3(side * 0.34, 0.16, 0), Color(0.91, 0.45, 1.0, 0.78))
	_wing_panel(pivot, side, Vector3(0.42, 0.025, 0.26), Vector3(side * 0.28, -0.02, 0.02), Color(0.55, 0.78, 1.0, 0.7))
	return pivot


func _wing_panel(pivot: Node3D, side: float, size: Vector3, at: Vector3, color: Color) -> void:
	var wing := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	wing.mesh = mesh
	wing.position = at
	wing.rotation.z = side * 0.22
	var material := _material(color, true)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_energy_multiplier = 0.85
	wing.material_override = material
	pivot.add_child(wing)


## From level 3 the orb shrinks into a core and this rig is the girl:
## dress, hair, face and limbs. Feet sit on the platform.
func _build_body() -> void:
	_body_parts = Node3D.new()
	_body_parts.name = "Body"
	_aura.add_child(_body_parts)
	var skin := Color("f6d0c4")
	var hair := Color("c44ec4")
	for side: float in [-1.0, 1.0]:
		var leg := _mesh_box(Vector3(0.07, 0.2, 0.07), Vector3(side * 0.06, -0.24, 0), skin)
		_body_parts.add_child(leg)
		var shoe := _mesh_box(Vector3(0.08, 0.05, 0.11), Vector3(side * 0.06, -0.34, -0.02), Color("f4f7ff"))
		_body_parts.add_child(shoe)
		var arm := _mesh_box(Vector3(0.055, 0.18, 0.055), Vector3(side * 0.16, 0.02, 0), skin)
		arm.rotation.z = side * 0.35
		_body_parts.add_child(arm)
	var skirt := _mesh_box(Vector3(0.32, 0.16, 0.26), Vector3(0, -0.1, 0), PINK)
	_body_parts.add_child(skirt)
	var dress := _mesh_box(Vector3(0.2, 0.22, 0.14), Vector3(0, 0.08, 0), Color("f6d8ff"))
	_body_parts.add_child(dress)
	_girl_sphere(_body_parts, 0.15, Vector3(0, 0.36, 0), skin)
	var bangs := _mesh_box(Vector3(0.28, 0.1, 0.26), Vector3(0, 0.46, 0.01), hair)
	_body_parts.add_child(bangs)
	var locks := _mesh_box(Vector3(0.3, 0.22, 0.16), Vector3(0, 0.3, 0.06), hair)
	_body_parts.add_child(locks)
	for side: float in [-1.0, 1.0]:
		var eye := _mesh_box(Vector3(0.045, 0.05, 0.02), Vector3(side * 0.055, 0.37, -0.13), Color("2a2140"))
		_body_parts.add_child(eye)
	var smile := _mesh_box(Vector3(0.07, 0.02, 0.02), Vector3(0, 0.29, -0.14), Color("e07a8a"))
	_body_parts.add_child(smile)


func _girl_sphere(parent: Node3D, radius: float, at: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	var node := _mesh(mesh, at, color, false)
	node.reparent(parent, false)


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
	_build_space_set()


## Planet, moon, stars, rings, beacons and a station. All static except the
## sky root, which step() rotates.
func _build_space_set() -> void:
	var void_floor := _box(Vector3(70.0, 0.15, 80.0), Vector3(0, -7.5, -18), Color("070814"))
	void_floor.name = "Void"
	_sky = Node3D.new()
	_sky.name = "Sky"
	add_child(_sky)
	var planet_mesh := SphereMesh.new()
	planet_mesh.radius = 3.6
	planet_mesh.height = 7.2
	planet_mesh.radial_segments = 28
	planet_mesh.rings = 14
	var planet := _mesh(planet_mesh, Vector3(-6.5, 7.2, -20.0), Color("6a4ad8"), true)
	planet.name = "Planet"
	planet.reparent(_sky, false)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 4.4
	ring_mesh.outer_radius = 5.5
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 8
	var ring := _mesh(ring_mesh, planet.position, Color("54ceff"), true)
	ring.name = "PlanetRing"
	ring.rotation = Vector3(1.05, 0.4, 0.2)
	ring.reparent(_sky, false)
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 1.15
	moon_mesh.height = 2.3
	moon_mesh.radial_segments = 18
	moon_mesh.rings = 10
	var moon := _mesh(moon_mesh, Vector3(7.5, 6.4, -28.0), Color("d7e4ff"), true)
	moon.name = "Moon"
	moon.reparent(_sky, false)
	for i in 22:
		var star_mesh := SphereMesh.new()
		var radius := 0.05 + float(i % 3) * 0.025
		star_mesh.radius = radius
		star_mesh.height = radius * 2.0
		star_mesh.radial_segments = 6
		star_mesh.rings = 3
		var star := _mesh(star_mesh, Vector3(sin(i * 2.4) * 16.0, 5.5 + float(i % 6) * 1.7, 6.0 - i * 2.15), GOLD if i % 4 == 0 else BLUE, true)
		star.reparent(_sky, false)
	for i in 3:
		var cloud_mesh := SphereMesh.new()
		cloud_mesh.radius = 5.5 + i * 1.4
		cloud_mesh.height = cloud_mesh.radius * 2.0
		cloud_mesh.radial_segments = 16
		cloud_mesh.rings = 8
		var cloud := _mesh(cloud_mesh, Vector3(-6.0 + i * 8.0, 4.0, -10.0 - i * 12.0), PINK if i == 1 else BLUE, true)
		var cloud_mat := cloud.material_override as StandardMaterial3D
		cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cloud_mat.albedo_color.a = 0.08
		cloud_mat.emission_energy_multiplier = 0.25
		cloud.name = "Nebula%d" % i
	for i in 5:
		var hoop_mesh := TorusMesh.new()
		hoop_mesh.inner_radius = 1.55
		hoop_mesh.outer_radius = 1.72
		hoop_mesh.rings = 20
		hoop_mesh.ring_segments = 6
		var side := -1.0 if i % 2 == 0 else 1.0
		var hoop := _mesh(hoop_mesh, Vector3(side * 5.4, 1.6 + i * 0.35, -4.0 - i * 7.5), PINK if i % 2 == 0 else BLUE, true)
		hoop.name = "Hoop%d" % i
		hoop.rotation = Vector3(0.15, side * 0.4, PI * 0.5)
	for i in 8:
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * 4.3, 0.4, 2.0 - i * 4.6)
		var post := _box(Vector3(0.12, 1.6, 0.12), at, Color("1c2744"))
		post.name = "Beacon%d" % i
		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = 0.16
		lamp_mesh.height = 0.32
		lamp_mesh.radial_segments = 8
		lamp_mesh.rings = 4
		_mesh(lamp_mesh, at + Vector3(0, 0.95, 0), GOLD if i % 2 == 0 else PINK, true)
	for i in 8:
		var rock_at := Vector3(sin(i * 1.7) * 9.5, 1.2 + float(i % 3) * 1.4, 3.0 - i * 5.2)
		var rock := _rock(rock_at, 0.35 + float(i % 3) * 0.12, Color("3a4258"))
		rock.name = "Debris%d" % i
	var station := _box(Vector3(2.4, 0.55, 0.7), Vector3(11.5, 3.4, -16.0), Color("2a334c"))
	station.name = "Station"
	_box(Vector3(3.2, 0.06, 0.9), Vector3(11.5, 3.85, -16.0), Color("7d8cff"), true)
	_box(Vector3(0.35, 0.35, 0.35), Vector3(10.2, 3.7, -16.0), PINK, true)
	var dish_mesh := TorusMesh.new()
	dish_mesh.inner_radius = 0.05
	dish_mesh.outer_radius = 0.42
	dish_mesh.rings = 12
	dish_mesh.ring_segments = 6
	var dish := _mesh(dish_mesh, Vector3(12.8, 4.15, -16.0), BLUE, true)
	dish.rotation.x = 0.8


func _build_gates() -> void:
	for i in GATE_COUNT:
		var gate := Node3D.new()
		gate.name = "Gate%d" % i
		add_child(gate)
		_gate_piece(gate, Vector3(0.5, 3.3, 0.22), Vector3(-1.45, 0.85, 0), Color("243456"))
		_gate_piece(gate, Vector3(0.5, 3.3, 0.22), Vector3(1.45, 0.85, 0), Color("243456"))
		_gate_piece(gate, Vector3(3.4, 0.32, 0.22), Vector3(0, 1.62, 0), PINK)
		gate.hide()
		_gates.append(gate)


func _gate_piece(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var piece := _box(size, at, color, true)
	piece.reparent(parent, false)


## The wall sits on the gap between the two platforms and spans both of them,
## with the opening at rolling height on the platform you leave.
func _place_gate(index: int, from: Vector3, to: Vector3) -> void:
	var gate := _gates[index]
	var half := maxf(absf(to.x - from.x) * 0.5 + 1.85, 2.2)
	_gate_half[index] = half
	gate.position = Vector3((from.x + to.x) * 0.5, from.y + RADIUS, (from.z + to.z) * 0.5)
	_fit_gate(gate, half)
	gate.show()


func _fit_gate(gate: Node3D, half: float) -> void:
	var post_w := maxf(half - HOLE_HALF_X, 0.45)
	var post_h := POST_TOP - POST_BOTTOM
	var post_y := (POST_TOP + POST_BOTTOM) * 0.5
	_resize_gate_piece(gate.get_child(0), Vector3(post_w, post_h, 0.28), Vector3(-(HOLE_HALF_X + post_w * 0.5), post_y, 0.0))
	_resize_gate_piece(gate.get_child(1), Vector3(post_w, post_h, 0.28), Vector3(HOLE_HALF_X + post_w * 0.5, post_y, 0.0))
	_resize_gate_piece(gate.get_child(2), Vector3(half * 2.0, HEADER_TOP - HEADER_BOTTOM, 0.28), Vector3(0.0, (HEADER_TOP + HEADER_BOTTOM) * 0.5, 0.0))


func _resize_gate_piece(node: Node, size: Vector3, at: Vector3) -> void:
	var piece := node as MeshInstance3D
	var mesh := piece.mesh as BoxMesh
	mesh.size = size
	piece.position = at


## Rising into a platform stops on its underside instead of passing through.
func _bonk_underside(before: Vector3) -> void:
	if _velocity.y <= 0.0:
		return
	for i in _platform_count:
		var top: Vector3 = _tops[i]
		var half: Vector2 = _halves[i]
		var bottom := top.y - PLATFORM_THICK
		if before.y + RADIUS > bottom + 0.02 or _ball.position.y + RADIUS < bottom:
			continue
		if absf(_ball.position.x - top.x) > half.x or absf(_ball.position.z - top.z) > half.y:
			continue
		_ball.position.y = bottom - RADIUS
		_velocity.y = 0.0
		return


## Posts and the lintel stop the orb. The opening is the only way through,
## and a fall beside a post slides down the post instead of clipping through it.
func _solve_gates(before: Vector3) -> void:
	var after := _ball.position
	for i in _gates.size():
		var gate := _gates[i]
		if not gate.visible:
			continue
		var hole := gate.position
		var dz := after.z - before.z
		var crossed := absf(dz) > 0.0001 and (before.z - hole.z) * (after.z - hole.z) <= 0.0
		var touching := absf(after.z - hole.z) <= WALL_FACE + RADIUS
		if not crossed and not touching:
			continue
		var sample := after
		if crossed:
			sample = before.lerp(after, (hole.z - before.z) / dz)
		if not _gate_hits(i, sample.x - hole.x, sample.y - hole.y):
			continue
		var side := 1.0 if before.z >= hole.z else -1.0
		after.z = hole.z + side * (WALL_FACE + RADIUS)
		_ball.position = after
		_velocity.z = 0.0
		_dash_time = 0.0
		return


func _gate_hits(index: int, x: float, y: float) -> bool:
	var half := _gate_half[index] + RADIUS
	var post_y0 := POST_BOTTOM - RADIUS
	var post_y1 := POST_TOP + RADIUS
	var left := x >= -half and x <= -HOLE_HALF_X + RADIUS and y >= post_y0 and y <= post_y1
	var right := x >= HOLE_HALF_X - RADIUS and x <= half and y >= post_y0 and y <= post_y1
	var header := absf(x) <= half and y >= HEADER_BOTTOM - RADIUS and y <= HEADER_TOP + RADIUS
	return left or right or header


## Lumpy rock parented to this node. Used for the distant debris.
func _rock(at: Vector3, scale: float, color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Rock"
	root.position = at
	add_child(root)
	var body := _box(Vector3(0.9, 0.7, 0.8) * scale, Vector3.ZERO, color)
	body.reparent(root, false)
	var lump := _box(Vector3(0.45, 0.4, 0.5) * scale, Vector3(0.28, 0.12, -0.1) * scale, color.lightened(0.12))
	lump.reparent(root, false)
	var chip := _box(Vector3(0.32, 0.28, 0.34) * scale, Vector3(-0.22, -0.08, 0.16) * scale, color.darkened(0.15))
	chip.reparent(root, false)
	return root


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
