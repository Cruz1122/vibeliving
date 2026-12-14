extends Node3D
## Pulso Verde: fixed-camera isometric 3D arena dressed as a low-poly arena ring.
## A swordsman holds the centre and swings on click with a random slash (left,
## right or vertical). Five themed waves end with a matching boss. Clearing a
## wave leaves one relic on the floor. Walking over it grants a random relic
## with a separately rolled permanent advantage; the result is announced, not chosen.
##
## The public API is the one waste_station_screen.gd calls on the other
## cartridges: start(camera), stop(), status(), step(delta, direction), jump()
## and attack(). Everything the step loop touches is pooled: no node, mesh,
## material or array is created while the arena is running.

const PULSE := preload("res://game/presentation/hud/arcade/sounds/pulso/slash.wav")
const HIT := preload("res://game/presentation/hud/arcade/sounds/pulso/hurt.wav")
const CLEAR := preload("res://game/presentation/hud/arcade/sounds/pulso/relic.wav")
const JUMP := preload("res://game/presentation/hud/arcade/sounds/pulso/dash.wav")

const LEVELS := 5
const MAX_HEALTH := 5
const ENEMY_CAP := 18
const SHOT_CAP := 24
const TRAIL_CAP := 40
const FLASH_CAP := 8
const POP_CAP := 10
const ENEMY_KIND_COUNT := 4
const KIND_GRUNT := 0
const KIND_CASTER := 1
const KIND_BRUTE := 2
const KIND_BOSS := 3
const CASTER_FIRE_RANGE := 5.4
const CASTER_MIN_RANGE := 1.8
const CASTER_FIRE_CADENCE := 3.4
const CASTER_FIRST_SHOT := 1.1
const CASTER_SHOT_SPEED := 2.8
const CASTER_SHOT_LIFE := 2.2
const CASTER_SHOT_HIT := 0.32
const ARENA_HALF := 5.2
const BASE_FIRE_COOLDOWN := 0.42
const FIRE_COOLDOWN_MIN := 0.16
const CADENCE_COOLDOWN_STEP := 0.13
const BASE_MOVE_SPEED := 3.3
const MOVE_SPEED_MAX := 5.4
const SPEED_STEP := 0.9
const DAMAGE_MAX := 3
const TRAIL_LIFE := 0.26
const FLASH_LIFE := 0.14
const POP_LIFE := 0.22
const DASH_SECONDS := 0.18
const DASH_SECONDS_MAX := 0.42
const DASH_BOOST := 2.2
const DASH_BOOST_MAX := 3.6
const DASH_COOLDOWN := 0.75
const SWING_DURATION := 0.5
const SWING_DURATION_MIN := 0.18
const CADENCE_SWING_STEP := 0.16
## Damage is live only while the edge is sweeping, not during the held poses.
const SLASH_HIT_FROM := 0.2
const SLASH_HIT_TO := 0.84
## Local length of the blade along the sword's +X. The hero body scales it by 1.3.
const BLADE_LENGTH := 1.55
const BLADE_HIT_RADIUS := 0.46
const BOSS_HIT_RADIUS := 0.82
const IDLE_YAW := -0.9
const IDLE_PITCH := 0.78
## Yaw 0 points the blade to the hero's right; -PI/2 points it forward.
const YAW_RIGHT := 0.55
const YAW_FRONT := -PI * 0.5
const YAW_LEFT := -PI - 0.55
const PITCH_HIGH := 1.7
const PITCH_LOW := -0.55
const SWING_LEFT := 0
const SWING_RIGHT := 1
const SWING_VERTICAL := 2
const CAMERA_POS := Vector3(8.0, 9.0, 8.0)
const CAMERA_TARGET := Vector3(0.0, 0.35, 0.0)
const CAMERA_SIZE := 12.4
## Regular kills needed before the themed boss of each wave.
const QUOTAS: Array[int] = [6, 8, 10, 12, 14]
const POWER_NAMES: Array[String] = ["Filo", "Muñeca", "Botas", "Vial", "Alcance", "Embestida"]
const POWER_DETAILS: Array[String] = [
	"+1 de daño",
	"El tajo sale mucho más rápido",
	"Corres bastante más",
	"Vida al máximo y más margen",
	"La hoja crece un buen trecho",
	"Impulso más largo y seguido",
]
const RELIC_PICKUP := 0.95
const RELIC_ARM := 0.45
const UPGRADES := 6
const RELIC_COUNT := 8
const RELIC_NAMES: Array[String] = [
	"Obsidiana", "Jade", "Brasero", "Copal", "Quetzal", "Pedernal", "Ámbar", "Turquesa",
]
const RELIC_COLORS: Array[Color] = [
	Color("3a2468"), Color("3dbe7a"), Color("ff6a2a"), Color("d7b07a"),
	Color("2f9a4a"), Color("9aa0a8"), Color("ffb02e"), Color("2ec4c0"),
]
const REACH_STEP := 0.34
const REACH_MAX := 0.68
const DASH_COOLDOWN_MIN := 0.32
const GRACE_BASE := 1.05
const GRACE_MAX := 2.15
const THEME_NAMES: Array[String] = ["Bosque", "Lava", "Hielo", "Sombra", "Tormenta"]
const BOSS_NAMES: Array[String] = [
	"Gólem del bosque",
	"Demonio de fuego",
	"Esqueleto congelado",
	"Segador de sombras",
	"Titán de tormenta",
]
const BOSS_HP: Array[int] = [6, 8, 10, 12, 14]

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
const STEEL := Color("c5d4cc")
const STEEL_DARK := Color("4a5a52")
const ENEMY_COLORS: Array[Color] = [Color("4f7f58"), Color("7a4f88"), Color("8a5a3c"), Color("4f6f88"), Color("8a3d52")]
const KIND_COLORS: Array[Color] = [Color("6f9a5e"), Color("9a5fbb"), Color("b0643c"), Color("d8ffe6")]
const THEME_FLOOR: Array[Color] = [Color("0b1c18"), Color("1a0c08"), Color("0a1622"), Color("0a0a12"), Color("0b1220")]
const THEME_GRID: Array[Color] = [Color("173b2d"), Color("3a1810"), Color("1a3348"), Color("1a1a2a"), Color("1a2a48")]
const THEME_EDGE: Array[Color] = [Color("59e08a"), Color("ff6a3d"), Color("7ec8ff"), Color("9a6dff"), Color("ffe066")]
const THEME_FOG: Array[Color] = [Color("123027"), Color("3a140c"), Color("0e2436"), Color("10081a"), Color("102038")]
const THEME_BG: Array[Color] = [Color("081411"), Color("120806"), Color("061018"), Color("06060c"), Color("080e18")]
const THEME_AMBIENT: Array[Color] = [Color("8fe6b2"), Color("ffb08a"), Color("a8d8ff"), Color("b8a0ff"), Color("ffe9a0")]
const THEME_TORCH: Array[Color] = [Color("ffb45e"), Color("ff5a2a"), Color("9ad8ff"), Color("7a5cff"), Color("ffe066")]
const THEME_RUNE: Array[Color] = [Color("43f0c0"), Color("ff7a3a"), Color("7ec8ff"), Color("a070ff"), Color("ffe066")]
const THEME_SUN: Array[Color] = [Color("d8ffe6"), Color("ffc090"), Color("d0ecff"), Color("c8b8ff"), Color("fff0c0")]
const THEME_KIND: Array[Array] = [
	[Color("6f9a5e"), Color("9a5fbb"), Color("b0643c")],
	[Color("c45a32"), Color("e07828"), Color("8a3020")],
	[Color("6aa8c8"), Color("90c8e8"), Color("3a6a88")],
	[Color("6a4a88"), Color("4a3080"), Color("2a1a40")],
	[Color("c8b040"), Color("8890c8"), Color("5060a0")],
]
const THEME_BOSS: Array[Color] = [Color("3f8a4a"), Color("ff4a1a"), Color("b8e8ff"), Color("5a2a88"), Color("ffe066")]

var health: int = MAX_HEALTH
var result: String = ""
var _level: int = 1
var _level_kills: int = 0
var _spawn_total: int = 0
var _power_ups: int = 0
var _last_power_up: String = ""
var _reach_bonus := 0.0
var _swing_duration := SWING_DURATION
var _dash_gap := DASH_COOLDOWN
var _dash_seconds := DASH_SECONDS
var _dash_boost := DASH_BOOST
var _grace := GRACE_BASE
var _relic_active := false
var _relic_arm := 0.0
var _offer_closes_run := false
var _dropped_upgrade := 0
var _dropped_relic := 0
var _deck := PackedInt32Array()
var _relic_deck := PackedInt32Array()
var _relic_origin := Vector3.ZERO
var _relics: Array[Node3D] = []
var _relic_forms: Array[Node3D] = []
var _relic_materials: Array[StandardMaterial3D] = []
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
var _sword: Node3D
var _sword_blade: MeshInstance3D
var _sword_guard: MeshInstance3D
var _aura: MeshInstance3D
var _aura_ring: MeshInstance3D
var _enemy_nodes: Array[Node3D] = []
var _enemy_pos := PackedVector3Array()
var _enemy_hp := PackedInt32Array()
var _enemy_hp_max := PackedInt32Array()
var _enemy_speed := PackedFloat32Array()
var _enemy_active := PackedByteArray()
var _enemy_kinds := PackedInt32Array()
var _enemy_struck := PackedByteArray()
var _enemy_shot_cooldown := PackedFloat32Array()
var _enemy_kind_groups: Array[Node3D] = []
var _enemy_bars: Array[Node3D] = []
var _enemy_bar_fills: Array[MeshInstance3D] = []
var _enemy_slot_materials: Array[StandardMaterial3D] = []
var _boss_theme_groups: Array[Node3D] = []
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
var _floor_material: StandardMaterial3D
var _grid_material: StandardMaterial3D
var _edge_material: StandardMaterial3D
var _rune_material: StandardMaterial3D
var _torch_flame_material: StandardMaterial3D
var _banner_a_material: StandardMaterial3D
var _banner_b_material: StandardMaterial3D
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
var _boss_body_meshes: Array[Mesh] = []
var _boss_head_meshes: Array[Mesh] = []
var _boss_arm_meshes: Array[Mesh] = []
var _boss_accent_material: StandardMaterial3D

var _move := Vector3.ZERO
var _facing := Vector3(0, 0, -1)
var _spawn_timer := 0.0
var _attack_timer := 0.0
var _invincible := 0.0
var _dash_timer := 0.0
var _dash_cooldown := 0.0
var _time := 0.0
var _hit_flash := 0.0
var _banner_life := 0.0
var _swing_kind := -1
var _swing_timer := 0.0
var _swing_progress := 0.0
var _boss_index := -1
var _boss_pending := false
var _boss_defeated := false
var _spawning_enabled := true


func _ready() -> void:
	_rng.randomize()
	_build_environment()
	_build_arena()
	_build_hero()
	_build_pools()
	_build_banner()
	_deck.resize(UPGRADES)
	for i in UPGRADES:
		_deck[i] = i
	_relic_deck.resize(RELIC_COUNT)
	for i in RELIC_COUNT:
		_relic_deck[i] = i
	_build_relics()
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
	_reach_bonus = 0.0
	_swing_duration = SWING_DURATION
	_dash_gap = DASH_COOLDOWN
	_dash_seconds = DASH_SECONDS
	_dash_boost = DASH_BOOST
	_grace = GRACE_BASE
	_relic_active = false
	_relic_arm = 0.0
	_offer_closes_run = false
	_dropped_upgrade = 0
	_dropped_relic = 0
	_damage = 1
	_fire_cooldown = BASE_FIRE_COOLDOWN
	_move_speed = BASE_MOVE_SPEED
	_refresh_reach()
	_refresh_blade_glow()
	health = MAX_HEALTH
	_victory = false
	result = ""
	_time = 0.0
	_hit_flash = 0.0
	_dash_timer = 0.0
	_dash_cooldown = 0.0
	_banner_life = 0.0
	_swing_kind = -1
	_swing_timer = 0.0
	_swing_progress = 0.0
	_boss_index = -1
	_boss_pending = false
	_boss_defeated = false
	_spawning_enabled = true
	_cape.rotation.x = 0.14
	_aura.scale = Vector3.ONE
	_pose_sword(IDLE_YAW, IDLE_PITCH)
	if is_instance_valid(_banner):
		_banner.visible = false
	_apply_level_visuals()
	_clear_pools()
	_reset_wave()
	show()
	_show_banner("%s · OLEADA 1" % THEME_NAMES[0], 1.8)


func restart() -> void:
	start(_camera)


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
	if _relic_active:
		return "Recoge la reliquia del jefe · Nivel %d/%d" % [_level, LEVELS]
	var theme := THEME_NAMES[clampi(_level - 1, 0, LEVELS - 1)]
	var line := "%s · Nivel %d/%d · Bajas %d/%d · Vida %d · Mejoras %d" % [
		theme, _level, LEVELS, mini(_level_kills, quota()), quota(), health, _power_ups]
	if _boss_index >= 0 and _enemy_active[_boss_index] == 1:
		line += " · Jefe: %s" % BOSS_NAMES[clampi(_level - 1, 0, LEVELS - 1)]
	elif not _last_power_up.is_empty():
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
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	_move = _screen_to_ground(direction)
	# Keep the slash cone stable: facing only updates while the sword is idle.
	if _swing_timer <= 0.0 and _move.length_squared() > 0.01:
		_facing = _move
	var speed := _move_speed * (_dash_boost if _dash_timer > 0.0 else 1.0)
	_hero.position += _move * speed * delta
	_hero.position.x = clampf(_hero.position.x, -ARENA_HALF, ARENA_HALF)
	_hero.position.z = clampf(_hero.position.z, -ARENA_HALF, ARENA_HALF)
	_hero_body.position.y = absf(sin(_time * 10.0)) * 0.045
	_hero_body.rotation.y = lerp_angle(_hero_body.rotation.y, atan2(_facing.x, _facing.z), delta * 12.0)
	_advance_swing(delta)
	_animate_hero(delta)
	_enemy_spawning(delta)
	_advance_shots(delta)
	_advance_enemies(delta)
	_advance_effects(delta)
	_update_banner(delta)
	_pulse_arena()
	_check_wave_progress()
	_tick_relic(delta)


func jump() -> void:
	if _victory or not result.is_empty() or _dash_cooldown > 0.0:
		return
	_dash_timer = _dash_seconds
	_dash_cooldown = _dash_gap
	_play(JUMP)


## Click/melee swing toward the nearest foe (or current facing). Random slash style.
func attack() -> void:
	if _victory or not result.is_empty():
		return
	if _attack_timer > 0.0 or _swing_timer > 0.0:
		return
	var aim := _facing
	var nearest := _nearest_enemy()
	if nearest >= 0:
		aim = _enemy_pos[nearest] - _hero.position
		aim.y = 0.0
		if aim.length_squared() > 0.0001:
			aim = aim.normalized()
			_facing = aim
	_swing_kind = _rng.randi_range(SWING_LEFT, SWING_VERTICAL)
	_swing_timer = _swing_duration
	_swing_progress = 0.0
	_attack_timer = _fire_cooldown
	for i in ENEMY_CAP:
		_enemy_struck[i] = 0
	# Snap the body so the whole arc starts aimed; a lerp would miss the first cut.
	_hero_body.rotation.y = atan2(_facing.x, _facing.z)
	_play(PULSE, 0.92 + _swing_kind * 0.06)
	_apply_swing_pose(0.0)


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


func get_theme_name() -> String:
	return THEME_NAMES[clampi(_level - 1, 0, LEVELS - 1)]


func get_boss_name() -> String:
	return BOSS_NAMES[clampi(_level - 1, 0, LEVELS - 1)]


func is_boss_active() -> bool:
	return _boss_index >= 0 and _enemy_active[_boss_index] == 1


func is_relic_active() -> bool:
	return _relic_active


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


## Cloth idle, or a return to the guard once the slash has finished.
func _animate_hero(delta: float) -> void:
	var lean := _move.length()
	_cape.rotation.x = 0.14 + sin(_time * 4.2) * 0.05 + lean * 0.18
	_cape.rotation.z = sin(_time * 3.1) * 0.04
	_aura.scale = Vector3.ONE * (1.0 + 0.35 * _hit_flash)
	_aura_ring.rotation.y = _time * 0.65
	if _swing_timer > 0.0:
		return
	var idle := _sword_basis(IDLE_YAW, IDLE_PITCH + sin(_time * 2.0) * 0.05 + lean * 0.08)
	_sword.basis = _sword.basis.slerp(idle, clampf(delta * 9.0, 0.0, 1.0))


## Wide slash: the blade stays long and sweeps a semicircle (or an overhead chop).
## The edge only hurts while it is moving through that arc.
func _advance_swing(delta: float) -> void:
	if _swing_timer <= 0.0:
		return
	var previous := _swing_progress
	_swing_timer = maxf(_swing_timer - delta, 0.0)
	_swing_progress = 1.0 - _swing_timer / _swing_duration
	# Subdivide the step so a fast frame cannot skip past an enemy.
	for sample in 4:
		var at := lerpf(previous, _swing_progress, float(sample + 1) / 4.0)
		_apply_swing_pose(at)
		_cut_along_blade(at)
	_paint_slash()
	if _swing_timer <= 0.0:
		_swing_kind = -1


func _apply_swing_pose(progress: float) -> void:
	var eased := _slash_ease(progress)
	match _swing_kind:
		SWING_LEFT:
			_pose_sword(lerpf(YAW_RIGHT, YAW_LEFT, eased), lerpf(0.35, -0.05, eased))
		SWING_RIGHT:
			_pose_sword(lerpf(YAW_LEFT, YAW_RIGHT, eased), lerpf(0.35, -0.05, eased))
		SWING_VERTICAL:
			_pose_sword(YAW_FRONT, lerpf(PITCH_HIGH, PITCH_LOW, eased))
		_:
			_pose_sword(IDLE_YAW, IDLE_PITCH)


## Slow wind-up, then a whip through the middle of the arc.
func _slash_ease(progress: float) -> float:
	var shaped := clampf((progress - 0.06) / 0.82, 0.0, 1.0)
	return shaped * shaped * (3.0 - 2.0 * shaped)


func _pose_sword(yaw: float, pitch: float) -> void:
	_sword.basis = _sword_basis(yaw, pitch)


func _sword_basis(yaw: float, pitch: float) -> Basis:
	var yaw_basis := Basis(Vector3.UP, yaw)
	return Basis(yaw_basis.z, pitch) * yaw_basis


func _cut_along_blade(progress: float) -> void:
	if progress < SLASH_HIT_FROM or progress > SLASH_HIT_TO:
		return
	var grip := _sword.global_position
	var tip := _sword.to_global(Vector3(BLADE_LENGTH, 0.0, 0.0))
	for i in ENEMY_CAP:
		if _enemy_active[i] == 0 or _enemy_struck[i] == 1:
			continue
		var radius := (BOSS_HIT_RADIUS if _enemy_kinds[i] == KIND_BOSS else BLADE_HIT_RADIUS) + _reach_bonus
		if _segment_distance_xz(grip, tip, _enemy_pos[i]) > radius:
			continue
		_enemy_struck[i] = 1
		var at := grip.lerp(tip, 0.72)
		at.y = 0.55
		_hurt_enemy(i, at)


func _segment_distance_xz(grip: Vector3, tip: Vector3, point: Vector3) -> float:
	var along := Vector2(tip.x - grip.x, tip.z - grip.z)
	var from_grip := Vector2(point.x - grip.x, point.z - grip.z)
	var length_sq := along.length_squared()
	var t := 0.0 if length_sq < 0.0001 else clampf(from_grip.dot(along) / length_sq, 0.0, 1.0)
	var closest := Vector2(grip.x, grip.z) + along * t
	return closest.distance_to(Vector2(point.x, point.z))


## Stationary afterimage on the edge. It does not travel as a projectile.
func _paint_slash() -> void:
	var grip := _sword.global_position
	var tip := _sword.to_global(Vector3(BLADE_LENGTH, 0.0, 0.0))
	_emit_trail(grip.lerp(tip, 0.62))
	_emit_trail(tip)


func _pulse_arena() -> void:
	if is_instance_valid(_rune_material):
		var base := 0.55 + clampi(_level - 1, 0, LEVELS - 1) * 0.22
		_rune_material.emission_energy_multiplier = base + sin(_time * 2.2) * 0.18


func _check_wave_progress() -> void:
	if not result.is_empty() or _victory:
		return
	if _boss_defeated:
		_boss_defeated = false
		_drop_relic()
		return
	if _relic_active:
		return
	if _level_kills >= quota() and not _boss_pending and _boss_index < 0:
		_begin_boss_phase()


func _begin_boss_phase() -> void:
	_boss_pending = true
	_spawning_enabled = false
	for i in ENEMY_CAP:
		if _enemy_active[i] == 1 and _enemy_kinds[i] != KIND_BOSS:
			_enemy_active[i] = 0
			_enemy_nodes[i].hide()
	_show_banner("¡JEFE!\n%s" % get_boss_name(), 2.0)
	_spawn_boss()


func _enemy_spawning(delta: float) -> void:
	if not _spawning_enabled or _boss_pending or _boss_index >= 0:
		return
	if _level_kills >= quota():
		return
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
		_enemy_shot_cooldown[i] = CASTER_FIRST_SHOT if kind == KIND_CASTER else 0.0
		_enemy_nodes[i].position = at
		_enemy_nodes[i].rotation.y = atan2(-at.x, -at.z)
		_enemy_nodes[i].scale = Vector3.ONE * (1.55 if kind == KIND_BOSS else 1.0)
		_enemy_nodes[i].visible = true
		for k in ENEMY_KIND_COUNT:
			_enemy_kind_groups[i * ENEMY_KIND_COUNT + k].visible = k == kind
		if kind == KIND_BOSS:
			_show_boss_theme(i)
		var tint := _enemy_tint(kind)
		var material := _enemy_slot_materials[i]
		material.albedo_color = tint
		material.emission = tint
		_enemy_bars[i].visible = true
		_enemy_bars[i].position.y = 1.55 if kind == KIND_BOSS else 1.16
		_update_bar(i)
		_spawn_total += 1
		return i
	return -1


func _spawn_boss() -> void:
	var theme := clampi(_level - 1, 0, LEVELS - 1)
	var away := _facing if _facing.length_squared() > 0.01 else Vector3(0, 0, -1)
	var at := (-away).normalized() * 3.4
	at.y = 0.0
	var index := _spawn_enemy(at, BOSS_HP[theme], 0.95 + theme * 0.08, KIND_BOSS)
	_boss_index = index
	_boss_pending = index >= 0


func _show_boss_theme(slot: int) -> void:
	var theme := clampi(_level - 1, 0, LEVELS - 1)
	var base := slot * LEVELS
	for t in LEVELS:
		_boss_theme_groups[base + t].visible = t == theme


func _enemy_tint(kind: int) -> Color:
	var theme := clampi(_level - 1, 0, LEVELS - 1)
	if kind == KIND_BOSS:
		return THEME_BOSS[theme]
	var palette: Array = THEME_KIND[theme]
	return palette[clampi(kind, 0, palette.size() - 1)]


func _nearest_enemy() -> int:
	var nearest := -1
	var best := 1.0e9
	for i in ENEMY_CAP:
		if _enemy_active[i] == 0:
			continue
		var distance := _enemy_pos[i].distance_squared_to(_hero.position)
		if distance < best:
			best = distance
			nearest = i
	return nearest


func _spawn_shot(origin: Vector3, direction: Vector3) -> int:
	for i in SHOT_CAP:
		if _shot_active[i] == 1:
			continue
		_shot_active[i] = 1
		_shot_pos[i] = origin
		_shot_dir[i] = direction
		_shot_life[i] = CASTER_SHOT_LIFE
		_shot_nodes[i].position = origin
		_shot_nodes[i].visible = true
		return i
	return -1


func _advance_shots(delta: float) -> void:
	for i in SHOT_CAP:
		if _shot_active[i] == 0:
			continue
		_shot_pos[i] += _shot_dir[i] * CASTER_SHOT_SPEED * delta
		_shot_nodes[i].position = _shot_pos[i]
		_shot_life[i] -= delta
		if _shot_life[i] <= 0.0 or absf(_shot_pos[i].x) > ARENA_HALF + 0.6 or absf(_shot_pos[i].z) > ARENA_HALF + 0.6:
			_deactivate_shot(i)
			continue
		var dx := _hero.position.x - _shot_pos[i].x
		var dz := _hero.position.z - _shot_pos[i].z
		if dx * dx + dz * dz < CASTER_SHOT_HIT * CASTER_SHOT_HIT and _invincible <= 0.0 and _dash_timer <= 0.0:
			_deactivate_shot(i)
			if _hurt_hero():
				return


func _deactivate_shot(index: int) -> void:
	_shot_active[index] = 0
	_shot_nodes[index].hide()


func _hurt_hero() -> bool:
	health -= 1
	_invincible = _grace
	_hit_flash = 0.45
	_play(HIT)
	if health <= 0:
		result = "El pulso se apagó"
		_clear_pools()
		_boss_index = -1
		_boss_pending = false
		# A wave/level banner must not freeze over the defeat screen.
		if is_instance_valid(_banner):
			_banner.visible = false
			_banner_life = 0.0
		return true
	return false


func _hurt_enemy(index: int, at: Vector3) -> void:
	_enemy_hp[index] -= _damage
	_emit_flash(at)
	if _enemy_hp[index] <= 0:
		_kill_enemy(index)
	else:
		_update_bar(index)


func _kill_enemy(index: int) -> void:
	_enemy_active[index] = 0
	_enemy_nodes[index].hide()
	_emit_pop(_enemy_pos[index])
	if _enemy_kinds[index] == KIND_BOSS:
		_relic_origin = _enemy_pos[index]
		_boss_defeated = true
		_boss_index = -1
		_boss_pending = false
	else:
		_level_kills += 1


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
		var bob := sin(_time * 6.0 + i * 0.7) * 0.03
		if _enemy_kinds[i] == KIND_BOSS:
			bob = sin(_time * 3.2 + i) * 0.05
		_enemy_nodes[i].position = _enemy_pos[i] + Vector3(0.0, bob, 0.0)
		if _enemy_kinds[i] == KIND_CASTER:
			_enemy_shot_cooldown[i] = maxf(_enemy_shot_cooldown[i] - delta, 0.0)
			if distance <= CASTER_FIRE_RANGE and distance >= CASTER_MIN_RANGE and _enemy_shot_cooldown[i] <= 0.0:
				_enemy_shot_cooldown[i] = CASTER_FIRE_CADENCE
				_spawn_shot(_enemy_pos[i] + Vector3(0.0, 0.85, 0.0), goal / distance)
		var touch := 0.72 if _enemy_kinds[i] == KIND_BOSS else 0.58
		if distance < touch and _invincible <= 0.0:
			if _enemy_kinds[i] != KIND_BOSS:
				_enemy_active[i] = 0
				_enemy_nodes[i].hide()
				_level_kills += 1
			# Push the swordsman out of the hitbox so a boss cannot stunlock.
			if distance > 0.001:
				_hero.position -= goal / distance * 1.1
				_hero.position.x = clampf(_hero.position.x, -ARENA_HALF, ARENA_HALF)
				_hero.position.z = clampf(_hero.position.z, -ARENA_HALF, ARENA_HALF)
			if _hurt_hero():
				return


func _update_bar(index: int) -> void:
	var fraction := clampf(float(_enemy_hp[index]) / float(maxi(_enemy_hp_max[index], 1)), 0.0, 1.0)
	var fill := _enemy_bar_fills[index]
	fill.scale = Vector3(maxf(fraction, 0.0001), 1.0, 1.0)
	fill.position.x = -0.25 * (1.0 - fraction)


func _drop_relic() -> void:
	_boss_index = -1
	_boss_pending = false
	_clear_pools()
	_offer_closes_run = _level >= LEVELS
	_spawning_enabled = false
	_roll_drop()
	_show_dropped_relic()
	_relic_active = true
	_relic_arm = RELIC_ARM
	_show_banner("RECOGE LA RELIQUIA", 0.0)


func _roll_drop() -> void:
	for i in range(RELIC_COUNT - 1, 0, -1):
		var swap := _rng.randi_range(0, i)
		var held := _relic_deck[i]
		_relic_deck[i] = _relic_deck[swap]
		_relic_deck[swap] = held
	_dropped_relic = _relic_deck[0]
	for i in range(UPGRADES - 1, 0, -1):
		var swap := _rng.randi_range(0, i)
		var held := _deck[i]
		_deck[i] = _deck[swap]
		_deck[swap] = held
	_dropped_upgrade = _deck[0]
	for i in UPGRADES:
		if not _upgrade_capped(_deck[i]):
			_dropped_upgrade = _deck[i]
			break


func _upgrade_capped(id: int) -> bool:
	match id:
		0:
			return _damage >= DAMAGE_MAX
		1:
			return _swing_duration <= SWING_DURATION_MIN and _fire_cooldown <= FIRE_COOLDOWN_MIN
		2:
			return _move_speed >= MOVE_SPEED_MAX
		3:
			return health >= MAX_HEALTH and _grace >= GRACE_MAX
		4:
			return _reach_bonus >= REACH_MAX
		5:
			return _dash_gap <= DASH_COOLDOWN_MIN and _dash_seconds >= DASH_SECONDS_MAX
		_:
			return true


func _apply_upgrade(id: int) -> void:
	match id:
		0:
			_damage = mini(_damage + 1, DAMAGE_MAX)
			_refresh_blade_glow()
		1:
			_fire_cooldown = maxf(_fire_cooldown - CADENCE_COOLDOWN_STEP, FIRE_COOLDOWN_MIN)
			_swing_duration = maxf(_swing_duration - CADENCE_SWING_STEP, SWING_DURATION_MIN)
		2:
			_move_speed = minf(_move_speed + SPEED_STEP, MOVE_SPEED_MAX)
		3:
			health = MAX_HEALTH
			_grace = minf(_grace + 0.55, GRACE_MAX)
		4:
			_reach_bonus = minf(_reach_bonus + REACH_STEP, REACH_MAX)
			_refresh_reach()
		5:
			_dash_gap = maxf(_dash_gap - 0.21, DASH_COOLDOWN_MIN)
			_dash_seconds = minf(_dash_seconds + 0.12, DASH_SECONDS_MAX)
			_dash_boost = minf(_dash_boost + 0.7, DASH_BOOST_MAX)
		_:
			return
	_last_power_up = POWER_NAMES[id]


func _refresh_reach() -> void:
	if not is_instance_valid(_sword):
		return
	_sword.scale = Vector3(1.0 + _reach_bonus * 1.2, 1.0, 1.0)


func _refresh_blade_glow() -> void:
	var mat := _sword_blade.material_override as StandardMaterial3D
	if mat == null:
		return
	mat.emission_energy_multiplier = 0.7 + float(_damage - 1) * 1.6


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
	_boss_index = -1
	_hide_relics()


func _show_dropped_relic() -> void:
	var at := _relic_origin
	at.x = clampf(at.x, -ARENA_HALF + 0.7, ARENA_HALF - 0.7)
	at.z = clampf(at.z, -ARENA_HALF + 0.7, ARENA_HALF - 0.7)
	at.y = 0.42
	var relic := _relics[0]
	relic.position = at
	relic.rotation.y = 0.0
	relic.show()
	var form := _dropped_relic
	for shape in RELIC_COUNT:
		_relic_forms[shape].visible = shape == form


func _tick_relic(delta: float) -> void:
	if not _relic_active:
		return
	_relic_arm = maxf(_relic_arm - delta, 0.0)
	var relic := _relics[0]
	relic.position.y = 0.42 + sin(_time * 2.4) * 0.08
	relic.rotation.y = _time * 0.9
	if _relic_arm > 0.0:
		return
	var dx := _hero.position.x - relic.position.x
	var dz := _hero.position.z - relic.position.z
	if dx * dx + dz * dz <= RELIC_PICKUP * RELIC_PICKUP:
		_collect_relic()


func _collect_relic() -> void:
	var relic_name := RELIC_NAMES[_dropped_relic]
	_apply_upgrade(_dropped_upgrade)
	_power_ups += 1
	_relic_active = false
	_hide_relics()
	_play(CLEAR)
	var grant := "Te tocó: %s\n%s" % [_last_power_up, POWER_DETAILS[_dropped_upgrade]]
	if _offer_closes_run:
		_offer_closes_run = false
		_victory = true
		_show_banner("¡ARENA CONQUISTADA!\n%s\n%s" % [relic_name, grant], 0.0)
		_apply_victory_look()
		return
	_level += 1
	_level_kills = 0
	_hero.position = Vector3.ZERO
	_apply_level_visuals()
	_reset_wave()
	_show_banner("¡NIVEL %d · %s!\n%s" % [_level, get_theme_name(), grant], 2.6)


func _hide_relics() -> void:
	_relic_active = false
	for i in _relics.size():
		_relics[i].hide()


func _build_relics() -> void:
	var plinth_mat := _glow_material(Color("d7c4a2"), 0.25)
	for form in RELIC_COUNT:
		_relic_materials.append(_glow_material(RELIC_COLORS[form], 1.5))
	var root := Node3D.new()
	root.name = "Relic0"
	root.visible = false
	add_child(root)
	_part(root, _cyl_mesh(0.22, 0.34, 0.18), Vector3(0.0, -0.42, 0.0), plinth_mat)
	_relics.append(root)
	for form in RELIC_COUNT:
		var shape := Node3D.new()
		shape.visible = false
		root.add_child(shape)
		_dress_relic(shape, form)
		_relic_forms.append(shape)


func _dress_relic(shape: Node3D, form: int) -> void:
	var mat := _relic_materials[form]
	match form:
		0:
			var shard := _part(shape, _box_mesh(Vector3(0.22, 0.7, 0.14)), Vector3(0.0, 0.16, 0.0), mat)
			shard.rotation.z = 0.45
		1:
			_part(shape, _sphere_mesh(0.32), Vector3(0.0, 0.12, 0.0), mat)
		2:
			_part(shape, _cyl_mesh(0.28, 0.18, 0.22), Vector3(0.0, -0.02, 0.0), mat)
			_part(shape, _box_mesh(Vector3(0.16, 0.38, 0.16)), Vector3(0.0, 0.28, 0.0), mat)
		3:
			_part(shape, _box_mesh(Vector3(0.36, 0.14, 0.36)), Vector3(0.0, -0.08, 0.0), mat)
			_part(shape, _box_mesh(Vector3(0.24, 0.28, 0.24)), Vector3(0.0, 0.12, 0.0), mat)
			_part(shape, _sphere_mesh(0.12), Vector3(0.0, 0.34, 0.0), mat)
		4:
			for side in [-1.0, 1.0]:
				var feather := _part(shape, _box_mesh(Vector3(0.1, 0.62, 0.04)), Vector3(side * 0.16, 0.18, 0.0), mat)
				feather.rotation.z = side * 0.4
			_part(shape, _box_mesh(Vector3(0.08, 0.7, 0.04)), Vector3(0.0, 0.22, 0.0), mat)
		5:
			var flint := _part(shape, _box_mesh(Vector3(0.5, 0.16, 0.22)), Vector3(0.0, 0.04, 0.0), mat)
			flint.rotation.y = 0.4
			flint.rotation.z = 0.3
		6:
			_part(shape, _sphere_mesh(0.28), Vector3(0.0, 0.1, 0.0), mat)
			_part(shape, _box_mesh(Vector3(0.1, 0.36, 0.1)), Vector3(0.0, 0.08, 0.0), _relic_materials[0])
		7:
			var ring := _part(shape, _cyl_mesh(0.3, 0.3, 0.08), Vector3(0.0, 0.08, 0.0), mat)
			ring.rotation.x = PI * 0.5
			_part(shape, _sphere_mesh(0.14), Vector3(0.0, 0.08, 0.0), mat)
		_:
			return


func _gain_power_up() -> void:
	_apply_upgrade(_rng.randi_range(0, UPGRADES - 1))
	_power_ups += 1


func _reset_wave() -> void:
	_spawn_timer = 0.35
	_attack_timer = 0.0
	_invincible = 0.0
	_swing_timer = 0.0
	_swing_kind = -1
	_swing_progress = 0.0
	_boss_index = -1
	_boss_pending = false
	_boss_defeated = false
	_spawning_enabled = true
	_hero.position = Vector3.ZERO
	_hero_body.position.y = 0.0
	_pose_sword(IDLE_YAW, IDLE_PITCH)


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
	_environment.background_color = THEME_BG[index]
	_environment.ambient_light_color = THEME_AMBIENT[index]
	_environment.fog_light_color = THEME_FOG[index]
	_environment.fog_density = 0.014 + index * 0.003
	_sun.light_color = THEME_SUN[index]
	_floor_material.albedo_color = THEME_FLOOR[index]
	_grid_material.albedo_color = THEME_GRID[index]
	_edge_material.albedo_color = THEME_EDGE[index]
	_edge_material.emission = THEME_EDGE[index]
	_rune_material.albedo_color = THEME_RUNE[index]
	_rune_material.emission = THEME_RUNE[index]
	_torch_flame_material.albedo_color = THEME_TORCH[index]
	_torch_flame_material.emission = THEME_TORCH[index]
	_banner_a_material.albedo_color = THEME_EDGE[index].darkened(0.35)
	_banner_a_material.emission = THEME_EDGE[index].darkened(0.35)
	_banner_b_material.albedo_color = THEME_FOG[index].lightened(0.15)
	_banner_b_material.emission = THEME_FOG[index].lightened(0.15)
	_shot_material.albedo_color = THEME_EDGE[index]
	_shot_material.emission = THEME_EDGE[index]
	for i in _torch_lights.size():
		_torch_lights[i].light_color = THEME_TORCH[index]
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
	_floor_material = _material(FLOOR, false)
	_box(Vector3(ARENA_HALF * 2.0 + 2.4, 0.2, ARENA_HALF * 2.0 + 2.4), Vector3(0, -0.11, 0), FLOOR, false).material_override = _floor_material
	_grid_material = _material(GRID, false)
	var grid_transforms: Array[Transform3D] = []
	for k in range(-4, 5):
		var offset := k * 1.24
		grid_transforms.append(Transform3D(Basis().scaled(Vector3(0.035, 0.012, ARENA_HALF * 2.0)), Vector3(offset, 0.003, 0)))
		grid_transforms.append(Transform3D(Basis().scaled(Vector3(ARENA_HALF * 2.0, 0.012, 0.035)), Vector3(0, 0.003, offset)))
	_multimesh(_unit_box(), _grid_material, grid_transforms)
	_edge_material = _material(EDGE, true)
	var edge_transforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		edge_transforms.append(Transform3D(Basis().scaled(Vector3(ARENA_HALF * 2.0 + 0.2, 0.05, 0.08)), Vector3(0, 0.02, side * ARENA_HALF)))
		edge_transforms.append(Transform3D(Basis().scaled(Vector3(0.08, 0.05, ARENA_HALF * 2.0 + 0.2)), Vector3(side * ARENA_HALF, 0.02, 0)))
	_multimesh(_unit_box(), _edge_material, edge_transforms)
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


## Team banners on the four diagonals. Materials are retained so themes can recolor them.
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
	_banner_a_material = _glow_material(BANNER_A, 0.18)
	_banner_b_material = _glow_material(BANNER_B, 0.18)
	_multimesh(pole_mesh, _glow_material(HERO_DARK, 0.2), poles)
	_multimesh(cloth_mesh, _banner_a_material, cloth_a)
	_multimesh(cloth_mesh, _banner_b_material, cloth_b)
	_multimesh(finial_mesh, _edge_material, finials)


## One torch per axis: a short pole, an emissive flame and a small omni light.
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
	_torch_flame_material = _glow_material(TORCH, 0.9)
	_multimesh(pole_mesh, _glow_material(STONE_LIGHT, 0.1), poles)
	_multimesh(flame_mesh, _torch_flame_material, flames)


## Emissive rune circle: 12 flat ticks as one MultiMesh around a thin ring.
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
	_hero_body.add_child(_mesh_box(Vector3(0.34, 0.1, 0.28), Vector3(0, 0.98, 0), STEEL_DARK))
	_hero_body.add_child(_mesh_box(Vector3(0.05, 0.13, 0.22), Vector3(0, 0.99, -0.02), EDGE))
	for side in [-1.0, 1.0]:
		var pauldron := _mesh_sphere(0.17, Vector3(side * 0.31, 0.68, 0), HERO_DARK)
		pauldron.scale = Vector3(1.0, 0.68, 1.0)
		_hero_body.add_child(pauldron)
		_hero_body.add_child(_mesh_box(Vector3(0.12, 0.045, 0.21), Vector3(side * 0.34, 0.74, 0), EDGE))
	_cape = _mesh_box(Vector3(0.5, 0.64, 0.05), Vector3(0, 0.42, -0.28), BANNER_A)
	_cape.rotation.x = 0.14
	_hero_body.add_child(_cape)
	_sword = Node3D.new()
	_sword.name = "Sword"
	_sword.position = Vector3(0.16, 0.7, 0.04)
	_hero_body.add_child(_sword)
	_sword.add_child(_mesh_box(Vector3(0.28, 0.06, 0.06), Vector3(-0.08, 0, 0), STEEL_DARK))
	_sword_guard = _mesh_box(Vector3(0.07, 0.26, 0.1), Vector3(0.1, 0, 0), STEEL)
	_sword.add_child(_sword_guard)
	var blade_span := BLADE_LENGTH - 0.16
	_sword_blade = _mesh_box(Vector3(blade_span, 0.1, 0.04), Vector3(0.16 + blade_span * 0.5, 0, 0), STEEL)
	_sword_blade.material_override = _glow_material(STEEL, 0.7)
	_sword.add_child(_sword_blade)
	_sword.add_child(_mesh_box(Vector3(0.1, 0.05, 0.025), Vector3(BLADE_LENGTH, 0, 0), EDGE))
	_pose_sword(IDLE_YAW, IDLE_PITCH)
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
	_boss_accent_material = _glow_material(Color("ffe8a0"), 2.4)
	# Body / head / arm meshes for the five themed bosses.
	_boss_body_meshes = [
		_box_mesh(Vector3(0.7, 0.85, 0.55)),
		_cyl_mesh(0.22, 0.42, 0.9),
		_box_mesh(Vector3(0.55, 1.05, 0.4)),
		_cyl_mesh(0.12, 0.48, 1.0),
		_box_mesh(Vector3(0.8, 0.7, 0.6)),
	]
	_boss_head_meshes = [
		_box_mesh(Vector3(0.42, 0.32, 0.36)),
		_sphere_mesh(0.28),
		_box_mesh(Vector3(0.34, 0.38, 0.34)),
		_sphere_mesh(0.24),
		_box_mesh(Vector3(0.5, 0.28, 0.4)),
	]
	_boss_arm_meshes = [
		_box_mesh(Vector3(0.18, 0.7, 0.18)),
		_box_mesh(Vector3(0.16, 0.85, 0.16)),
		_box_mesh(Vector3(0.12, 0.9, 0.12)),
		_box_mesh(Vector3(0.14, 0.95, 0.14)),
		_box_mesh(Vector3(0.2, 0.75, 0.2)),
	]


func _build_enemy_pool() -> void:
	_enemy_pos.resize(ENEMY_CAP)
	_enemy_hp.resize(ENEMY_CAP)
	_enemy_hp_max.resize(ENEMY_CAP)
	_enemy_speed.resize(ENEMY_CAP)
	_enemy_active.resize(ENEMY_CAP)
	_enemy_kinds.resize(ENEMY_CAP)
	_enemy_struck.resize(ENEMY_CAP)
	_enemy_shot_cooldown.resize(ENEMY_CAP)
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
			if kind == KIND_BOSS:
				_build_boss_parts(group, i, material)
			else:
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
		KIND_BRUTE:
			_part(group, _brute_torso_mesh, Vector3(0, 0.29, 0), material)
			_part(group, _brute_head_mesh, Vector3(0, 0.63, 0), material)
			var club := _part(group, _brute_club_mesh, Vector3(0.36, 0.46, 0.04), material)
			club.rotation.z = -0.35
		_:
			pass


## Five themed boss silhouettes under one KIND_BOSS group; only the active theme shows.
func _build_boss_parts(group: Node3D, slot: int, material: StandardMaterial3D) -> void:
	for theme in LEVELS:
		var theme_group := Node3D.new()
		theme_group.name = "Boss%dTheme%d" % [slot, theme]
		theme_group.hide()
		group.add_child(theme_group)
		_boss_theme_groups.append(theme_group)
		_part(theme_group, _boss_body_meshes[theme], Vector3(0, 0.45, 0), material)
		_part(theme_group, _boss_head_meshes[theme], Vector3(0, 1.05, 0), material)
		var arm_l := _part(theme_group, _boss_arm_meshes[theme], Vector3(-0.42, 0.55, 0.05), material)
		var arm_r := _part(theme_group, _boss_arm_meshes[theme], Vector3(0.42, 0.55, 0.05), material)
		arm_l.rotation.z = 0.35
		arm_r.rotation.z = -0.35
		match theme:
			0: # Forest golem: moss crown.
				_part(theme_group, _box_mesh(Vector3(0.5, 0.18, 0.2)), Vector3(0, 1.28, 0), _boss_accent_material)
			1: # Fire demon: horns and flame core.
				_part(theme_group, _box_mesh(Vector3(0.08, 0.34, 0.08)), Vector3(-0.16, 1.28, 0), _boss_accent_material)
				_part(theme_group, _box_mesh(Vector3(0.08, 0.34, 0.08)), Vector3(0.16, 1.28, 0), _boss_accent_material)
				_part(theme_group, _sphere_mesh(0.16), Vector3(0, 0.55, 0.28), _boss_accent_material)
			2: # Frozen skeleton: ribs and ice crown.
				_part(theme_group, _box_mesh(Vector3(0.45, 0.08, 0.08)), Vector3(0, 0.7, 0.18), _boss_accent_material)
				_part(theme_group, _box_mesh(Vector3(0.45, 0.08, 0.08)), Vector3(0, 0.5, 0.18), _boss_accent_material)
				_part(theme_group, _box_mesh(Vector3(0.12, 0.28, 0.12)), Vector3(0, 1.3, 0), _boss_accent_material)
			3: # Shadow reaper: scythe.
				var scythe := _part(theme_group, _box_mesh(Vector3(0.08, 1.1, 0.08)), Vector3(0.55, 0.7, 0), _boss_accent_material)
				scythe.rotation.z = -0.45
				_part(theme_group, _box_mesh(Vector3(0.45, 0.1, 0.08)), Vector3(0.75, 1.15, 0), _boss_accent_material)
			_: # Storm titan: shoulder bolts.
				_part(theme_group, _box_mesh(Vector3(0.55, 0.12, 0.12)), Vector3(0, 0.9, 0), _boss_accent_material)
				_part(theme_group, _sphere_mesh(0.12), Vector3(-0.38, 0.95, 0), _boss_accent_material)
				_part(theme_group, _sphere_mesh(0.12), Vector3(0.38, 0.95, 0), _boss_accent_material)


func _build_shot_pool() -> void:
	_shot_pos.resize(SHOT_CAP)
	_shot_dir.resize(SHOT_CAP)
	_shot_life.resize(SHOT_CAP)
	_shot_active.resize(SHOT_CAP)
	_shot_material = _caster_focus_material
	for i in SHOT_CAP:
		var node := MeshInstance3D.new()
		node.name = "Shot%d" % i
		node.mesh = _caster_orb_mesh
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


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _sphere_mesh(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return mesh


func _cyl_mesh(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh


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
