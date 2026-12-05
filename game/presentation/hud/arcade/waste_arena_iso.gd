extends Node3D
## Pulso Verde: fixed-camera isometric 3D arena dressed as a low-poly arena ring.
## A armoured hero holds the centre while the pulse fires by itself at the nearest
## enemy. Five waves, one random power-up after each cleared wave, wave and level-up
## banners in the world, and a final victory banner.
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
const TRAIL_CAP := 40
const FLASH_CAP := 8
const POP_CAP := 10
const ENEMY_KIND_COUNT := 3
const KIND_GRUNT := 0
const KIND_CASTER := 1
const KIND_BRUTE := 2
const ARENA_HALF := 5.2
const BASE_FIRE_COOLDOWN := 0.42
const FIRE_COOLDOWN_MIN := 0.16
const BASE_MOVE_SPEED := 3.3
const MOVE_SPEED_MAX := 5.4
const DAMAGE_MAX := 3
const SHOT_SPEED := 9.0
const SHOT_LIFE := 0.9
const TRAIL_LIFE := 0.3
const TRAIL_STEP := 0.03
const FLASH_LIFE := 0.14
const POP_LIFE := 0.22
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
const STONE := Color("232b28")
const STONE_LIGHT := Color("2e3833")
const BANNER_A := Color("1f6b45")
const BANNER_B := Color("4b2a63")
const TORCH := Color("ffb45e")
const RUNE := Color("43f0c0")
const TRAIL_COLOR := Color(0.71, 1.0, 0.84, 0.55)
const ENEMY_COLORS: Array[Color] = [Color("4f7f58"), Color("7a4f88"), Color("8a5a3c"), Color("4f6f88"), Color("8a3d52")]
const KIND_COLORS: Array[Color] = [Color("6f9a5e"), Color("9a5fbb"), Color("b0643c")]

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
var _cape: MeshInstance3D
var _staff: Node3D
var _staff_crystal: MeshInstance3D
var _aura: MeshInstance3D
var _aura_ring: MeshInstance3D
var _enemy_nodes: Array[Node3D] = []
var _enemy_pos := PackedVector3Array()
var _enemy_hp := PackedInt32Array()
var _enemy_hp_max := PackedInt32Array()
var _enemy_speed := PackedFloat32Array()
var _enemy_active := PackedByteArray()
var _enemy_kinds := PackedInt32Array()
var _enemy_kind_groups: Array[Node3D] = []
var _enemy_bars: Array[Node3D] = []
var _enemy_bar_fills: Array[MeshInstance3D] = []
var _enemy_slot_materials: Array[StandardMaterial3D] = []
var _shot_nodes: Array[MeshInstance3D] = []
var _shot_pos := PackedVector3Array()
var _shot_dir := PackedVector3Array()
var _shot_life := PackedFloat32Array()
var _shot_active := PackedByteArray()
var _shot_material: StandardMaterial3D
var _trail_nodes: Array[MeshInstance3D] = []
var _trail_life := PackedFloat32Array()
var _trail_active := PackedByteArray()
var _flash_nodes: Array[MeshInstance3D] = []
var _flash_life := PackedFloat32Array()
var _flash_active := PackedByteArray()
var _pop_nodes: Array[MeshInstance3D] = []
var _pop_life := PackedFloat32Array()
var _pop_active := PackedByteArray()
var _torch_lights: Array[OmniLight3D] = []
var _rune_material: StandardMaterial3D
var _banner: Label3D
var _sound := AudioStreamPlayer.new()
var _rng := RandomNumberGenerator.new()

var _grunt_body_mesh: CylinderMesh
var _grunt_head_mesh: BoxMesh
var _grunt_spear_mesh: BoxMesh
var _caster_robe_mesh: CylinderMesh
var _caster_hood_mesh: SphereMesh
var _caster_orb_mesh: SphereMesh
var _brute_torso_mesh: BoxMesh
var _brute_head_mesh: BoxMesh
var _brute_club_mesh: BoxMesh
var _caster_focus_material: StandardMaterial3D

var _move := Vector3.ZERO
var _facing := Vector3(0, 0, -1)
var _spawn_timer := 0.0
var _attack_timer := 0.0
var _trail_timer := 0.0
var _invincible := 0.0
var _dash_timer := 0.0
var _dash_cooldown := 0.0
var _time := 0.0
var _hit_flash := 0.0
var _banner_life := 0.0


func _ready() -> void:
	_rng.randomize()
	_build_environment()
	_build_arena()
	_build_hero()
	_build_pools()
	_build_banner()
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
	_trail_timer = 0.0
	_banner_life = 0.0
	_cape.rotation.x = 0.14
	_aura.scale = Vector3.ONE
	if is_instance_valid(_banner):
		_banner.visible = false
	_apply_level_visuals()
	_clear_pools()
	_reset_wave()
	show()
	_show_banner("OLEADA 1", 1.8)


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
	var line := "Nivel %d/%d · Bajas %d/%d · Vida %d · Mejoras %d" % [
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
	_animate_hero()
	_enemy_spawning(delta)
	_auto_attack(delta)
	_advance_shots(delta)
	_advance_enemies(delta)
	_advance_effects(delta)
	_update_banner(delta)
	_pulse_arena()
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


func get_enemy_kind(index: int) -> int:
	return _enemy_kinds[index] if index >= 0 and index < ENEMY_CAP and _enemy_active[index] == 1 else -1


func get_banner_text() -> String:
	return _banner.text if is_instance_valid(_banner) and _banner.visible else ""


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


## Cloth and focus animation: one sinusoid per part, no nodes created.
func _animate_hero() -> void:
	var lean := _move.length()
	_cape.rotation.x = 0.14 + sin(_time * 4.2) * 0.05 + lean * 0.18
	_cape.rotation.z = sin(_time * 3.1) * 0.04
	_staff.rotation.z = sin(_time * 2.0) * 0.035 + lean * 0.08
	_staff_crystal.scale = Vector3.ONE * (1.0 + 0.14 * sin(_time * 5.0))
	_aura.scale = Vector3.ONE * (1.0 + 0.35 * _hit_flash)
	_aura_ring.rotation.y = _time * 0.65


func _pulse_arena() -> void:
	if is_instance_valid(_rune_material):
		var base := 0.55 + clampi(_level - 1, 0, LEVELS - 1) * 0.22
		_rune_material.emission_energy_multiplier = base + sin(_time * 2.2) * 0.18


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
	var base_hp := 1 + (_level - 1) / 2
	var base_speed := 1.15 + _level * 0.2
	match _pick_kind():
		KIND_BRUTE:
			_spawn_enemy(at, base_hp + 1, base_speed * 0.82, KIND_BRUTE)
		KIND_CASTER:
			_spawn_enemy(at, base_hp, base_speed * 1.12, KIND_CASTER)
		_:
			_spawn_enemy(at, base_hp, base_speed, KIND_GRUNT)


## Roughly a third of each kind: grunts are the baseline, casters are fast and
## frail, brutes are slow with one extra hit point.
func _pick_kind() -> int:
	var roll := _rng.randf()
	var brute := 0.08 + 0.035 * _level
	var caster := 0.16 + 0.03 * _level
	if roll < brute:
		return KIND_BRUTE
	if roll < brute + caster:
		return KIND_CASTER
	return KIND_GRUNT


func _spawn_enemy(at: Vector3, hp: int, speed: float, kind: int = -1) -> int:
	if kind < 0:
		kind = _pick_kind()
	at.y = 0.0
	for i in ENEMY_CAP:
		if _enemy_active[i] == 1:
			continue
		_enemy_active[i] = 1
		_enemy_pos[i] = at
		_enemy_hp[i] = hp
		_enemy_hp_max[i] = hp
		_enemy_speed[i] = speed
		_enemy_kinds[i] = kind
		_enemy_nodes[i].position = at
		_enemy_nodes[i].rotation.y = atan2(-at.x, -at.z)
		_enemy_nodes[i].visible = true
		for k in ENEMY_KIND_COUNT:
			_enemy_kind_groups[i * ENEMY_KIND_COUNT + k].visible = k == kind
		var tint := KIND_COLORS[kind].lerp(ENEMY_COLORS[clampi(_level - 1, 0, ENEMY_COLORS.size() - 1)], 0.2)
		var material := _enemy_slot_materials[i]
		material.albedo_color = tint
		material.emission = tint
		_enemy_bars[i].visible = true
		_update_bar(i)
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
	_trail_timer -= delta
	var emit := _trail_timer <= 0.0
	if emit:
		_trail_timer = TRAIL_STEP
	for i in SHOT_CAP:
		if _shot_active[i] == 0:
			continue
		_shot_life[i] -= delta
		if _shot_life[i] <= 0.0:
			_deactivate_shot(i)
			continue
		_shot_pos[i] += _shot_dir[i] * SHOT_SPEED * delta
		_shot_nodes[i].position = _shot_pos[i]
		if emit:
			_emit_trail(_shot_pos[i] - _shot_dir[i] * 0.16)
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
				_emit_flash(_shot_pos[i])
				if _enemy_hp[e] <= 0:
					_enemy_active[e] = 0
					_enemy_nodes[e].hide()
					_emit_pop(_enemy_pos[e])
					_level_kills += 1
				else:
					_update_bar(e)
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
			_enemy_nodes[i].rotation.y = lerp_angle(
				_enemy_nodes[i].rotation.y, atan2(goal.x, goal.z), delta * 6.0)
		_enemy_nodes[i].position = _enemy_pos[i] + Vector3(0.0, sin(_time * 6.0 + i * 0.7) * 0.03, 0.0)
		if distance < 0.58 and _invincible <= 0.0:
			_enemy_active[i] = 0
			_enemy_nodes[i].hide()
			health -= 1
			_invincible = 1.05
			_hit_flash = 0.45
			_play(HIT)
			if health <= 0:
				result = "El pulso se apagó"
				_clear_pools()
				# A wave/level banner must not freeze over the defeat screen.
				if is_instance_valid(_banner):
					_banner.visible = false
					_banner_life = 0.0
				return


func _update_bar(index: int) -> void:
	var fraction := clampf(float(_enemy_hp[index]) / float(maxi(_enemy_hp_max[index], 1)), 0.0, 1.0)
	var fill := _enemy_bar_fills[index]
	fill.scale = Vector3(maxf(fraction, 0.0001), 1.0, 1.0)
	fill.position.x = -0.25 * (1.0 - fraction)


func _complete_level() -> void:
	_gain_power_up()
	_play(CLEAR, 1.0)
	_clear_pools()
	if _level >= LEVELS:
		_victory = true
		_show_banner("¡ARENA CONQUISTADA!", 0.0)
		_apply_victory_look()
		return
	_level += 1
	_level_kills = 0
	_hero.position = Vector3.ZERO
	_apply_level_visuals()
	_reset_wave()
	_show_banner("¡NIVEL %d!\nMejora: %s" % [_level, _last_power_up], 2.2)


## The victory frame keeps the ring lit and the torches flaring, since step() stops.
func _apply_victory_look() -> void:
	if is_instance_valid(_rune_material):
		_rune_material.emission_energy_multiplier = 2.6
	for i in _torch_lights.size():
		_torch_lights[i].light_energy = 1.9
	_aura.scale = Vector3.ONE * 1.4


func _clear_pools() -> void:
	for i in ENEMY_CAP:
		_enemy_active[i] = 0
		_enemy_nodes[i].hide()
	for i in SHOT_CAP:
		_shot_active[i] = 0
		_shot_nodes[i].hide()
	for i in TRAIL_CAP:
		_trail_active[i] = 0
		_trail_nodes[i].hide()
	for i in FLASH_CAP:
		_flash_active[i] = 0
		_flash_nodes[i].hide()
	for i in POP_CAP:
		_pop_active[i] = 0
		_pop_nodes[i].hide()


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
	_trail_timer = 0.0
	_hero.position = Vector3.ZERO
	_hero_body.position.y = 0.0


# --- Effects ----------------------------------------------------------------------

func _emit_trail(at: Vector3) -> void:
	for i in TRAIL_CAP:
		if _trail_active[i] == 1:
			continue
		_trail_active[i] = 1
		_trail_life[i] = TRAIL_LIFE
		_trail_nodes[i].position = at
		_trail_nodes[i].scale = Vector3.ONE
		_trail_nodes[i].visible = true
		return


func _emit_flash(at: Vector3) -> void:
	for i in FLASH_CAP:
		if _flash_active[i] == 1:
			continue
		_flash_active[i] = 1
		_flash_life[i] = FLASH_LIFE
		_flash_nodes[i].position = at
		_flash_nodes[i].scale = Vector3.ONE * 0.7
		_flash_nodes[i].visible = true
		return


func _emit_pop(at: Vector3) -> void:
	for i in POP_CAP:
		if _pop_active[i] == 1:
			continue
		_pop_active[i] = 1
		_pop_life[i] = POP_LIFE
		_pop_nodes[i].position = at + Vector3(0.0, 0.42, 0.0)
		_pop_nodes[i].scale = Vector3.ONE * 0.45
		_pop_nodes[i].rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
		_pop_nodes[i].visible = true
		return


func _advance_effects(delta: float) -> void:
	for i in TRAIL_CAP:
		if _trail_active[i] == 0:
			continue
		_trail_life[i] -= delta
		if _trail_life[i] <= 0.0:
			_trail_active[i] = 0
			_trail_nodes[i].hide()
			continue
		var ratio := _trail_life[i] / TRAIL_LIFE
		_trail_nodes[i].scale = Vector3.ONE * (0.35 + 0.65 * ratio)
	for i in FLASH_CAP:
		if _flash_active[i] == 0:
			continue
		_flash_life[i] -= delta
		if _flash_life[i] <= 0.0:
			_flash_active[i] = 0
			_flash_nodes[i].hide()
			continue
		var grow := 1.0 - _flash_life[i] / FLASH_LIFE
		_flash_nodes[i].scale = Vector3.ONE * (0.7 + 1.5 * grow)
	for i in POP_CAP:
		if _pop_active[i] == 0:
			continue
		_pop_life[i] -= delta
		if _pop_life[i] <= 0.0:
			_pop_active[i] = 0
			_pop_nodes[i].hide()
			continue
		var ratio := _pop_life[i] / POP_LIFE
		_pop_nodes[i].scale = Vector3.ONE * (0.45 + 1.1 * (1.0 - ratio))
		_pop_nodes[i].rotation.y += delta * 6.0


func _show_banner(text: String, seconds: float) -> void:
	if not is_instance_valid(_banner):
		return
	_banner.text = text
	_banner.visible = true
	_banner_life = seconds
	_banner.modulate = Color(0.86, 1.0, 0.9, 1.0)


func _update_banner(delta: float) -> void:
	if _banner_life <= 0.0:
		return
	_banner_life -= delta
	if _banner_life <= 0.0:
		_banner.visible = false
		return
	_banner.modulate = Color(0.86, 1.0, 0.9, clampf(_banner_life / 0.4, 0.0, 1.0))


func _apply_level_visuals() -> void:
	var index := clampi(_level - 1, 0, LEVELS - 1)
	_environment.fog_density = 0.014 + index * 0.003
	for i in _torch_lights.size():
		_torch_lights[i].light_energy = 1.05 + index * 0.16


# --- Build ------------------------------------------------------------------------

func _build_environment() -> void:
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("081411")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("8fe6b2")
	_environment.ambient_light_energy = 0.6
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("123027")
	_environment.fog_density = 0.014
	_environment.fog_sky_affect = 0.0
	_environment.fog_aerial_perspective = 0.35
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-54, 38, 0)
	_sun.light_color = Color("d8ffe6")
	_sun.light_energy = 1.25
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 22.0
	add_child(_sun)


func _build_arena() -> void:
	_box(Vector3(ARENA_HALF * 2.0 + 2.4, 0.2, ARENA_HALF * 2.0 + 2.4), Vector3(0, -0.11, 0), FLOOR, false)
	var grid_transforms: Array[Transform3D] = []
	for k in range(-4, 5):
		var offset := k * 1.24
		grid_transforms.append(Transform3D(Basis().scaled(Vector3(0.035, 0.012, ARENA_HALF * 2.0)), Vector3(offset, 0.003, 0)))
		grid_transforms.append(Transform3D(Basis().scaled(Vector3(ARENA_HALF * 2.0, 0.012, 0.035)), Vector3(0, 0.003, offset)))
	_multimesh(_unit_box(), _material(GRID, false), grid_transforms)
	var edge_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		edge_transforms.append(Transform3D(Basis().scaled(Vector3(ARENA_HALF * 2.0 + 0.2, 0.05, 0.08)), Vector3(0, 0.02, side * ARENA_HALF)))
		edge_transforms.append(Transform3D(Basis().scaled(Vector3(0.08, 0.05, ARENA_HALF * 2.0 + 0.2)), Vector3(side * ARENA_HALF, 0.02, 0)))
	_multimesh(_unit_box(), _material(EDGE, true), edge_transforms)
	_build_stone_ring()
	_build_banners()
	_build_torches()
	_build_runes()


## 16 tilted stone blocks enclose the fighting pit. Two MultiMeshes (one per stone
## tone) keep the whole ring at two draw calls.
func _build_stone_ring() -> void:
	var dark: Array[Transform3D] = []
	var light: Array[Transform3D] = []
	for i in 16:
		var angle := TAU * i / 16.0
		var height := 0.5 + (i % 3) * 0.16
		var basis := Basis(Vector3.UP, -angle).scaled(Vector3(1.14, height, 0.54))
		var at := Vector3(cos(angle) * 6.45, height * 0.5 - 0.03, sin(angle) * 6.45)
		if i % 2 == 0:
			dark.append(Transform3D(basis, at))
		else:
			light.append(Transform3D(basis, at))
	_multimesh(_unit_box(), _material(STONE, false), dark)
	_multimesh(_unit_box(), _material(STONE_LIGHT, false), light)
	var plinth := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 6.1
	torus.outer_radius = 6.95
	torus.rings = 32
	torus.ring_segments = 3
	plinth.mesh = torus
	plinth.position = Vector3(0, 0.09, 0)
	plinth.scale = Vector3(1.0, 0.34, 1.0)
	plinth.material_override = _material(STONE, false)
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plinth)


## Team banners on the four diagonals, alternating green and purple cloth. The cloth
## is a thick slab turned toward the fixed camera so it reads at every resolution.
func _build_banners() -> void:
	var pole_mesh := _pole_mesh(0.07, 2.1)
	var cloth_mesh := BoxMesh.new()
	cloth_mesh.size = Vector3(0.66, 1.0, 0.06)
	var finial_mesh := _crystal_mesh(0.085)
	var poles: Array[Transform3D] = []
	var cloth_a: Array[Transform3D] = []
	var cloth_b: Array[Transform3D] = []
	var finials: Array[Transform3D] = []
	for i in 4:
		var angle := TAU * i / 4.0 + PI * 0.25
		var at := Vector3(cos(angle) * 7.15, 0.0, sin(angle) * 7.15)
		poles.append(Transform3D(Basis(), at + Vector3(0, 1.05, 0)))
		var facing := atan2(CAMERA_POS.x - at.x, CAMERA_POS.z - at.z)
		var cloth := Transform3D(Basis(Vector3.UP, facing), at + Vector3(0, 1.56, 0))
		if i % 2 == 0:
			cloth_a.append(cloth)
		else:
			cloth_b.append(cloth)
		finials.append(Transform3D(Basis(), at + Vector3(0, 2.16, 0)))
	_multimesh(pole_mesh, _glow_material(HERO_DARK, 0.2), poles)
	_multimesh(cloth_mesh, _glow_material(BANNER_A, 0.18), cloth_a)
	_multimesh(cloth_mesh, _glow_material(BANNER_B, 0.18), cloth_b)
	_multimesh(finial_mesh, _glow_material(EDGE, 1.2), finials)


## One torch per axis: a short pole, an emissive flame and a small omni light.
## Poles and flames are one MultiMesh each; the lights stay separate nodes.
func _build_torches() -> void:
	var pole_mesh := _pole_mesh(0.08, 1.2)
	var flame_mesh := _crystal_mesh(0.15)
	var poles: Array[Transform3D] = []
	var flames: Array[Transform3D] = []
	for i in 4:
		var angle := TAU * i / 4.0
		var at := Vector3(cos(angle) * 5.95, 0.0, sin(angle) * 5.95)
		poles.append(Transform3D(Basis(), at + Vector3(0, 0.6, 0)))
		flames.append(Transform3D(Basis(), at + Vector3(0, 1.32, 0)))
		var light := OmniLight3D.new()
		light.position = at + Vector3(0, 1.4, 0)
		light.light_color = TORCH
		light.light_energy = 1.05
		light.omni_range = 5.5
		light.shadow_enabled = false
		add_child(light)
		_torch_lights.append(light)
	_multimesh(pole_mesh, _glow_material(STONE_LIGHT, 0.1), poles)
	_multimesh(flame_mesh, _glow_material(TORCH, 0.9), flames)


## Emissive rune circle: 12 flat ticks as one MultiMesh around a thin ring. The ticks
## share one material, so the pulse animates all of them with a single property write.
func _build_runes() -> void:
	_rune_material = _glow_material(RUNE, 0.7)
	_rune_material.emission_energy_multiplier = 0.9
	var ticks: Array[Transform3D] = []
	var tick_mesh := _unit_box()
	for i in 12:
		var angle := TAU * i / 12.0
		var basis := Basis(Vector3.UP, -angle).scaled(Vector3(0.1, 0.012, 0.34))
		ticks.append(Transform3D(basis, Vector3(cos(angle) * 2.55, 0.012, sin(angle) * 2.55)))
	_multimesh(tick_mesh, _rune_material, ticks)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.5
	torus.outer_radius = 2.58
	torus.rings = 32
	torus.ring_segments = 3
	ring.mesh = torus
	ring.position = Vector3(0, 0.008, 0)
	ring.material_override = _rune_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _build_hero() -> void:
	_hero = Node3D.new()
	_hero.name = "Hero"
	add_child(_hero)
	_hero_body = Node3D.new()
	_hero_body.name = "Body"
	_hero_body.scale = Vector3(1.3, 1.3, 1.3)
	_hero.add_child(_hero_body)
	for side in [-1.0, 1.0]:
		_hero_body.add_child(_mesh_box(Vector3(0.14, 0.3, 0.16), Vector3(side * 0.11, 0.15, 0), HERO_DARK))
	_hero_body.add_child(_mesh_box(Vector3(0.44, 0.46, 0.3), Vector3(0, 0.5, 0), HERO))
	_hero_body.add_child(_mesh_box(Vector3(0.3, 0.22, 0.06), Vector3(0, 0.55, 0.16), EDGE))
	_hero_body.add_child(_mesh_box(Vector3(0.5, 0.16, 0.38), Vector3(0, 0.27, 0), HERO_DARK))
	var head := _mesh_sphere(0.17, Vector3(0, 0.86, 0), HERO_DARK)
	_hero_body.add_child(head)
	var visor := _mesh_box(Vector3(0.28, 0.07, 0.05), Vector3(0, 0.87, 0.15), VISOR)
	_hero_body.add_child(visor)
	_hero_body.add_child(_mesh_box(Vector3(0.05, 0.13, 0.22), Vector3(0, 0.99, -0.02), EDGE))
	for side in [-1.0, 1.0]:
		var pauldron := _mesh_sphere(0.17, Vector3(side * 0.31, 0.68, 0), HERO_DARK)
		pauldron.scale = Vector3(1.0, 0.68, 1.0)
		_hero_body.add_child(pauldron)
		_hero_body.add_child(_mesh_box(Vector3(0.12, 0.045, 0.21), Vector3(side * 0.34, 0.74, 0), EDGE))
	_cape = _mesh_box(Vector3(0.5, 0.64, 0.05), Vector3(0, 0.42, -0.28), BANNER_A)
	_cape.rotation.x = 0.14
	_hero_body.add_child(_cape)
	_staff = Node3D.new()
	_staff.name = "Staff"
	_staff.position = Vector3(0.36, 0.0, 0.06)
	_hero_body.add_child(_staff)
	_staff.add_child(_mesh_box(Vector3(0.045, 1.05, 0.045), Vector3(0, 0.62, 0), HERO_DARK))
	_staff_crystal = _mesh_sphere(0.09, Vector3(0, 1.2, 0), EDGE)
	_staff.add_child(_staff_crystal)
	var focus := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.13
	torus.outer_radius = 0.18
	torus.rings = 12
	torus.ring_segments = 3
	focus.mesh = torus
	focus.position = Vector3(0, 1.2, 0)
	focus.rotation.x = PI * 0.5
	focus.material_override = _glow_material(EDGE, 1.1)
	_staff.add_child(focus)
	_aura = MeshInstance3D.new()
	_aura.name = "Aura"
	var aura_mesh := CylinderMesh.new()
	aura_mesh.top_radius = 0.62
	aura_mesh.bottom_radius = 0.62
	aura_mesh.height = 0.012
	aura_mesh.radial_segments = 18
	_aura.mesh = aura_mesh
	_aura.position = Vector3(0, 0.02, 0)
	var aura_mat := _glow_material(Color(0.35, 0.88, 0.54, 0.22), 0.6)
	_aura.material_override = aura_mat
	_hero.add_child(_aura)
	_aura_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.5
	ring_mesh.outer_radius = 0.64
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 3
	_aura_ring.mesh = ring_mesh
	_aura_ring.position = Vector3(0, 0.04, 0)
	_aura_ring.material_override = _glow_material(Color(0.35, 0.88, 0.54, 0.55), 0.9)
	_hero.add_child(_aura_ring)


func _build_pools() -> void:
	_build_enemy_meshes()
	_build_enemy_pool()
	_build_shot_pool()
	_build_effect_pools()


func _build_enemy_meshes() -> void:
	_grunt_body_mesh = CylinderMesh.new()
	_grunt_body_mesh.top_radius = 0.13
	_grunt_body_mesh.bottom_radius = 0.3
	_grunt_body_mesh.height = 0.6
	_grunt_body_mesh.radial_segments = 5
	_grunt_body_mesh.rings = 1
	_grunt_head_mesh = BoxMesh.new()
	_grunt_head_mesh.size = Vector3(0.24, 0.13, 0.24)
	_grunt_spear_mesh = BoxMesh.new()
	_grunt_spear_mesh.size = Vector3(0.04, 0.8, 0.04)
	_caster_robe_mesh = CylinderMesh.new()
	_caster_robe_mesh.top_radius = 0.08
	_caster_robe_mesh.bottom_radius = 0.36
	_caster_robe_mesh.height = 0.78
	_caster_robe_mesh.radial_segments = 6
	_caster_robe_mesh.rings = 1
	_caster_hood_mesh = SphereMesh.new()
	_caster_hood_mesh.radius = 0.16
	_caster_hood_mesh.height = 0.3
	_caster_hood_mesh.radial_segments = 8
	_caster_hood_mesh.rings = 4
	_caster_orb_mesh = SphereMesh.new()
	_caster_orb_mesh.radius = 0.085
	_caster_orb_mesh.height = 0.17
	_caster_orb_mesh.radial_segments = 6
	_caster_orb_mesh.rings = 3
	_brute_torso_mesh = BoxMesh.new()
	_brute_torso_mesh.size = Vector3(0.54, 0.48, 0.4)
	_brute_head_mesh = BoxMesh.new()
	_brute_head_mesh.size = Vector3(0.3, 0.2, 0.28)
	_brute_club_mesh = BoxMesh.new()
	_brute_club_mesh.size = Vector3(0.14, 0.52, 0.14)
	_caster_focus_material = _glow_material(Color("9df3ff"), 2.2)


func _build_enemy_pool() -> void:
	_enemy_pos.resize(ENEMY_CAP)
	_enemy_hp.resize(ENEMY_CAP)
	_enemy_hp_max.resize(ENEMY_CAP)
	_enemy_speed.resize(ENEMY_CAP)
	_enemy_active.resize(ENEMY_CAP)
	_enemy_kinds.resize(ENEMY_CAP)
	var bar_back := _flat_material(Color(0.03, 0.07, 0.06, 0.9), false)
	bar_back.no_depth_test = true
	bar_back.render_priority = 1
	var bar_fill := _flat_material(Color(0.45, 0.95, 0.58, 0.95), true)
	bar_fill.no_depth_test = true
	bar_fill.render_priority = 2
	var bar_back_mesh := QuadMesh.new()
	bar_back_mesh.size = Vector2(0.54, 0.075)
	var bar_fill_mesh := QuadMesh.new()
	bar_fill_mesh.size = Vector2(0.5, 0.045)
	for i in ENEMY_CAP:
		var root := Node3D.new()
		root.name = "Enemy%d" % i
		root.hide()
		add_child(root)
		_enemy_nodes.append(root)
		var material := _glow_material(KIND_COLORS[0], 0.3)
		_enemy_slot_materials.append(material)
		for kind in ENEMY_KIND_COUNT:
			var group := Node3D.new()
			group.name = "Kind%d" % kind
			group.hide()
			root.add_child(group)
			_enemy_kind_groups.append(group)
			_build_enemy_parts(group, kind, material)
		var bar := Node3D.new()
		bar.name = "Bar"
		bar.position = Vector3(0, 1.16, 0)
		root.add_child(bar)
		_enemy_bars.append(bar)
		var back := MeshInstance3D.new()
		back.mesh = bar_back_mesh
		back.material_override = bar_back
		back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.add_child(back)
		var fill := MeshInstance3D.new()
		fill.mesh = bar_fill_mesh
		fill.material_override = bar_fill
		fill.position = Vector3(0, 0, 0.02)
		fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.add_child(fill)
		_enemy_bar_fills.append(fill)


func _build_enemy_parts(group: Node3D, kind: int, material: StandardMaterial3D) -> void:
	match kind:
		KIND_GRUNT:
			_part(group, _grunt_body_mesh, Vector3(0, 0.3, 0), material)
			_part(group, _grunt_head_mesh, Vector3(0, 0.64, 0), material)
			var spear := _part(group, _grunt_spear_mesh, Vector3(0.22, 0.46, 0.02), material)
			spear.rotation.z = -0.14
		KIND_CASTER:
			_part(group, _caster_robe_mesh, Vector3(0, 0.39, 0), material)
			_part(group, _caster_hood_mesh, Vector3(0, 0.86, 0), material)
			_part(group, _caster_orb_mesh, Vector3(0.24, 0.94, 0.06), _caster_focus_material)
		_:
			_part(group, _brute_torso_mesh, Vector3(0, 0.29, 0), material)
			_part(group, _brute_head_mesh, Vector3(0, 0.63, 0), material)
			var club := _part(group, _brute_club_mesh, Vector3(0.36, 0.46, 0.04), material)
			club.rotation.z = -0.35


func _build_shot_pool() -> void:
	_shot_pos.resize(SHOT_CAP)
	_shot_dir.resize(SHOT_CAP)
	_shot_life.resize(SHOT_CAP)
	_shot_active.resize(SHOT_CAP)
	_shot_material = _glow_material(VISOR, 2.2)
	var shot_mesh := SphereMesh.new()
	shot_mesh.radius = 0.14
	shot_mesh.height = 0.28
	shot_mesh.radial_segments = 6
	shot_mesh.rings = 3
	for i in SHOT_CAP:
		var node := MeshInstance3D.new()
		node.name = "Shot%d" % i
		node.mesh = shot_mesh
		node.material_override = _shot_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		_shot_nodes.append(node)


func _build_effect_pools() -> void:
	var trail_mesh := SphereMesh.new()
	trail_mesh.radius = 0.1
	trail_mesh.height = 0.2
	trail_mesh.radial_segments = 5
	trail_mesh.rings = 2
	var trail_material := _glow_material(TRAIL_COLOR, 1.4)
	_trail_life.resize(TRAIL_CAP)
	_trail_active.resize(TRAIL_CAP)
	for i in TRAIL_CAP:
		var node := MeshInstance3D.new()
		node.name = "Trail%d" % i
		node.mesh = trail_mesh
		node.material_override = trail_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		_trail_nodes.append(node)
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.18
	flash_mesh.height = 0.36
	flash_mesh.radial_segments = 6
	flash_mesh.rings = 3
	var flash_material := _glow_material(Color(0.85, 1.0, 0.9, 0.7), 2.6)
	_flash_life.resize(FLASH_CAP)
	_flash_active.resize(FLASH_CAP)
	for i in FLASH_CAP:
		var node := MeshInstance3D.new()
		node.name = "Flash%d" % i
		node.mesh = flash_mesh
		node.material_override = flash_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		_flash_nodes.append(node)
	var pop_mesh := SphereMesh.new()
	pop_mesh.radius = 0.2
	pop_mesh.height = 0.4
	pop_mesh.radial_segments = 6
	pop_mesh.rings = 3
	var pop_material := _glow_material(Color(0.36, 0.88, 0.54, 0.65), 1.8)
	_pop_life.resize(POP_CAP)
	_pop_active.resize(POP_CAP)
	for i in POP_CAP:
		var node := MeshInstance3D.new()
		node.name = "Pop%d" % i
		node.mesh = pop_mesh
		node.material_override = pop_material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.hide()
		add_child(node)
		_pop_nodes.append(node)


func _build_banner() -> void:
	_banner = Label3D.new()
	_banner.name = "Banner"
	_banner.text = ""
	_banner.position = Vector3(0, 3.35, 0)
	_banner.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_banner.font_size = 90
	_banner.outline_size = 22
	_banner.pixel_size = 0.007
	_banner.modulate = Color(0.86, 1.0, 0.9, 1.0)
	_banner.outline_modulate = Color(0.02, 0.1, 0.07, 1.0)
	_banner.no_depth_test = true
	_banner.visible = false
	add_child(_banner)


func _box(size: Vector3, at: Vector3, color: Color, glow: bool) -> MeshInstance3D:
	var node := _mesh_box(size, at, color)
	node.material_override = _material(color, glow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _part(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Unit cube shared by every MultiMesh that needs scaled boxes (grid, walls, runes).
func _unit_box() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh


## Bakes a list of transforms into one draw call.
func _multimesh(mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _pole_mesh(radius: float = 0.07, height: float = 2.7) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.25
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh


func _crystal_mesh(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


func _material(color: Color, glow: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.72
	if glow:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.7
	return material


func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


## Flat camera-facing material for the enemy health bars. Billboard keeps every bar
## oriented without touching it in step().
func _flat_material(color: Color, glow: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.disable_receive_shadows = true
	if glow:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.4
	return material


func _play(stream: AudioStream, pitch: float = 1.0) -> void:
	_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_sound.stream = stream
	_sound.pitch_scale = pitch
	_sound.play()
