extends Node3D
## Pulso Verde: fixed-camera isometric 3D arena. A low-poly hero holds the centre
## while the pulse fires by itself at the nearest enemy. Five waves, one random
## power-up after each cleared wave.
##
## The public API is the one waste_station_screen.gd calls on the other
## cartridges: start(camera), stop(), status(), step(delta, direction) and
## jump(). Everything the step loop touches is pooled: no node, mesh, material
## or array is created while the arena is running.

const PULSE := preload("res://game/presentation/hud/arcade/sounds/arcade_pulse.wav")
const HIT := preload("res://game/presentation/hud/arcade/sounds/arcade_hit.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/arcade_clear.wav")
const JUMP := preload("res://game/presentation/hud/arcade/sounds/arcade_jump.wav")

const LEVELS := 5
const MAX_HEALTH := 5
const ENEMY_CAP := 18
const SHOT_CAP := 24
const ARENA_HALF := 5.2
const BASE_FIRE_COOLDOWN := 0.42
const FIRE_COOLDOWN_MIN := 0.16
const BASE_MOVE_SPEED := 3.3
const MOVE_SPEED_MAX := 5.4
const DAMAGE_MAX := 3
const SHOT_SPEED := 9.0
const SHOT_LIFE := 0.9
const DASH_SECONDS := 0.18
const DASH_COOLDOWN := 0.75
const CAMERA_POS := Vector3(8.0, 9.0, 8.0)
const CAMERA_TARGET := Vector3(0.0, 0.35, 0.0)
const CAMERA_SIZE := 12.4
## Kills needed to clear each wave.
const QUOTAS: Array[int] = [6, 8, 10, 12, 14]
const POWER_NAMES: Array[String] = ["Daño", "Cadencia", "Velocidad", "Curación"]

const FLOOR := Color("0b1c18")
const GRID := Color("173b2d")
const EDGE := Color("59e08a")
const HERO := Color("8df0a0")
const HERO_DARK := Color("2d6b4a")
const VISOR := Color("d8ffd1")
const ENEMY_COLORS: Array[Color] = [Color("4f7f58"), Color("7a4f88"), Color("8a5a3c"), Color("4f6f88"), Color("8a3d52")]

var health: int = MAX_HEALTH
var result: String = ""
var _level: int = 1
var _level_kills: int = 0
var _spawn_total: int = 0
var _power_ups: int = 0
var _last_power_up: String = ""
var _damage: int = 1
var _fire_cooldown: float = BASE_FIRE_COOLDOWN
var _move_speed: float = BASE_MOVE_SPEED
var _victory: bool = false

var _camera: Camera3D
var _environment := Environment.new()
var _sun: DirectionalLight3D
var _right := Vector3.ZERO
var _forward := Vector3.ZERO
var _hero: Node3D
var _hero_body: Node3D
var _aura: MeshInstance3D
var _enemy_nodes: Array[MeshInstance3D] = []
var _enemy_pos := PackedVector3Array()
var _enemy_hp := PackedInt32Array()
var _enemy_speed := PackedFloat32Array()
var _enemy_active := PackedByteArray()
var _shot_nodes: Array[MeshInstance3D] = []
var _shot_pos := PackedVector3Array()
var _shot_dir := PackedVector3Array()
var _shot_life := PackedFloat32Array()
var _shot_active := PackedByteArray()
var _enemy_materials: Array[StandardMaterial3D] = []
var _shot_material: StandardMaterial3D
var _sound := AudioStreamPlayer.new()
var _rng := RandomNumberGenerator.new()

var _move := Vector3.ZERO
var _facing := Vector3(0, 0, -1)
var _spawn_timer := 0.0
var _attack_timer := 0.0
var _invincible := 0.0
var _dash_timer := 0.0
var _dash_cooldown := 0.0
var _time := 0.0
var _hit_flash := 0.0


func _ready() -> void:
	_rng.randomize()
	_build_environment()
	_build_arena()
	_build_hero()
	_build_pools()
	_sound.volume_db = -11.0
	add_child(_sound)
	hide()


# --- Public API -------------------------------------------------------------------

func start(camera: Camera3D) -> void:
	_camera = camera
	_right = Vector3.ZERO
	_forward = Vector3.ZERO
	if is_instance_valid(_camera):
		_camera.environment = _environment
	_lock_camera()
	_level = 1
	_level_kills = 0
	_spawn_total = 0
	_power_ups = 0
	_last_power_up = ""
	_damage = 1
	_fire_cooldown = BASE_FIRE_COOLDOWN
	_move_speed = BASE_MOVE_SPEED
	health = MAX_HEALTH
	_victory = false
	result = ""
	_time = 0.0
	_hit_flash = 0.0
	_dash_timer = 0.0
	_dash_cooldown = 0.0
	for i in ENEMY_CAP:
		_enemy_active[i] = 0
		_enemy_nodes[i].hide()
	for i in SHOT_CAP:
		_shot_active[i] = 0
		_shot_nodes[i].hide()
	_reset_wave()
	show()


func stop() -> void:
	_sound.stop()
	if is_instance_valid(_camera):
		_camera.environment = null
	hide()


func status() -> String:
	if _victory:
		return "Arena conquistada · Nivel %d/%d · R para reiniciar" % [_level, LEVELS]
	if not result.is_empty():
		return "%s · Nivel %d/%d · R para reintentar" % [result, _level, LEVELS]
	var line := "Nivel %d/%d · Oleada %d/%d · Vida %d · Mejoras %d" % [
		_level, LEVELS, mini(_level_kills, quota()), quota(), health, _power_ups]
	if not _last_power_up.is_empty():
		line += " · %s" % _last_power_up
	return line


func step(delta: float, direction: Vector2) -> void:
	_lock_camera()
	if _victory or not result.is_empty():
		return
	delta = minf(delta, 0.04)
	_time += delta
	_hit_flash = maxf(_hit_flash - delta, 0.0)
	_invincible = maxf(_invincible - delta, 0.0)
	_dash_timer = maxf(_dash_timer - delta, 0.0)
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
	_move = _screen_to_ground(direction)
	if _move.length_squared() > 0.01:
		_facing = _move
	var speed := _move_speed * (2.2 if _dash_timer > 0.0 else 1.0)
	_hero.position += _move * speed * delta
	_hero.position.x = clampf(_hero.position.x, -ARENA_HALF, ARENA_HALF)
	_hero.position.z = clampf(_hero.position.z, -ARENA_HALF, ARENA_HALF)
	_hero_body.position.y = absf(sin(_time * 10.0)) * 0.045
	_hero_body.rotation.y = lerp_angle(_hero_body.rotation.y, atan2(_facing.x, _facing.z), delta * 12.0)
	_aura.scale = Vector3(1.0, 0.45, 1.0) * (1.0 + 0.3 * _hit_flash)
	_enemy_spawning(delta)
	_auto_attack(delta)
	_advance_shots(delta)
	_advance_enemies(delta)
	if result.is_empty() and _level_kills >= quota() and not _victory:
		_complete_level()


func jump() -> void:
	if _victory or not result.is_empty() or _dash_cooldown > 0.0:
		return
	_dash_timer = DASH_SECONDS
	_dash_cooldown = DASH_COOLDOWN
	_play(JUMP, 1.25)


## Level reached (1-5), kills inside it, and the power-ups collected.
func get_level() -> int:
	return _level


func get_power_ups() -> int:
	return _power_ups


func get_health() -> int:
	return health


func get_damage() -> int:
	return _damage


func get_fire_cooldown() -> float:
	return _fire_cooldown


func get_move_speed() -> float:
	return _move_speed


func get_enemy_cap() -> int:
	return ENEMY_CAP


func get_shot_cap() -> int:
	return SHOT_CAP


func get_active_enemies() -> int:
	var total := 0
	for i in ENEMY_CAP:
		total += _enemy_active[i]
	return total


func get_spawned_enemies() -> int:
	return _spawn_total


func get_active_shots() -> int:
	var total := 0
	for i in SHOT_CAP:
		total += _shot_active[i]
	return total


func is_victory() -> bool:
	return _victory


func quota() -> int:
	return QUOTAS[clampi(_level - 1, 0, LEVELS - 1)]


# --- Simulation -------------------------------------------------------------------

func _screen_to_ground(direction: Vector2) -> Vector3:
	if _right.length_squared() < 0.5:
		return Vector3(direction.x + direction.y, 0.0, -direction.x + direction.y).normalized()
	var mapped := _right * direction.x - _forward * direction.y
	if mapped.length_squared() > 1.0:
		mapped = mapped.normalized()
	return mapped


## Restores the fixed isometric camera if the shared screen moved it (for example a
## second set_session_active(true), which refreshes the showroom camera).
func _lock_camera() -> void:
	if not is_instance_valid(_camera):
		return
	var moved := _camera.position.distance_squared_to(CAMERA_POS) > 0.0001
	if moved:
		_camera.position = CAMERA_POS
		_camera.look_at(CAMERA_TARGET)
	if _camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = CAMERA_SIZE
	if moved or _right.length_squared() < 0.5:
		var basis := _camera.global_transform.basis
		_right = Vector3(basis.x.x, 0.0, basis.x.z).normalized()
		_forward = Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()


func _enemy_spawning(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return
	_spawn_timer = maxf(0.18, 0.72 - _level * 0.09)
	var active := 0
	for i in ENEMY_CAP:
		active += _enemy_active[i]
	if active >= ENEMY_CAP:
		return
	var edge := _rng.randi_range(0, 3)
	var along := _rng.randf_range(-ARENA_HALF + 0.4, ARENA_HALF - 0.4)
	var at := Vector3.ZERO
	match edge:
		0: at = Vector3(along, 0.0, -ARENA_HALF - 0.3)
		1: at = Vector3(along, 0.0, ARENA_HALF + 0.3)
		2: at = Vector3(-ARENA_HALF - 0.3, 0.0, along)
		_: at = Vector3(ARENA_HALF + 0.3, 0.0, along)
	_spawn_enemy(at, 1 + (_level - 1) / 2, 1.15 + _level * 0.2)


func _spawn_enemy(at: Vector3, hp: int, speed: float) -> int:
	at.y = 0.31
	for i in ENEMY_CAP:
		if _enemy_active[i] == 1:
			continue
		_enemy_active[i] = 1
		_enemy_pos[i] = at
		_enemy_hp[i] = hp
		_enemy_speed[i] = speed
		_enemy_nodes[i].position = at
		_enemy_nodes[i].visible = true
		_enemy_nodes[i].material_override = _enemy_materials[clampi(_level - 1, 0, ENEMY_COLORS.size() - 1)]
		_spawn_total += 1
		return i
	return -1


func _auto_attack(delta: float) -> void:
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return
	var nearest := -1
	var best := 1.0e9
	for i in ENEMY_CAP:
		if _enemy_active[i] == 0:
			continue
		var distance := _enemy_pos[i].distance_squared_to(_hero.position)
		if distance < best:
			best = distance
			nearest = i
	if nearest < 0:
		return
	var direction := (_enemy_pos[nearest] - _hero.position)
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	direction = direction.normalized()
	for i in SHOT_CAP:
		if _shot_active[i] == 1:
			continue
		_shot_active[i] = 1
		_shot_pos[i] = _hero.position + direction * 0.42 + Vector3(0.0, 0.62, 0.0)
		_shot_dir[i] = direction
		_shot_life[i] = SHOT_LIFE
		_shot_nodes[i].position = _shot_pos[i]
		_shot_nodes[i].visible = true
		_attack_timer = _fire_cooldown
		_play(PULSE, 1.2)
		return


func _advance_shots(delta: float) -> void:
	for i in SHOT_CAP:
		if _shot_active[i] == 0:
			continue
		_shot_life[i] -= delta
		if _shot_life[i] <= 0.0:
			_deactivate_shot(i)
			continue
		_shot_pos[i] += _shot_dir[i] * SHOT_SPEED * delta
		_shot_nodes[i].position = _shot_pos[i]
		if absf(_shot_pos[i].x) > ARENA_HALF + 1.2 or absf(_shot_pos[i].z) > ARENA_HALF + 1.2:
			_deactivate_shot(i)
			continue
		for e in ENEMY_CAP:
			if _enemy_active[e] == 0:
				continue
			var dx := _shot_pos[i].x - _enemy_pos[e].x
			var dz := _shot_pos[i].z - _enemy_pos[e].z
			if dx * dx + dz * dz < 0.16:
				_enemy_hp[e] -= _damage
				if _enemy_hp[e] <= 0:
					_enemy_active[e] = 0
					_enemy_nodes[e].hide()
					_level_kills += 1
				_deactivate_shot(i)
				break


func _deactivate_shot(index: int) -> void:
	_shot_active[index] = 0
	_shot_nodes[index].hide()


func _advance_enemies(delta: float) -> void:
	for i in ENEMY_CAP:
		if _enemy_active[i] == 0:
			continue
		var goal := _hero.position - _enemy_pos[i]
		goal.y = 0.0
		var distance := goal.length()
		if distance > 0.001:
			_enemy_pos[i] += goal / distance * _enemy_speed[i] * delta
		_enemy_nodes[i].position = _enemy_pos[i]
		if distance < 0.58 and _invincible <= 0.0:
			_enemy_active[i] = 0
			_enemy_nodes[i].hide()
			health -= 1
			_invincible = 1.05
			_hit_flash = 0.45
			_play(HIT)
			if health <= 0:
				result = "El pulso se apagó"
				return


func _complete_level() -> void:
	_gain_power_up()
	_play(CLEAR, 1.0)
	if _level >= LEVELS:
		_victory = true
		return
	_level += 1
	_level_kills = 0
	for i in ENEMY_CAP:
		_enemy_active[i] = 0
		_enemy_nodes[i].hide()
	for i in SHOT_CAP:
		_shot_active[i] = 0
		_shot_nodes[i].hide()
	_hero.position = Vector3.ZERO
	_reset_wave()


func _gain_power_up() -> void:
	var pick := _rng.randi_range(0, 3)
	match pick:
		0: _damage = mini(_damage + 1, DAMAGE_MAX)
		1: _fire_cooldown = maxf(_fire_cooldown - 0.06, FIRE_COOLDOWN_MIN)
		2: _move_speed = minf(_move_speed + 0.4, MOVE_SPEED_MAX)
		_: health = mini(health + 2, MAX_HEALTH)
	_last_power_up = POWER_NAMES[pick]
	_power_ups += 1


func _reset_wave() -> void:
	_spawn_timer = 0.35
	_attack_timer = 0.0
	_invincible = 0.0
	_hero.position = Vector3.ZERO
	_hero_body.position.y = 0.0


# --- Build ------------------------------------------------------------------------

func _build_environment() -> void:
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("081411")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("8fe6b2")
	_environment.ambient_light_energy = 0.55
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-54, 38, 0)
	_sun.light_color = Color("d8ffe6")
	_sun.light_energy = 1.2
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 22.0
	add_child(_sun)


func _build_arena() -> void:
	_box(Vector3(ARENA_HALF * 2.0 + 2.4, 0.2, ARENA_HALF * 2.0 + 2.4), Vector3(0, -0.11, 0), FLOOR, false)
	for k in range(-4, 5):
		var offset := k * 1.24
		_box(Vector3(0.035, 0.012, ARENA_HALF * 2.0), Vector3(offset, 0.003, 0), GRID, false)
		_box(Vector3(ARENA_HALF * 2.0, 0.012, 0.035), Vector3(0, 0.003, offset), GRID, false)
	for side in [-1.0, 1.0]:
		_box(Vector3(ARENA_HALF * 2.0 + 0.2, 0.05, 0.08), Vector3(0, 0.02, side * ARENA_HALF), EDGE, true)
		_box(Vector3(0.08, 0.05, ARENA_HALF * 2.0 + 0.2), Vector3(side * ARENA_HALF, 0.02, 0), EDGE, true)
	# Low-poly stands around the arena keep the silhouette readable.
	for k in 4:
		var angle := TAU * k / 4.0 + PI * 0.25
		_box(Vector3(0.6, 1.4 + k * 0.18, 0.6), Vector3(cos(angle) * 7.3, 0.6, sin(angle) * 7.3), Color("142822"), false)


func _build_hero() -> void:
	_hero = Node3D.new()
	_hero.name = "Hero"
	add_child(_hero)
	_hero_body = Node3D.new()
	_hero_body.name = "Body"
	_hero.add_child(_hero_body)
	var torso := _mesh_box(Vector3(0.42, 0.5, 0.32), Vector3(0, 0.48, 0), HERO)
	_hero_body.add_child(torso)
	var skirt := _mesh_box(Vector3(0.52, 0.16, 0.42), Vector3(0, 0.22, 0), HERO_DARK)
	_hero_body.add_child(skirt)
	var head := _mesh_sphere(0.17, Vector3(0, 0.87, 0), HERO_DARK)
	_hero_body.add_child(head)
	var visor := _mesh_box(Vector3(0.28, 0.06, 0.04), Vector3(0, 0.89, 0.15), VISOR)
	_hero_body.add_child(visor)
	for side in [-1.0, 1.0]:
		var shoulder := _mesh_box(Vector3(0.16, 0.16, 0.2), Vector3(side * 0.3, 0.6, 0), HERO)
		_hero_body.add_child(shoulder)
	var core := _mesh_sphere(0.07, Vector3(0, 0.52, 0.19), EDGE)
	_hero_body.add_child(core)
	_aura = _mesh_sphere(0.55, Vector3(0, 0.55, 0), EDGE)
	_aura.name = "Aura"
	_aura.scale = Vector3(1.0, 0.45, 1.0)
	var aura_mat := _aura.material_override as StandardMaterial3D
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.albedo_color = Color(0.35, 0.88, 0.54, 0.16)
	aura_mat.emission_energy_multiplier = 0.4
	_hero.add_child(_aura)


func _build_pools() -> void:
	_enemy_pos.resize(ENEMY_CAP)
	_enemy_hp.resize(ENEMY_CAP)
	_enemy_speed.resize(ENEMY_CAP)
	_enemy_active.resize(ENEMY_CAP)
	for k in ENEMY_COLORS.size():
		var material := _material(ENEMY_COLORS[k], true)
		material.emission_energy_multiplier = 0.25
		_enemy_materials.append(material)
	var enemy_mesh := CylinderMesh.new()
	enemy_mesh.top_radius = 0.12
	enemy_mesh.bottom_radius = 0.34
	enemy_mesh.height = 0.62
	enemy_mesh.radial_segments = 5
	enemy_mesh.rings = 1
	for i in ENEMY_CAP:
		var node := MeshInstance3D.new()
		node.name = "Enemy%d" % i
		node.mesh = enemy_mesh
		node.position = Vector3(0, 0.31, 0)
		node.material_override = _enemy_materials[0]
		node.hide()
		add_child(node)
		_enemy_nodes.append(node)
	_shot_pos.resize(SHOT_CAP)
	_shot_dir.resize(SHOT_CAP)
	_shot_life.resize(SHOT_CAP)
	_shot_active.resize(SHOT_CAP)
	_shot_material = _material(VISOR, true)
	_shot_material.emission_energy_multiplier = 1.6
	var shot_mesh := SphereMesh.new()
	shot_mesh.radius = 0.11
	shot_mesh.height = 0.22
	shot_mesh.radial_segments = 6
	shot_mesh.rings = 3
	for i in SHOT_CAP:
		var node := MeshInstance3D.new()
		node.name = "Shot%d" % i
		node.mesh = shot_mesh
		node.material_override = _shot_material
		node.hide()
		add_child(node)
		_shot_nodes.append(node)


func _box(size: Vector3, at: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var node := _mesh_box(size, at, color)
	node.material_override = _material(color, glow)
	add_child(node)
	return node


func _mesh_box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	node.material_override = _material(color, false)
	return node


func _mesh_sphere(radius: float, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	node.mesh = mesh
	node.position = at
	node.material_override = _material(color, true)
	return node


func _material(color: Color, glow: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.72
	if glow:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.7
	return material


func _play(stream: AudioStream, pitch: float = 1.0) -> void:
	_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.play()
