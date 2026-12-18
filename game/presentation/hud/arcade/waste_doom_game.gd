extends Node3D
## "Infernal Resources": self-contained Doom-like fifth WasteStation cartridge.
##
## A compact corporate-hell FPS: first-person camera, pistol and shotgun,
## four rooms plus a secret, imp/brute/boss silhouettes, two keycards and doors,
## armor/health/ammo pickups and an exit portal. Everything is generated from
## primitives and code: no copied Doom or external assets.
##
## Public API used by the TV adapter:
##   start(camera), stop(), status(), step(delta, direction), shoot(), jump(),
##   use(), look(), is_victory(), is_game_over(), restart(), get_menu_data().
##
## step() only mutates preallocated state. All nodes, materials and pools are
## built in _ready(); _tick_* helpers never allocate nodes or arrays. The
## headless test audits those functions and checks pool sizes over 600 frames.

const SFX_SHOOT := preload("res://game/presentation/hud/arcade/sounds/infernal/shoot.wav")
const SFX_RELOAD := preload("res://game/presentation/hud/arcade/sounds/infernal/reload.wav")
const SFX_USE := preload("res://game/presentation/hud/arcade/sounds/infernal/use.wav")
const SFX_ENEMY_HIT := preload("res://game/presentation/hud/arcade/sounds/infernal/enemy_hit.wav")
const SFX_HURT := preload("res://game/presentation/hud/arcade/sounds/infernal/hurt.wav")
const SFX_PICKUP := preload("res://game/presentation/hud/arcade/sounds/infernal/pickup.wav")
const SFX_CLEAR := preload("res://game/presentation/hud/arcade/sounds/infernal/clear.wav")
const HudScript := preload("res://game/presentation/hud/arcade/waste_doom_hud.gd")

const GAME_META := {
	"id": "infernal_resources",
	"title": "INFERNAL RESOURCES",
	"tagline": "El infierno también tiene departamento de bienestar.",
	"icon_draw_key": "horned_crt",
	"menu_colors": {
		"bg": Color("0b0710"),
		"panel": Color("16101c"),
		"accent": Color("ffb43c"),
		"danger": Color("e0472f"),
		"ink": Color("f6efdf"),
	},
	"credits": [
		"Dirección creativa: Comité de Sinergia (sin agenda)",
		"Diseño de niveles: Recursos Humanos, sin supervisión",
		"Motor de almas: pasante no remunerado",
		"Iluminación: luz al final del túnel, externalizada",
		"Control de calidad: cero bugs (todos firmaron NDA)",
		"Agradecimiento especial: café de la sala 4B",
		"Ningún demonio fue sindicalizado en esta producción.",
	],
}

const IMP := 0
const BRUTE := 1
const BOSS := 2

const KEY_BLUE := 0
const KEY_RED := 1
const KEY_COUNT := 2
const DOOR_COUNT := 2
const ENEMY_COUNT := 4
const PICKUP_COUNT := 6
const PROJECTILE_COUNT := 12
const TRACER_COUNT := 8

const EYE_HEIGHT := 1.62
const JUMP_SPEED := 5.6
const GRAVITY := 16.0
const PLAYER_RADIUS := 0.34
const MAX_HEALTH := 100.0
const MAX_ARMOR := 100.0
const START_POS := Vector3(-5.6, 0, 0.0)
const START_YAW := -PI * 0.5
const EXIT_POS := Vector3(32.0, 0.0, 15.0)
const SECRET_POS := Vector3(10.0, 0.0, -8.0)

const ENEMY_KINDS := [IMP, IMP, BRUTE, BOSS]
const ENEMY_HOMES := [
	Vector3(11.0, 0, 3.0),
	Vector3(5.0, 0, -5.0),
	Vector3(11.0, 0, 16.0),
	Vector3(31.6, 0, 18.2),
]
const ENEMY_HP := [32.0, 32.0, 95.0, 230.0]
const ENEMY_SPEED := [2.1, 2.1, 1.3, 1.0]
const ENEMY_REACH := [5.4, 5.4, 4.0, 7.4]
const ENEMY_DAMAGE := [7.0, 7.0, 11.0, 15.0]
const ENEMY_RADIUS := [0.44, 0.44, 0.78, 1.06]
const ENEMY_LABELS := ["IMP", "IMP", "BRUTE", "CEO"]

const PICKUP_KINDS := [0, 3, 2, 1, 0, 2]
const PICKUP_POSITIONS := [
	Vector3(-6.5, 0, 4.0),
	Vector3(-3.2, 0, -3.4),
	Vector3(13.5, 0, -5.0),
	Vector3(10.0, 0, -9.6),
	Vector3(5.0, 0, 18.0),
	Vector3(31.0, 0, 20.0),
]
const PICKUP_AMOUNTS := [30, 1, 0, 50, 30, 0]

const KEY_POSITIONS := [Vector3(-1.8, 0, 2.6), Vector3(12.0, 0, 5.0)]
const DOOR_POSITIONS := [Vector3(2.0, 0, 0.0), Vector3(11.5, 0, 8.0)]
const DOOR_REQUIRED := [KEY_BLUE, KEY_RED]
const DOOR_NAMES := ["RRHH", "CFO"]

const ROOM_NAMES := [
	"Recepción del Piso 13",
	"Sala de Sinergia",
	"Archivo de Despidos",
	"Junta Eterna",
]
const ROOM_RECTS := [
	Rect2(-8.0, -6.0, 10.0, 12.0),
	Rect2(2.0, -8.0, 14.0, 16.0),
	Rect2(2.0, 8.0, 14.0, 12.0),
	Rect2(20.0, 8.0, 14.0, 14.0),
]

const PELLET_X := [0.0, 0.045, -0.045, 0.075, -0.075, 0.02, -0.02]
const PELLET_Y := [0.0, 0.03, -0.03, -0.02, 0.02, 0.07, -0.07]

const WALL := Color("2a2230")
const WALL_LIGHT := Color("403244")
const FLOOR := Color("584a52")
const FLOOR_ALT := Color("3a333d")
const METAL := Color("71675f")
const HAZARD := Color("e0a52e")
const BLOOD := Color("8f2f2a")
const HELL := Color("c24a31")
const BLUE := Color("3f8fff")
const RED := Color("ef4b3d")
const GREEN := Color("7ee08a")
const GOLD := Color("ffc65c")

var _sound := AudioStreamPlayer.new()
var _camera: Camera3D
var _env := Environment.new()
var _sun: DirectionalLight3D
var _level: Node3D
var _enemy_root: Node3D
var _pickup_root: Node3D
var _projectile_root: Node3D
var _tracer_root: Node3D
var _muzzle_light: OmniLight3D

var _hud_layer: CanvasLayer
var _hud: Control

var _started := false
var _victory := false
var _game_over := false
var _credits := false
var _time := 0.0
var _bob := 0.0
var _recoil := 0.0
var _muzzle := 0.0
var _damage_flash := 0.0
var _hit_marker := 0.0
var _message := ""
var _message_timer := 0.0
var _room := 0
var _kills := 0
var _secret_found := false

var _player := START_POS
var _yaw := START_YAW
var _pitch := 0.0
var _vertical_speed := 0.0
var _health := MAX_HEALTH
var _armor := 0.0
var _bullets := 48
var _shells := 12
var _weapon := 0
var _owned: Array[bool] = [true, false]
var _fire_cooldown := 0.0

var _keys: Array[bool] = [false, false]
var _door_open: Array[bool] = [false, false]
var _door_t: Array[float] = [0.0, 0.0]
var _door_nodes: Array[Node3D] = []
var _door_rects: Array[Rect2] = []

var _pickup_active: Array[bool] = []
var _pickup_nodes: Array[Node3D] = []
var _key_taken: Array[bool] = [false, false]
var _key_nodes: Array[Node3D] = []
var _secret_panel: Node3D
var _secret_rect := Rect2()

var _enemy_active: Array[bool] = []
var _enemy_hp: Array[float] = []
var _enemy_pos: Array[Vector3] = []
var _enemy_yaw: Array[float] = []
var _enemy_awake: Array[bool] = []
var _enemy_cooldown: Array[float] = []
var _enemy_flash: Array[float] = []
var _enemy_nodes: Array[Node3D] = []
var _enemy_bar_fills: Array[MeshInstance3D] = []

var _proj_active: Array[bool] = []
var _proj_pos: Array[Vector3] = []
var _proj_vel: Array[Vector3] = []
var _proj_life: Array[float] = []
var _proj_damage: Array[float] = []
var _proj_nodes: Array[Node3D] = []

var _tracer_active: Array[bool] = []
var _tracer_life: Array[float] = []
var _tracer_nodes: Array[Node3D] = []

var _solid_rects: Array[Rect2] = []

var _exit_active := false
var _exit_node: Node3D
var _exit_ring: Node3D
var _exit_core: MeshInstance3D
var _exit_mat: StandardMaterial3D
var _exit_label: Label3D
var _weapon_root: Node3D
var _pistol: Node3D
var _shotgun: Node3D
var _muzzle_flash: MeshInstance3D

var _floor_texture: ImageTexture


func _ready() -> void:
	_sound.volume_db = -11.0
	add_child(_sound)
	_build_environment()
	_floor_texture = _make_checker_texture()
	_level = Node3D.new()
	_level.name = "Level"
	add_child(_level)
	_build_level()
	_build_secret()
	_build_doors()
	_build_keys()
	_build_pickups()
	_build_enemies()
	_build_projectiles()
	_build_tracers()
	_build_exit()
	_build_muzzle_light()
	_build_view_weapons()
	_build_hud()
	_reset_run()
	if _hud_layer != null:
		_hud_layer.visible = false


# --- Public API -------------------------------------------------------------------

## Begins a run and takes over [param camera] for the first-person view.
func start(camera: Camera3D) -> void:
	_camera = camera
	_started = true
	show()
	_reset_run()
	if is_instance_valid(_camera):
		_camera.environment = _env
		_camera.near = 0.05
		_camera.far = 85.0
		_camera.fov = 72.0
		_camera.current = true
		_muzzle_light.light_energy = 0.0
		_muzzle_light.visible = true
	_show_hud(true)
	_message = "Bienvenido al Piso 13. Firma aquí."
	_message_timer = 4.0
	step(0.0, Vector2.ZERO)


## Releases the camera and hides the HUD; the built level stays reusable.
func stop() -> void:
	_started = false
	_credits = false
	if is_instance_valid(_camera):
		_camera.environment = null
	_muzzle_light.light_energy = 0.0
	_muzzle_light.visible = false
	_show_hud(false)
	hide()


## Short line for the TV score label.
func status() -> String:
	if _game_over:
		return "GAME OVER · RRHH canceló tu contrato · R para reintentar"
	if _victory:
		return "VICTORIA · %d bajas · secreto %s · R para reiniciar" % [
			_kills, "sí" if _secret_found else "no"]
	var keys := "%s/%s" % ["A" if _keys[KEY_BLUE] else "-", "R" if _keys[KEY_RED] else "-"]
	return "HP %d · ARM %d · %d balas · %s · Llaves %s · %s · Bajas %d/%d" % [
		int(_health), int(_armor), _ammo_for_weapon(), get_weapon_name(), keys,
		get_room_name(), _kills, ENEMY_COUNT]


## Advances one frame. [param direction] is (strafe, forward) where -Y is forward.
func step(delta: float, direction: Vector2) -> void:
	if not _started:
		return
	delta = clampf(delta, 0.0, 0.05)
	_time += delta
	if not _game_over and not _victory:
		_tick_player(delta, direction)
		_tick_enemies(delta)
		_tick_projectiles(delta)
		_tick_pickups()
		_tick_doors(delta)
	if _exit_active and _near(EXIT_POS, 1.05):
		_win()
	_tick_effects(delta)
	_tick_camera(delta)
	_tick_hud()


## Fires the current weapon. Hitscan with a fixed spread; pooled tracers only.
func shoot() -> void:
	if not _started or _game_over or _victory or _fire_cooldown > 0.0:
		return
	if _ammo_for_weapon() <= 0:
		_set_message("Sin munición. Finch, pide un préstamo.", 2.0)
		_fire_cooldown = 0.25
		return
	if _weapon == 1:
		_shells -= 1
		_fire_cooldown = 0.72
	else:
		_bullets -= 1
		_fire_cooldown = 0.28
	_recoil = 1.0
	_muzzle = 0.07
	_play(SFX_SHOOT)
	var origin := _player + Vector3(0, EYE_HEIGHT - 0.10, 0)
	var pellets := 7 if _weapon == 1 else 1
	var damage := 12.0 if _weapon == 1 else 18.0
	var range := 22.0 if _weapon == 1 else 34.0
	var any_hit := false
	for pellet in pellets:
		var spread_x: float = PELLET_X[pellet] if _weapon == 1 else 0.0
		var spread_y: float = PELLET_Y[pellet] if _weapon == 1 else 0.0
		var dir := _shot_direction(spread_x, spread_y)
		var enemy := _trace_enemy(origin, dir, range)
		var end := origin + dir * minf(range, 12.0)
		if enemy >= 0:
			any_hit = true
			_damage_enemy(enemy, damage)
			end = _enemy_pos[enemy] + Vector3(0, 1.0, 0)
		_spawn_tracer(origin, end)
	if any_hit:
		_hit_marker = 0.16
		_play(SFX_ENEMY_HIT)


## Interacts with a door, the secret wall or the exit. Returns true when used.
func use() -> bool:
	if not _started or _game_over or _victory:
		return false
	if not _secret_found and _near(SECRET_POS, 2.35):
		_secret_found = true
		_play(SFX_USE)
		_set_message("Pared falsa: Auditoría interna abierta.", 3.2)
		return true
	for i in DOOR_COUNT:
		if not _near(DOOR_POSITIONS[i], 2.35):
			continue
		if _door_open[i]:
			_set_message("La puerta ya está abierta.", 1.6)
			return true
		var required: int = DOOR_REQUIRED[i]
		if _keys[required]:
			_door_open[i] = true
			_set_message("Puerta %s abierta. Bienvenido a la reunión." % DOOR_NAMES[i], 2.8)
			return true
		_set_message("Falta la tarjeta %s. RRHH no aprueba." % ("AZUL" if required == KEY_BLUE else "ROJA"), 3.0)
		return false
	if _near(EXIT_POS, 2.6):
		if _exit_active:
			_win()
			return true
		_set_message("El portal exige la cabeza del CEO.", 3.0)
		return false
	return false


func is_victory() -> bool:
	return _victory


func is_game_over() -> bool:
	return _game_over


func is_started() -> bool:
	return _started


func is_credits_visible() -> bool:
	return _credits


func show_credits(visible: bool = true) -> void:
	_credits = visible
	if visible:
		_hit_marker = 0.0
	if _hud != null:
		_hud.queue_redraw()


## Resets the whole run and resumes play. Keeps the camera and HUD state.
func restart() -> void:
	_reset_run()
	if _started:
		_show_hud(true)
		if is_instance_valid(_camera):
			_camera.environment = _env
			_camera.current = true
		step(0.0, Vector2.ZERO)
		_set_message("Nuevo contrato. Mismo infierno.", 3.0)


## Metadata for the shared TV menu; the adapter owns the actual menu layout.
func get_menu_data() -> Dictionary:
	return GAME_META


func get_credits_lines() -> Array:
	return GAME_META["credits"]


func get_health() -> float:
	return _health


func get_armor() -> float:
	return _armor


func get_ammo() -> int:
	return _ammo_for_weapon()


func get_weapon() -> int:
	return _weapon


func get_weapon_name() -> String:
	return "ESCOPETA" if _weapon == 1 else "PISTOLA"


func get_room_name() -> String:
	return ROOM_NAMES[_room]


func get_kills() -> int:
	return _kills


func get_enemy_count() -> int:
	return ENEMY_COUNT


func get_room_count() -> int:
	return ROOM_NAMES.size()


func get_pickup_count() -> int:
	return PICKUP_COUNT


func get_door_count() -> int:
	return DOOR_COUNT


func get_enemy_kind(index: int) -> int:
	return ENEMY_KINDS[index]


func is_enemy_alive(index: int) -> bool:
	return _enemy_active[index]


func has_key(index: int) -> bool:
	return _keys[index]


func is_door_open(index: int) -> bool:
	return _door_open[index]


func is_secret_found() -> bool:
	return _secret_found


func is_exit_active() -> bool:
	return _exit_active


func get_damage_flash() -> float:
	return _damage_flash


func get_bob() -> float:
	return _bob


func get_hit_marker() -> float:
	return _hit_marker


func get_message() -> String:
	return _message


func get_message_timer() -> float:
	return _message_timer


## Turns the first-person view. The screen calls this from mouse motion.
func turn(amount: float) -> void:
	_yaw += amount


func look(yaw_delta: float, pitch_delta: float) -> void:
	_yaw -= yaw_delta
	_pitch = clampf(_pitch + pitch_delta, -1.2, 1.2)


## Switches to a weapon the player owns. Returns true when it changed.
func set_weapon(index: int) -> bool:
	if index < 0 or index > 1 or not _owned[index]:
		return false
	_weapon = index
	_fire_cooldown = minf(_fire_cooldown, 0.18)
	_hit_marker = 0.0
	return true


## Jumps when the player is on the floor. Returns false in the air or when
## the run is not being played.
func jump() -> bool:
	if not _started or _game_over or _victory or _credits:
		return false
	if _player.y > 0.04:
		return false
	_vertical_speed = JUMP_SPEED
	return true


func cycle_weapon() -> void:
	_weapon = 1 if _weapon == 0 else 0
	if not _owned[_weapon]:
		_weapon = 0


# --- Tick helpers (allocation-free) -----------------------------------------------

func _tick_player(delta: float, direction: Vector2) -> void:
	var length := direction.length()
	if length > 1.0:
		direction /= length
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var motion := right * direction.x + forward * (-direction.y)
	var moving := motion.length_squared() > 0.0001
	if moving:
		motion = motion.normalized() * 4.2 * delta
		var nx := _player.x + motion.x
		if not _blocked(nx, _player.z):
			_player.x = nx
		var nz := _player.z + motion.z
		if not _blocked(_player.x, nz):
			_player.z = nz
	_bob += delta * (10.0 if moving else 2.4)
	_vertical_speed -= GRAVITY * delta
	_player.y += _vertical_speed * delta
	if _player.y <= 0.0:
		_player.y = 0.0
		_vertical_speed = 0.0
	_player.x = clampf(_player.x, -7.5, 33.5)
	_player.z = clampf(_player.z, -10.6, 21.6)
	_room = _room_from_position(_player.x, _player.z, _room)


func _tick_enemies(delta: float) -> void:
	for i in ENEMY_COUNT:
		if not _enemy_active[i]:
			continue
		var dx: float = _player.x - _enemy_pos[i].x
		var dz: float = _player.z - _enemy_pos[i].z
		var dist2 := dx * dx + dz * dz
		if dist2 < 144.0:
			_enemy_awake[i] = true
		if not _enemy_awake[i]:
			continue
		var kind: int = ENEMY_KINDS[i]
		var dist := sqrt(dist2)
		var node := _enemy_nodes[i]
		_enemy_yaw[i] = atan2(-dx, -dz)
		node.rotation.y = _enemy_yaw[i]
		if dist > ENEMY_REACH[kind]:
			var speed: float = ENEMY_SPEED[kind] * delta
			var mx: float = dx / maxf(dist, 0.001) * speed
			var mz: float = dz / maxf(dist, 0.001) * speed
			var nx: float = _enemy_pos[i].x + mx
			if not _blocked(nx, _enemy_pos[i].z):
				_enemy_pos[i] = Vector3(nx, _enemy_pos[i].y, _enemy_pos[i].z)
			var nz: float = _enemy_pos[i].z + mz
			if not _blocked(_enemy_pos[i].x, nz):
				_enemy_pos[i] = Vector3(_enemy_pos[i].x, _enemy_pos[i].y, nz)
			node.position = _enemy_pos[i]
		else:
			_enemy_cooldown[i] = maxf(_enemy_cooldown[i] - delta, 0.0)
			if _enemy_cooldown[i] <= 0.0:
				_enemy_cooldown[i] = 1.8 if kind != BOSS else 1.35
				_tick_enemy_attack(i, dx, dz)
		if _enemy_flash[i] > 0.0:
			_enemy_flash[i] = maxf(_enemy_flash[i] - delta, 0.0)
			node.scale = Vector3.ONE * (1.0 + _enemy_flash[i] * 0.65)
		else:
			node.scale = Vector3.ONE
		if _enemy_bar_fills[i].visible:
			_enemy_bar_fills[i].scale.x = maxf(_enemy_hp[i] / ENEMY_HP[i], 0.001)


func _tick_enemy_attack(index: int, dx: float, dz: float) -> void:
	var kind: int = ENEMY_KINDS[index]
	var shots := 3 if kind == BOSS else 1
	var target := _player + Vector3(0, 0.95, 0)
	var origin := _enemy_pos[index] + Vector3(0, 1.05, 0)
	var delta_pos := target - origin
	var base_dir := delta_pos.normalized() if delta_pos.length_squared() > 0.0001 else Vector3.DOWN
	for shot in shots:
		var dir := base_dir
		if shots > 1:
			dir = dir.rotated(Vector3.UP, (shot - 1) * 0.16)
		_spawn_projectile(origin, dir * (7.0 if kind == BOSS else 6.0), ENEMY_DAMAGE[kind])


func _tick_projectiles(delta: float) -> void:
	for i in PROJECTILE_COUNT:
		if not _proj_active[i]:
			continue
		_proj_pos[i] += _proj_vel[i] * delta
		_proj_life[i] -= delta
		var node := _proj_nodes[i]
		node.position = _proj_pos[i]
		node.rotate_y(delta * 8.0)
		if _blocked(_proj_pos[i].x, _proj_pos[i].z) or _proj_life[i] <= 0.0:
			_deactivate_projectile(i)
			continue
		var dx: float = _player.x - _proj_pos[i].x
		var dy: float = (_player.y + 0.95) - _proj_pos[i].y
		var dz: float = _player.z - _proj_pos[i].z
		if dx * dx + dy * dy + dz * dz < 0.36:
			_damage_player(_proj_damage[i])
			_deactivate_projectile(i)


func _deactivate_projectile(index: int) -> void:
	_proj_active[index] = false
	_proj_nodes[index].visible = false


func _tick_pickups() -> void:
	for i in PICKUP_COUNT:
		if not _pickup_active[i]:
			continue
		var pos: Vector3 = PICKUP_POSITIONS[i]
		var dx: float = _player.x - pos.x
		var dz: float = _player.z - pos.z
		_pickup_nodes[i].position.y = 0.58 + sin(_time * 2.1 + i) * 0.08
		_pickup_nodes[i].rotation.y = _time * 1.4 + i
		if dx * dx + dz * dz < 0.72:
			_grant_pickup(i)
	for i in KEY_COUNT:
		if _key_taken[i]:
			continue
		var key_pos: Vector3 = KEY_POSITIONS[i]
		var kx: float = _player.x - key_pos.x
		var kz: float = _player.z - key_pos.z
		_key_nodes[i].rotation.y = _time * 1.2 + i
		if kx * kx + kz * kz < 0.70:
			_key_taken[i] = true
			_keys[i] = true
			_key_nodes[i].visible = false
			_set_message("Tarjeta AZUL obtenida." if i == KEY_BLUE else "Tarjeta ROJA obtenida.", 3.0)


func _tick_doors(delta: float) -> void:
	for i in DOOR_COUNT:
		if not _door_open[i]:
			continue
		if _door_t[i] < 1.0:
			_door_t[i] = minf(_door_t[i] + delta * 1.7, 1.0)
			_door_nodes[i].position.y = _door_t[i] * 2.9
	if _secret_found and _secret_panel.position.y < 2.9:
		_secret_panel.position.y = minf(_secret_panel.position.y + delta * 1.9, 2.9)


func _tick_effects(delta: float) -> void:
	_recoil = maxf(_recoil - delta * 7.5, 0.0)
	_muzzle = maxf(_muzzle - delta, 0.0)
	_muzzle_light.light_energy = _muzzle * 18.0
	_damage_flash = maxf(_damage_flash - delta * 2.2, 0.0)
	_hit_marker = maxf(_hit_marker - delta, 0.0)
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	_message_timer = maxf(_message_timer - delta, 0.0)
	for i in TRACER_COUNT:
		if not _tracer_active[i]:
			continue
		_tracer_life[i] -= delta
		if _tracer_life[i] <= 0.0:
			_tracer_active[i] = false
			_tracer_nodes[i].visible = false
	_exit_ring.rotation.y = _time * 0.8
	if _exit_active:
		_exit_core.rotation.y = -_time * 1.7


func _tick_camera(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	var bob_y := sin(_bob) * 0.035
	_camera.position = _player + Vector3(0, EYE_HEIGHT + bob_y, 0)
	_camera.rotation = Vector3(_pitch, _yaw, 0)
	_place_view_weapon()
	var aim := Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))
	_muzzle_light.global_position = _player + Vector3(0, EYE_HEIGHT, 0) + aim * 0.7


func _tick_hud() -> void:
	if _hud != null:
		_hud.queue_redraw()


func _set_message(text: String, seconds: float) -> void:
	_message = text
	_message_timer = seconds


func _grant_pickup(index: int) -> void:
	var kind: int = PICKUP_KINDS[index]
	_pickup_active[index] = false
	_pickup_nodes[index].visible = false
	_play(SFX_RELOAD if kind == 2 or kind == 3 else SFX_PICKUP)
	match kind:
		0:
			_health = minf(MAX_HEALTH, _health + PICKUP_AMOUNTS[index])
			_set_message("Botiquín de bienestar: salud restaurada.", 2.4)
		1:
			_armor = minf(MAX_ARMOR, _armor + PICKUP_AMOUNTS[index])
			_set_message("Chaleco antibalas de RRHH: blindaje restaurado.", 2.4)
		2:
			_bullets += 18
			_shells += 6
			_set_message("Munición de oficina recogida.", 2.4)
		3:
			_owned[1] = true
			_weapon = 1
			_shells += 8
			_set_message("Escopeta de Recursos Humanos. Cuidado con el retroceso.", 3.2)


func _damage_player(amount: float) -> void:
	if _game_over or _victory:
		return
	var absorbed := minf(_armor, amount * 0.55)
	_armor -= absorbed
	_health -= amount - absorbed
	_play(SFX_HURT)
	_damage_flash = 1.0
	if _health <= 0.0:
		_health = 0.0
		_game_over = true
		_credits = false
		_set_message("CONTRATO RESCINDIDO. RRHH lamenta la pérdida.", 99.0)


func _damage_enemy(index: int, amount: float) -> void:
	if not _enemy_active[index]:
		return
	_enemy_hp[index] -= amount
	_enemy_flash[index] = 0.18
	if _enemy_hp[index] <= 0.0:
		_kill_enemy(index)


func _kill_enemy(index: int) -> void:
	_enemy_hp[index] = 0.0
	_enemy_active[index] = false
	_enemy_flash[index] = 0.0
	_enemy_nodes[index].visible = false
	_enemy_bar_fills[index].visible = false
	_kills += 1
	var kind: int = ENEMY_KINDS[index]
	_set_message("Baja confirmada: %s. El comité lo aprueba." % ENEMY_LABELS[index], 2.8)
	if kind == BOSS:
		_exit_active = true
		_exit_mat.albedo_color = Color("79ffb0")
		_exit_mat.emission = Color("49ff9c")
		_exit_mat.emission_energy_multiplier = 3.2
		_exit_label.text = "SALIDA · ASCENSO"
		_set_message("El CEO fue despedido. El portal de ascenso está abierto.", 4.0)


func _win() -> void:
	if _victory:
		return
	_victory = true
	_game_over = false
	_play(SFX_CLEAR)
	_credits = false
	_set_message("VICTORIA · El infierno tiene nuevo organigrama.", 99.0)


func _blocked(x: float, z: float) -> bool:
	for i in _solid_rects.size():
		if _rect_blocks(_solid_rects[i], x, z):
			return true
	for i in DOOR_COUNT:
		if not _door_open[i] and _rect_blocks(_door_rects[i], x, z):
			return true
	if not _secret_found and _rect_blocks(_secret_rect, x, z):
		return true
	return false


func _rect_blocks(rect: Rect2, x: float, z: float) -> bool:
	return x >= rect.position.x and x <= rect.end.x and z >= rect.position.y and z <= rect.end.y


func _room_from_position(x: float, z: float, fallback: int) -> int:
	for i in ROOM_RECTS.size():
		var rect: Rect2 = ROOM_RECTS[i]
		if _rect_blocks(rect, x, z):
			return i
	return fallback


func _spawn_projectile(origin: Vector3, velocity: Vector3, damage: float) -> void:
	for i in PROJECTILE_COUNT:
		if _proj_active[i]:
			continue
		_proj_active[i] = true
		_proj_pos[i] = origin
		_proj_vel[i] = velocity
		_proj_life[i] = 4.5
		_proj_damage[i] = damage
		_proj_nodes[i].visible = true
		_proj_nodes[i].position = origin
		return


# --- Run state --------------------------------------------------------------------

func _reset_run() -> void:
	_victory = false
	_game_over = false
	_credits = false
	_time = 0.0
	_bob = 0.0
	_recoil = 0.0
	_muzzle = 0.0
	_damage_flash = 0.0
	_hit_marker = 0.0
	_message = ""
	_message_timer = 0.0
	_room = 0
	_kills = 0
	_secret_found = false
	_player = START_POS
	_yaw = START_YAW
	_pitch = 0.0
	_vertical_speed = 0.0
	_health = MAX_HEALTH
	_armor = 0.0
	_bullets = 48
	_shells = 12
	_weapon = 0
	_owned[0] = true
	_owned[1] = false
	_fire_cooldown = 0.0
	_keys[KEY_BLUE] = false
	_keys[KEY_RED] = false
	for i in KEY_COUNT:
		_key_taken[i] = false
		_key_nodes[i].visible = true
	for i in DOOR_COUNT:
		_door_open[i] = false
		_door_t[i] = 0.0
		_door_nodes[i].position.y = 0.0
	_secret_panel.position.y = 0.0
	for i in PICKUP_COUNT:
		_pickup_active[i] = true
		_pickup_nodes[i].visible = true
		_pickup_nodes[i].position = PICKUP_POSITIONS[i]
	for i in ENEMY_COUNT:
		_enemy_active[i] = true
		_enemy_hp[i] = ENEMY_HP[i]
		_enemy_pos[i] = ENEMY_HOMES[i]
		_enemy_yaw[i] = 0.0
		_enemy_awake[i] = false
		_enemy_cooldown[i] = 0.7 + i * 0.25
		_enemy_flash[i] = 0.0
		_enemy_nodes[i].visible = true
		_enemy_nodes[i].position = ENEMY_HOMES[i]
		_enemy_nodes[i].scale = Vector3.ONE
		_enemy_bar_fills[i].visible = true
		_enemy_bar_fills[i].scale = Vector3.ONE
	for i in PROJECTILE_COUNT:
		_proj_active[i] = false
		_proj_nodes[i].visible = false
	for i in TRACER_COUNT:
		_tracer_active[i] = false
		_tracer_nodes[i].visible = false
	_exit_active = false
	_exit_mat.albedo_color = Color("e05a3f")
	_exit_mat.emission = Color("e0472f")
	_exit_mat.emission_energy_multiplier = 1.4
	_exit_label.text = "SALIDA · BLOQUEADA"
	if _hud != null:
		_hud.queue_redraw()


func _show_hud(visible: bool) -> void:
	if _hud_layer != null:
		_hud_layer.visible = visible
	if visible and _hud != null:
		_hud.queue_redraw()


# --- Geometry ---------------------------------------------------------------------

func _build_environment() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("160d18")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("c99578")
	_env.ambient_light_energy = 0.42
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.fog_enabled = true
	_env.fog_light_color = Color("3a1d24")
	_env.fog_density = 0.012
	_sun = DirectionalLight3D.new()
	_sun.name = "HellSun"
	_sun.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	_sun.light_color = Color("ffb27a")
	_sun.light_energy = 1.55
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.4
	add_child(_sun)
	_room_light(Vector3(-3.0, 2.8, 0.0), Color("7fc7ff"), 2.0, 11.0)
	_room_light(Vector3(9.0, 2.9, 0.0), Color("ffd27a"), 2.0, 12.0)
	_room_light(Vector3(9.0, 2.9, 14.0), Color("ff8066"), 2.0, 12.0)
	_room_light(Vector3(27.0, 3.1, 15.0), Color("ff5a45"), 2.4, 14.0)
	_room_light(Vector3(10.0, 2.2, -9.6), Color("ffd36b"), 1.3, 6.0)
	_room_light(Vector3(18.0, 2.5, 15.5), Color("d88cff"), 1.0, 6.0)


func _room_light(pos: Vector3, color: Color, energy: float, range: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range
	light.shadow_enabled = false
	add_child(light)


func _build_level() -> void:
	# Floors first: open-top rooms let the directional light carve real shadows.
	_floor(Rect2(-8.0, -6.0, 10.0, 12.0), FLOOR)
	_floor(Rect2(2.0, -8.0, 14.0, 16.0), FLOOR)
	_floor(Rect2(2.0, 8.0, 14.0, 12.0), FLOOR)
	_floor(Rect2(20.0, 8.0, 14.0, 14.0), FLOOR)
	_floor(Rect2(9.0, -11.0, 2.0, 3.0), FLOOR_ALT)
	_floor(Rect2(16.0, 14.0, 4.0, 3.0), FLOOR)
	# Outer and inner walls. Shared walls are built once to avoid z-fighting.
	_wall(-8.0, -6.0, -8.0, 6.0, WALL)          # lobby west
	_wall(-8.0, -6.0, 2.0, -6.0, WALL)          # lobby north
	_wall(-8.0, 6.0, 2.0, 6.0, WALL)            # lobby south
	_wall(2.0, -8.0, 2.0, -1.5, WALL_LIGHT)     # blue door wall, north
	_wall(2.0, 1.5, 2.0, 8.0, WALL_LIGHT)       # blue door wall, south
	_wall(2.0, -8.0, 9.0, -8.0, WALL)           # synergy north, secret gap
	_wall(11.0, -8.0, 16.0, -8.0, WALL)         # synergy north, east
	_wall(2.0, 8.0, 10.0, 8.0, WALL)            # red door wall, west
	_wall(13.0, 8.0, 16.0, 8.0, WALL)           # red door wall, east
	_wall(16.0, -8.0, 16.0, 8.0, WALL)          # synergy east
	_wall(2.0, 8.0, 2.0, 20.0, WALL)            # archive west
	_wall(2.0, 20.0, 16.0, 20.0, WALL)          # archive south
	_wall(16.0, 8.0, 16.0, 14.0, WALL)          # archive east, upper
	_wall(16.0, 17.0, 16.0, 20.0, WALL)         # archive east, lower
	_wall(16.0, 14.0, 20.0, 14.0, WALL)         # corridor north
	_wall(16.0, 17.0, 20.0, 17.0, WALL)         # corridor south
	_wall(20.0, 8.0, 20.0, 14.0, WALL_LIGHT)    # boardroom west, upper
	_wall(20.0, 17.0, 20.0, 22.0, WALL_LIGHT)   # boardroom west, lower
	_wall(20.0, 8.0, 34.0, 8.0, WALL)           # boardroom north
	_wall(20.0, 22.0, 34.0, 22.0, WALL)         # boardroom south
	_wall(34.0, 8.0, 34.0, 22.0, WALL)          # boardroom east
	# Secret alcove shell.
	_wall(9.0, -11.0, 9.0, -8.0, WALL_LIGHT)
	_wall(11.0, -11.0, 11.0, -8.0, WALL_LIGHT)
	_wall(9.0, -11.0, 11.0, -11.0, WALL)
	# Lobby pillars cast long shadows from the hell sun.
	_pillar(-4.6, -4.5)
	_pillar(-4.6, 4.5)
	_pillar(-0.6, -4.5)
	_pillar(-0.6, 4.5)
	# Reception desk, benches and corporate dressing.
	_prop(Vector3(4.2, 0.9, 1.1), Vector3(-3.0, 0.45, -4.9), Color("4a3844"))
	_prop(Vector3(4.4, 0.12, 1.3), Vector3(-3.0, 0.96, -4.9), HAZARD)
	_prop(Vector3(0.9, 0.45, 0.9), Vector3(-6.6, 0.23, 4.4), Color("5b4b57"))
	_prop(Vector3(0.9, 0.45, 0.9), Vector3(0.6, 0.23, 4.4), Color("5b4b57"))
	# Sinergy room: endless meeting table and two server racks.
	_prop(Vector3(5.8, 0.72, 1.6), Vector3(8.0, 0.36, 0.0), Color("5e4b42"))
	for k in 4:
		_prop(Vector3(0.12, 0.76, 0.12), Vector3(5.5 + k * 1.66, 0.38, 0.0), METAL)
	for k in 4:
		_prop(Vector3(0.42, 0.56, 0.42), Vector3(5.5 + k * 1.66, 0.28, 1.2), Color("3d3441"))
		_prop(Vector3(0.42, 0.56, 0.42), Vector3(5.5 + k * 1.66, 0.28, -1.2), Color("3d3441"))
	_prop(Vector3(0.7, 2.4, 2.6), Vector3(15.1, 1.2, -5.4), Color("2d2a35"))
	_prop(Vector3(0.7, 2.4, 2.6), Vector3(15.1, 1.2, 5.4), Color("2d2a35"))
	for k in 5:
		_box(_level, Vector3(0.06, 0.08, 1.9), Vector3(14.72, 0.55 + k * 0.34, -5.4), GREEN if k % 2 == 0 else BLUE)
		_box(_level, Vector3(0.06, 0.08, 1.9), Vector3(14.72, 0.55 + k * 0.34, 5.4), HAZARD if k % 2 == 0 else RED)
	# Archive: stepped file stacks and a shredder.
	for k in 5:
		_prop(Vector3(1.6, 0.5 + k * 0.48, 0.8), Vector3(3.4, (0.5 + k * 0.48) * 0.5, 9.7 + k * 1.85), Color("4a3d45"))
	_prop(Vector3(1.2, 1.1, 1.0), Vector3(6.2, 0.55, 18.7), Color("3a323c"))
	_box(_level, Vector3(0.7, 0.16, 0.1), Vector3(6.2, 0.86, 18.16), RED, true)
	# Boardroom: long table, chairs and a lava strip under the CEO chair.
	_prop(Vector3(7.2, 0.78, 2.0), Vector3(27.0, 0.39, 15.0), Color("5a403c"))
	for k in 5:
		_prop(Vector3(0.5, 0.78, 0.5), Vector3(23.6 + k * 1.7, 0.39, 13.1), Color("382f3b"))
		_prop(Vector3(0.5, 0.78, 0.5), Vector3(23.6 + k * 1.7, 0.39, 16.9), Color("382f3b"))
	_box(_level, Vector3(2.8, 0.03, 1.2), Vector3(27.0, 0.02, 19.2), HELL, true)
	_box(_level, Vector3(3.0, 0.1, 0.14), Vector3(27.0, 0.05, 20.2), HAZARD)
	# Hazard thresholds at both key doors and the exit.
	_box(_level, Vector3(0.7, 0.02, 2.7), Vector3(2.0, 0.02, 0.0), HAZARD, true)
	_box(_level, Vector3(2.8, 0.02, 0.7), Vector3(11.5, 0.02, 8.0), HAZARD, true)
	# Ceiling pipes and hanging fixtures.
	for k in 6:
		_box(_level, Vector3(0.12, 0.12, 14.0), Vector3(-6.5 + k * 2.2, 3.35, 0.0), Color("2a2530"))
	_box(_level, Vector3(1.2, 0.08, 0.5), Vector3(9.0, 3.0, -2.5), GOLD, true)
	_box(_level, Vector3(1.2, 0.08, 0.5), Vector3(9.0, 3.0, 2.5), GOLD, true)
	_box(_level, Vector3(0.5, 0.08, 1.2), Vector3(27.0, 3.2, 15.0), HELL, true)
	# Emissive corporate signage.
	_sign("BIENVENIDO AL PISO 13", Vector3(1.76, 3.05, 0.0), -PI * 0.5, Color("9fdcff"))
	_sign("SINERGIA", Vector3(9.0, 2.55, -7.72), 0.0, Color("ffd27a"))
	_sign("ARCHIVO DE DESPIDOS", Vector3(9.0, 2.55, 19.72), PI, Color("ff9b7a"))
	_sign("JUNTA ETERNA", Vector3(27.0, 2.7, 8.28), 0.0, Color("ff705c"))
	_sign("AUDITORÍA", Vector3(10.0, 1.9, -10.7), 0.0, Color("ffe29a"))


func _build_secret() -> void:
	_secret_panel = Node3D.new()
	_secret_panel.name = "SecretWall"
	_secret_panel.position = Vector3(10.0, 0.0, -8.0)
	_level.add_child(_secret_panel)
	_box(_secret_panel, Vector3(2.0, 3.35, 0.22), Vector3(0.0, 1.7, 0.0), WALL_LIGHT)
	_box(_secret_panel, Vector3(1.5, 0.06, 0.3), Vector3(0.0, 1.3, 0.02), HAZARD, true)
	_box(_secret_panel, Vector3(0.12, 0.5, 0.26), Vector3(0.0, 1.7, 0.02), GOLD, true)
	_secret_rect = Rect2(8.66, -8.34, 2.68, 0.68)
	# The reward inside is the armor pickup at PICKUP_POSITIONS[3].
	_prop(Vector3(1.6, 0.5, 0.8), Vector3(10.0, 0.25, -10.0), Color("3a303b"))
	_box(_level, Vector3(0.8, 0.06, 0.5), Vector3(10.0, 0.52, -10.0), GOLD, true)


func _build_doors() -> void:
	_door_nodes.clear()
	_door_rects.clear()
	for i in DOOR_COUNT:
		var door := Node3D.new()
		door.name = "Door%d" % i
		door.position = DOOR_POSITIONS[i]
		_level.add_child(door)
		var horizontal := i == 1
		var panel_size := Vector3(2.8, 2.8, 0.24) if horizontal else Vector3(0.24, 2.8, 2.8)
		var panel := Node3D.new()
		panel.name = "Panel"
		door.add_child(panel)
		_box(panel, panel_size, Vector3(0.0, 1.4, 0.0), Color("4a3c4d") if i == 0 else Color("58363a"))
		var color := BLUE if i == 0 else RED
		var trim_size := Vector3(2.2, 0.1, 0.28) if horizontal else Vector3(0.28, 0.1, 2.2)
		_box(panel, trim_size, Vector3(0.0, 2.0, 0.0), color, true)
		_box(panel, trim_size, Vector3(0.0, 0.75, 0.0), HAZARD, true)
		var label := Label3D.new()
		label.text = DOOR_NAMES[i]
		label.font_size = 64
		label.pixel_size = 0.006
		label.modulate = color
		label.outline_modulate = Color("120d16")
		label.outline_size = 10
		label.position = Vector3(0.0, 1.45, 0.16 if horizontal else 0.0)
		if not horizontal:
			label.position.x = 0.16
			label.rotation.y = PI * 0.5
		panel.add_child(label)
		_door_nodes.append(panel)
		if horizontal:
			_door_rects.append(Rect2(9.7, 7.62, 3.6, 0.76))
		else:
			_door_rects.append(Rect2(1.62, -1.7, 0.76, 3.4))
		# Frame posts and lintel stay in place.
		if horizontal:
			_prop(Vector3(0.3, 3.4, 0.4), Vector3(9.65, 1.7, 8.0), METAL)
			_prop(Vector3(0.3, 3.4, 0.4), Vector3(13.35, 1.7, 8.0), METAL)
			_box(_level, Vector3(4.0, 0.3, 0.4), Vector3(11.5, 3.35, 8.0), METAL)
		else:
			_prop(Vector3(0.4, 3.4, 0.3), Vector3(2.0, 1.7, -1.65), METAL)
			_prop(Vector3(0.4, 3.4, 0.3), Vector3(2.0, 1.7, 1.65), METAL)
			_box(_level, Vector3(0.4, 0.3, 3.6), Vector3(2.0, 3.35, 0.0), METAL)


func _build_keys() -> void:
	for i in KEY_COUNT:
		var key := Node3D.new()
		key.name = "KeyCard%d" % i
		key.position = KEY_POSITIONS[i]
		_level.add_child(key)
		var color := BLUE if i == KEY_BLUE else RED
		_box(key, Vector3(0.5, 0.08, 0.34), Vector3(0.0, 0.04, 0.0), Color("2a2630"))
		_box(key, Vector3(0.28, 0.42, 0.05), Vector3(0.0, 0.32, 0.0), color, true)
		_box(key, Vector3(0.16, 0.06, 0.06), Vector3(0.0, 0.38, 0.04), Color("f4f1e8"), true)
		_box(key, Vector3(0.03, 0.75, 0.03), Vector3(0.0, 0.52, 0.0), METAL)
		_key_nodes.append(key)


func _build_pickups() -> void:
	for i in PICKUP_COUNT:
		var node := Node3D.new()
		node.name = "Pickup%d" % i
		node.position = PICKUP_POSITIONS[i]
		_level.add_child(node)
		_build_pickup_visual(node, PICKUP_KINDS[i])
		_pickup_nodes.append(node)
		_pickup_active.append(true)


func _build_pickup_visual(node: Node3D, kind: int) -> void:
	match kind:
		0:
			_box(node, Vector3(0.55, 0.34, 0.34), Vector3(0.0, 0.0, 0.0), Color("f4efe2"))
			_box(node, Vector3(0.16, 0.34, 0.36), Vector3(0.0, 0.0, 0.0), Color("2fbf6a"), true)
			_box(node, Vector3(0.55, 0.16, 0.36), Vector3(0.0, 0.0, 0.0), Color("2fbf6a"), true)
		1:
			_box(node, Vector3(0.5, 0.62, 0.26), Vector3(0.0, 0.0, 0.0), Color("3f8fff"))
			_box(node, Vector3(0.34, 0.12, 0.3), Vector3(0.0, 0.16, 0.0), Color("bcd8ff"), true)
			_box(node, Vector3(0.16, 0.16, 0.3), Vector3(0.0, -0.02, 0.0), Color("bcd8ff"), true)
		2:
			_box(node, Vector3(0.56, 0.34, 0.34), Vector3(0.0, 0.0, 0.0), Color("8a6b37"))
			for k in 3:
				_box(node, Vector3(0.08, 0.18, 0.08), Vector3(-0.16 + k * 0.16, 0.18, 0.0), HAZARD, true)
		3:
			_box(node, Vector3(0.9, 0.08, 0.12), Vector3(0.0, 0.0, 0.0), Color("5f5f68"))
			_box(node, Vector3(0.5, 0.08, 0.12), Vector3(0.36, -0.06, 0.0), Color("7d4a32"))
			_box(node, Vector3(0.07, 0.15, 0.07), Vector3(-0.12, -0.1, 0.0), HAZARD, true)


func _build_enemies() -> void:
	_enemy_root = Node3D.new()
	_enemy_root.name = "Enemies"
	add_child(_enemy_root)
	for i in ENEMY_COUNT:
		var node := Node3D.new()
		node.name = "Enemy%d" % i
		node.position = ENEMY_HOMES[i]
		_enemy_root.add_child(node)
		match ENEMY_KINDS[i]:
			IMP:
				_build_imp(node)
			BRUTE:
				_build_brute(node)
			BOSS:
				_build_boss(node)
		_build_enemy_bar(node, ENEMY_KINDS[i])
		_enemy_nodes.append(node)
		_enemy_active.append(true)
		_enemy_hp.append(ENEMY_HP[i])
		_enemy_pos.append(ENEMY_HOMES[i])
		_enemy_yaw.append(0.0)
		_enemy_awake.append(false)
		_enemy_cooldown.append(0.8)
		_enemy_flash.append(0.0)


func _build_imp(parent: Node3D) -> void:
	var skin := Color("a94a3b")
	_sphere(parent, Vector3(0.62, 0.58, 0.5), Vector3(0.0, 0.9, 0.0), skin)
	_box(parent, Vector3(0.72, 0.46, 0.38), Vector3(0.0, 1.15, 0.02), Color("4d2730"))
	_sphere(parent, Vector3(0.4, 0.38, 0.34), Vector3(0.0, 1.55, 0.02), Color("c46a54"))
	_cylinder(parent, Vector3(0.13, 0.34, 0.13), Vector3(-0.23, 1.78, 0.0), Color("e2cfae"))
	_cylinder(parent, Vector3(0.13, 0.34, 0.13), Vector3(0.23, 1.78, 0.0), Color("e2cfae"))
	_box(parent, Vector3(0.1, 0.08, 0.04), Vector3(-0.12, 1.58, 0.31), Color("ffe45c"), true)
	_box(parent, Vector3(0.1, 0.08, 0.04), Vector3(0.12, 1.58, 0.31), Color("ffe45c"), true)
	_box(parent, Vector3(0.16, 0.34, 0.16), Vector3(-0.46, 1.02, 0.0), skin)
	_box(parent, Vector3(0.16, 0.34, 0.16), Vector3(0.46, 1.02, 0.0), skin)
	_sphere(parent, Vector3(0.16, 0.14, 0.16), Vector3(-0.5, 0.8, 0.02), Color("d9c8ad"))
	_sphere(parent, Vector3(0.16, 0.14, 0.16), Vector3(0.5, 0.8, 0.02), Color("d9c8ad"))
	_box(parent, Vector3(0.18, 0.55, 0.2), Vector3(-0.2, 0.28, 0.0), skin.darkened(0.18))
	_box(parent, Vector3(0.18, 0.55, 0.2), Vector3(0.2, 0.28, 0.0), skin.darkened(0.18))
	_cylinder(parent, Vector3(0.08, 0.42, 0.08), Vector3(0.0, 0.95, -0.3), skin.darkened(0.05))


func _build_brute(parent: Node3D) -> void:
	var skin := Color("6c7d52")
	_sphere(parent, Vector3(1.15, 0.95, 0.78), Vector3(0.0, 1.25, 0.0), skin)
	_box(parent, Vector3(1.3, 0.5, 0.62), Vector3(0.0, 1.7, 0.04), Color("353d2c"))
	_sphere(parent, Vector3(0.42, 0.38, 0.36), Vector3(0.0, 2.06, 0.06), Color("9aab72"))
	_box(parent, Vector3(0.8, 0.24, 0.3), Vector3(0.0, 1.85, 0.28), Color("252a20"))
	_box(parent, Vector3(0.12, 0.1, 0.04), Vector3(-0.14, 2.08, 0.38), RED, true)
	_box(parent, Vector3(0.12, 0.1, 0.04), Vector3(0.14, 2.08, 0.38), RED, true)
	_cylinder(parent, Vector3(0.1, 0.4, 0.1), Vector3(-0.27, 2.3, 0.0), Color("d9c9a8"))
	_cylinder(parent, Vector3(0.1, 0.4, 0.1), Vector3(0.27, 2.3, 0.0), Color("d9c9a8"))
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.55, 0.55, 0.7), Vector3(side * 0.86, 1.72, 0.0), Color("3a4330"))
		_box(parent, Vector3(0.26, 1.05, 0.26), Vector3(side * 1.16, 1.04, 0.0), skin)
		_sphere(parent, Vector3(0.34, 0.32, 0.34), Vector3(side * 1.2, 0.52, 0.04), Color("4c593b"))
		_box(parent, Vector3(0.32, 0.7, 0.36), Vector3(side * 0.42, 0.36, 0.0), Color("333a2b"))
		for spike in 3:
			_cylinder(parent, Vector3(0.07, 0.28, 0.07), Vector3(side * (0.66 + spike * 0.14), 2.02, 0.0), Color("c9b48b"))
	_box(parent, Vector3(0.34, 0.4, 0.12), Vector3(0.0, 1.15, 0.42), Color("c24a31"), true)
	_box(parent, Vector3(0.16, 0.5, 0.14), Vector3(0.0, 1.16, 0.47), Color("ff8a5e"), true)


func _build_boss(parent: Node3D) -> void:
	var skin := Color("8c3b3b")
	_sphere(parent, Vector3(1.5, 1.15, 1.0), Vector3(0.0, 1.65, 0.0), skin)
	_box(parent, Vector3(1.65, 0.7, 0.78), Vector3(0.0, 2.15, 0.04), Color("2b1d2c"))
	_sphere(parent, Vector3(0.5, 0.48, 0.44), Vector3(0.0, 2.62, 0.08), Color("b65a4c"))
	_box(parent, Vector3(0.86, 0.26, 0.34), Vector3(0.0, 2.35, 0.36), Color("1c141f"))
	_box(parent, Vector3(0.14, 0.12, 0.04), Vector3(-0.16, 2.65, 0.42), Color("ffd45c"), true)
	_box(parent, Vector3(0.14, 0.12, 0.04), Vector3(0.16, 2.65, 0.42), Color("ffd45c"), true)
	# Executive crown: three horns plus a golden tie.
	_cylinder(parent, Vector3(0.12, 0.48, 0.12), Vector3(-0.34, 2.98, 0.02), Color("e8dcc0"))
	_cylinder(parent, Vector3(0.12, 0.58, 0.12), Vector3(0.0, 3.04, 0.02), Color("e8dcc0"))
	_cylinder(parent, Vector3(0.12, 0.48, 0.12), Vector3(0.34, 2.98, 0.02), Color("e8dcc0"))
	_box(parent, Vector3(0.2, 0.8, 0.08), Vector3(0.0, 1.8, 0.52), Color("d9a63c"), true)
	_box(parent, Vector3(0.3, 0.18, 0.1), Vector3(0.0, 1.48, 0.55), Color("f4cd62"), true)
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.8, 0.62, 0.86), Vector3(side * 1.08, 2.25, 0.0), Color("302033"))
		for spike in 3:
			_cylinder(parent, Vector3(0.09, 0.42, 0.09), Vector3(side * (0.82 + spike * 0.2), 2.6, 0.0), Color("d8c39c"))
		_box(parent, Vector3(0.34, 1.25, 0.34), Vector3(side * 1.34, 1.35, 0.0), skin)
		_sphere(parent, Vector3(0.42, 0.4, 0.42), Vector3(side * 1.36, 0.62, 0.08), Color("5c2b2f"))
		_box(parent, Vector3(0.42, 0.95, 0.46), Vector3(side * 0.5, 0.48, 0.0), Color("2a1c2b"))
	_box(parent, Vector3(0.55, 0.55, 0.16), Vector3(0.0, 1.55, 0.58), Color("ff5f45"), true)
	_box(parent, Vector3(0.26, 0.26, 0.2), Vector3(0.0, 1.55, 0.66), Color("ffe08a"), true)
	# A cape silhouette reads from the front as a wide trapezoid.
	_box(parent, Vector3(1.7, 1.6, 0.12), Vector3(0.0, 1.35, -0.46), Color("241625"))
	var crown := Label3D.new()
	crown.text = "CEO"
	crown.font_size = 64
	crown.pixel_size = 0.008
	crown.modulate = GOLD
	crown.outline_modulate = Color("1a0e10")
	crown.outline_size = 12
	crown.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	crown.position = Vector3(0.0, 3.55, 0.0)
	parent.add_child(crown)


func _build_enemy_bar(parent: Node3D, kind: int) -> void:
	var width := 1.5 if kind == BOSS else (1.1 if kind == BRUTE else 0.8)
	var y := 2.9 if kind == IMP else (3.1 if kind == BRUTE else 3.9)
	var back := MeshInstance3D.new()
	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(width + 0.06, 0.1, 0.04)
	back.mesh = back_mesh
	back.position = Vector3(0.0, y, 0.0)
	back.material_override = _flat_material(Color("170f18"), false)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(back)
	var fill := MeshInstance3D.new()
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(width, 0.06, 0.05)
	fill.mesh = fill_mesh
	fill.position = Vector3(0.0, y, 0.03)
	fill.material_override = _flat_material(RED, true)
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(fill)
	_enemy_bar_fills.append(fill)


func _build_projectiles() -> void:
	_projectile_root = Node3D.new()
	_projectile_root.name = "Projectiles"
	add_child(_projectile_root)
	for i in PROJECTILE_COUNT:
		var node := Node3D.new()
		_projectile_root.add_child(node)
		var sphere := SphereMesh.new()
		sphere.radius = 0.14
		sphere.height = 0.28
		sphere.radial_segments = 7
		sphere.rings = 4
		var mesh := MeshInstance3D.new()
		mesh.mesh = sphere
		mesh.material_override = _flat_material(Color("ff7a3c"), true)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mesh)
		node.visible = false
		_proj_nodes.append(node)
		_proj_active.append(false)
		_proj_pos.append(Vector3.ZERO)
		_proj_vel.append(Vector3.ZERO)
		_proj_life.append(0.0)
		_proj_damage.append(0.0)


func _build_tracers() -> void:
	_tracer_root = Node3D.new()
	_tracer_root.name = "Tracers"
	add_child(_tracer_root)
	for i in TRACER_COUNT:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.035, 0.035, 1.0)
		mesh.mesh = box
		mesh.material_override = _flat_material(Color("ffe6a6"), true)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visible = false
		_tracer_root.add_child(mesh)
		_tracer_nodes.append(mesh)
		_tracer_active.append(false)
		_tracer_life.append(0.0)


func _build_exit() -> void:
	_exit_node = Node3D.new()
	_exit_node.name = "ExitPortal"
	_exit_node.position = EXIT_POS
	_level.add_child(_exit_node)
	_exit_mat = _flat_material(Color("e0472f"), true)
	_exit_mat.emission_energy_multiplier = 1.4
	_exit_ring = Node3D.new()
	_exit_node.add_child(_exit_ring)
	for k in 3:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.7 + k * 0.32
		torus.outer_radius = 0.82 + k * 0.32
		torus.rings = 16
		torus.ring_segments = 6
		ring.mesh = torus
		ring.rotation = Vector3(PI * 0.5, 0.0, k * 0.35)
		ring.position.y = 1.5 + k * 0.12
		ring.material_override = _exit_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_exit_ring.add_child(ring)
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.46
	sphere.height = 0.92
	sphere.radial_segments = 10
	sphere.rings = 6
	core.mesh = sphere
	core.position.y = 1.65
	core.material_override = _exit_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_exit_node.add_child(core)
	_exit_core = core
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 1.25
	base_mesh.bottom_radius = 1.45
	base_mesh.height = 0.24
	base_mesh.radial_segments = 12
	base.mesh = base_mesh
	base.position.y = 0.12
	base.material_override = _flat_material(Color("2b2430"), false)
	_exit_node.add_child(base)
	_exit_label = Label3D.new()
	_exit_label.text = "SALIDA · BLOQUEADA"
	_exit_label.font_size = 64
	_exit_label.pixel_size = 0.008
	_exit_label.modulate = Color("ff9b7a")
	_exit_label.outline_modulate = Color("120d16")
	_exit_label.outline_size = 12
	_exit_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_exit_label.position = Vector3(0.0, 2.9, 0.0)
	_exit_node.add_child(_exit_label)


func _build_muzzle_light() -> void:
	## Flash that lights the room when a shot is fired. The weapon itself is a
	## 3D model parented in front of the camera.
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.position = Vector3(0.3, -0.1, -0.72)
	_muzzle_light.light_color = Color("ffb45c")
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 4.5
	add_child(_muzzle_light)


## Pistol and shotgun held in front of the camera. Built once; step() only
## moves the existing nodes.
func _build_view_weapons() -> void:
	_weapon_root = Node3D.new()
	_weapon_root.name = "ViewWeapons"
	add_child(_weapon_root)
	_pistol = Node3D.new()
	_pistol.name = "Pistol"
	_weapon_root.add_child(_pistol)
	_box(_pistol, Vector3(0.08, 0.1, 0.32), Vector3(0.0, 0.06, -0.12), Color("2c2a35"), false, false)
	_box(_pistol, Vector3(0.045, 0.045, 0.24), Vector3(0.0, 0.1, -0.36), Color("8a8496"), false, false)
	_box(_pistol, Vector3(0.07, 0.18, 0.08), Vector3(0.0, -0.08, 0.02), Color("1a1720"), false, false)
	_box(_pistol, Vector3(0.14, 0.06, 0.12), Vector3(0.0, -0.01, 0.0), Color("c78d67"), false, false)
	_shotgun = Node3D.new()
	_shotgun.name = "Shotgun"
	_weapon_root.add_child(_shotgun)
	_box(_shotgun, Vector3(0.04, 0.04, 0.5), Vector3(-0.032, 0.07, -0.22), Color("3b3844"), false, false)
	_box(_shotgun, Vector3(0.04, 0.04, 0.5), Vector3(0.032, 0.07, -0.22), Color("8a8496"), false, false)
	_box(_shotgun, Vector3(0.13, 0.08, 0.18), Vector3(0.0, 0.03, 0.02), Color("2a2630"), false, false)
	_box(_shotgun, Vector3(0.1, 0.055, 0.16), Vector3(0.0, 0.0, -0.16), Color("8a6244"), false, false)
	_box(_shotgun, Vector3(0.08, 0.1, 0.26), Vector3(0.0, -0.03, 0.16), Color("5a3e2c"), false, false)
	_box(_shotgun, Vector3(0.13, 0.06, 0.1), Vector3(0.0, -0.01, -0.06), Color("c78d67"), false, false)
	_muzzle_flash = _sphere(_weapon_root, Vector3(0.08, 0.08, 0.08), Vector3(0.0, 0.1, -0.5), Color("ffd27a"), true)
	var fill := OmniLight3D.new()
	fill.name = "WeaponFill"
	fill.position = Vector3(0.0, 0.2, 0.15)
	fill.light_color = Color("ffe2c4")
	fill.light_energy = 0.55
	fill.omni_range = 1.3
	fill.shadow_enabled = false
	_weapon_root.add_child(fill)
	_muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.visible = false
	_weapon_root.visible = false


## Keeps the equipped 3D weapon in the lower right of the view, aimed forward.
func _place_view_weapon() -> void:
	if _weapon_root == null:
		return
	var show: bool = _started and not _credits and is_instance_valid(_camera)
	_weapon_root.visible = show
	if not show:
		return
	var bob: float = sin(_bob) * 0.012
	var sway: float = cos(_bob * 0.5) * 0.008
	var kick: float = _recoil * 0.08
	var basis: Basis = _camera.global_transform.basis
	var offset := Vector3(0.22 + sway, -0.2 + bob, -0.48 + kick)
	_weapon_root.global_position = _camera.global_position + basis * offset
	_weapon_root.global_basis = basis
	_pistol.visible = _weapon == 0
	_shotgun.visible = _weapon == 1
	_muzzle_flash.visible = _muzzle > 0.0
	_muzzle_flash.position = Vector3(0.0, 0.1, -0.5 if _weapon == 0 else -0.64)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "DoomHud"
	_hud_layer.layer = 12
	add_child(_hud_layer)
	_hud = HudScript.new()
	_hud.name = "Status"
	_hud.game = self
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_layer.visible = false


# --- Build helpers -----------------------------------------------------------------

func _floor(rect: Rect2, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(rect.size.x, 0.2, rect.size.y)
	mesh.mesh = box
	mesh.position = Vector3(rect.get_center().x, -0.1, rect.get_center().y)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = _floor_texture
	mat.uv1_scale = Vector3(rect.size.x * 0.45, rect.size.y * 0.45, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.92
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_level.add_child(mesh)


func _wall(x0: float, z0: float, x1: float, z1: float, color: Color) -> void:
	var horizontal := absf(x1 - x0) >= absf(z1 - z0)
	var length := maxf(absf(x1 - x0), absf(z1 - z0)) + 0.4
	var size := Vector3(length, 3.4, 0.4) if horizontal else Vector3(0.4, 3.4, length)
	var center := Vector3((x0 + x1) * 0.5, 1.7, (z0 + z1) * 0.5)
	var node := _box(_level, size, center, color)
	node.name = "Wall"
	_solid_rects.append(Rect2(
		center.x - size.x * 0.5 - PLAYER_RADIUS,
		center.z - size.z * 0.5 - PLAYER_RADIUS,
		size.x + PLAYER_RADIUS * 2.0,
		size.z + PLAYER_RADIUS * 2.0))


## Furniture and frames that rise into the body. Floor decals and ceiling pipes stay open.
func _prop(size: Vector3, pos: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var node := _box(_level, size, pos, color, glow)
	var top := pos.y + size.y * 0.5
	var bottom := pos.y - size.y * 0.5
	if top >= 0.35 and bottom <= 1.75:
		_solid_rects.append(Rect2(
			pos.x - size.x * 0.5 - PLAYER_RADIUS,
			pos.z - size.z * 0.5 - PLAYER_RADIUS,
			size.x + PLAYER_RADIUS * 2.0,
			size.z + PLAYER_RADIUS * 2.0))
	return node


func _pillar(x: float, z: float) -> void:
	var size := Vector3(0.62, 3.4, 0.62)
	var node := _box(_level, size, Vector3(x, 1.7, z), WALL_LIGHT)
	node.name = "Pillar"
	_box(_level, Vector3(0.9, 0.16, 0.9), Vector3(x, 0.08, z), METAL)
	_box(_level, Vector3(0.9, 0.16, 0.9), Vector3(x, 3.32, z), METAL)
	_solid_rects.append(Rect2(
		x - size.x * 0.5 - PLAYER_RADIUS,
		z - size.z * 0.5 - PLAYER_RADIUS,
		size.x + PLAYER_RADIUS * 2.0,
		size.z + PLAYER_RADIUS * 2.0))


func _box(
	parent: Node,
	size: Vector3,
	pos: Vector3,
	color: Color,
	glow: bool = false,
	cast: bool = true
) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.material_override = _flat_material(color, glow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _sphere(parent: Node, size: Vector3, pos: Vector3, color: Color, glow: bool = false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = size
	node.position = pos
	node.material_override = _flat_material(color, glow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node


func _cylinder(parent: Node, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 7
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = size
	node.position = pos
	node.material_override = _flat_material(color, false)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node


func _sign(text: String, pos: Vector3, yaw: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = 0.0055
	label.modulate = color
	label.outline_modulate = Color("120d16")
	label.outline_size = 12
	label.position = pos
	label.rotation.y = yaw
	label.no_depth_test = false
	_level.add_child(label)


func _flat_material(color: Color, glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.8
	return mat


func _make_checker_texture() -> ImageTexture:
	var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var on := (int(x / 8) + int(y / 8)) % 2 == 0
			image.set_pixel(x, y, Color(0.58, 0.58, 0.62) if on else Color(0.28, 0.28, 0.32))
	return ImageTexture.create_from_image(image)


# --- Combat helpers ----------------------------------------------------------------

func _ammo_for_weapon() -> int:
	return _shells if _weapon == 1 else _bullets


func _shot_direction(spread_x: float, spread_y: float) -> Vector3:
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var up := Vector3(0.0, 1.0, 0.0)
	return (forward + right * spread_x + up * (spread_y + _pitch * 0.5)).normalized()


func _trace_enemy(origin: Vector3, dir: Vector3, range: float) -> int:
	var best := -1
	var best_distance := range
	for i in ENEMY_COUNT:
		if not _enemy_active[i]:
			continue
		var center: Vector3 = _enemy_pos[i] + Vector3(0.0, 1.0, 0.0)
		var to: Vector3 = center - origin
		var distance := to.length()
		if distance > range or distance < 0.05:
			continue
		if dir.dot(to / distance) < 0.955:
			continue
		if not _line_clear(origin, center):
			continue
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


func _line_clear(from: Vector3, to: Vector3) -> bool:
	# Bullets stop at walls, closed doors and the hidden wall, not only at demons.
	var steps := 8
	var i := 1
	while i < steps:
		var t := float(i) / float(steps)
		if _blocked(from.x + (to.x - from.x) * t, from.z + (to.z - from.z) * t):
			return false
		i += 1
	return true


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	for i in TRACER_COUNT:
		if _tracer_active[i]:
			continue
		var node := _tracer_nodes[i]
		var direction := (to - from).normalized()
		var start := from + direction * 0.9
		var distance := start.distance_to(to)
		node.position = start.lerp(to, 0.5)
		node.look_at(to, Vector3.UP)
		node.scale = Vector3(1.0, 1.0, maxf(distance, 0.1))
		node.visible = true
		_tracer_active[i] = true
		_tracer_life[i] = 0.055
		return


func _near(pos: Vector3, radius: float) -> bool:
	var dx: float = _player.x - pos.x
	var dz: float = _player.z - pos.z
	return dx * dx + dz * dz <= radius * radius



func _play(stream: AudioStream) -> void:
	_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_sound.stream = stream
	_sound.play()
