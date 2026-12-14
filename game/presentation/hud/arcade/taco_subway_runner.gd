extends Node3D
## Taco Express: a self-contained third-person, three-lane endless runner in the
## spirit of Subway Surfers, running down a low-poly Mexican street.
##
## The module owns the 3D world, the simulation, the camera follow and the pools.
## It never builds a Control: the caller overlays its own menu/HUD and calls
## start(camera) / stop() / step(delta, direction) / jump() / slide() /
## change_lane() / restart(). GAME_META describes the cartridge for a catalog.
##
## Integration contract:
##   start(camera: Camera3D) -> void
##   stop() -> void
##   status() -> String
##   step(delta: float, direction: Vector2 = Vector2.ZERO) -> void
##   jump() -> void
##   slide() -> void
##   change_lane(direction: int) -> void
##   is_game_over() -> bool
##   restart() -> void
##
## Every node, mesh, material and pooled array is built once in _ready(). The
## step loop only mutates pooled state, so it creates no objects while running.

const GAME_META := {
	"id": "taco_express",
	"title": "Taco Express",
	"subtitle": "Línea 3 · turno de mañana",
	"tagline": "Lunes, 7:58. La línea 3 no espera a nadie.",
	"icon": "taco_commute",
	"controls": "A/D carril · Espacio saltar · S deslizar",
	"colors": {
		"tortilla": Color("f2ad53"),
		"low": Color("ffc629"),
		"high": Color("22d3ee"),
		"full": Color("f04e6a"),
		"shield": Color("6fffe0"),
		"background": Color("7ec8ea"),
	},
	"credits": [
		"Taco Express · VibeLiving Línea 3",
		"Un taco con piernas, prisa y un contrato temporal.",
		"Dirección: el comité de movilidad (reunión pendiente).",
		"RRHH no aparece en los créditos por motivos legales.",
		"Ningún taco fue rebanado durante el rodaje.",
		"Basado en una vida real de traslados no remunerados.",
	],
}

enum Phase { IDLE, COUNTDOWN, RUNNING, GAME_OVER }

const PHASE_IDLE := 0
const PHASE_COUNTDOWN := 1
const PHASE_RUNNING := 2
const PHASE_GAME_OVER := 3

const KIND_NONE := 0
const KIND_LOW := 1
const KIND_HIGH := 2
const KIND_FULL := 3

const LANES := 3
const LANE_SPACING := 2.4
const START_LANE := 1
const PLAYER_Z := 0.0
const LANE_SPEED := 11.0

# PROVISIONAL (R5: Taco Express tuning). These values are presentation-only;
# they do not touch balance, vitals or the session clock.
const START_SPEED := 15.0
const MAX_SPEED := 30.0
const SPEED_RAMP := 0.028
const COUNTDOWN_SECONDS := 3.0
const GO_SECONDS := 0.7
const FIXED_STEP := 1.0 / 60.0
const MAX_FRAME_DELTA := 0.25
const STEP_EPSILON := 1e-6

# PROVISIONAL (R5: Taco Express jump/slide feel).
const JUMP_SPEED := 8.6
const GRAVITY := 24.0
const SLIDE_SECONDS := 0.72
const SLIDE_FAST_FALL := 13.0

# PROVISIONAL (R5: Taco Express pool sizes and row spacing).
const OBSTACLE_CAP := 12
const COIN_CAP := 32
const PICKUP_CAP := 2
const DASH_PER_SIDE := 12
const DESPAWN_Z := 7.0
const SPAWN_Z := -62.0
const COLLISION_Z := 0.74
const COLLISION_X := 1.31
const COIN_X := 0.72
const COIN_Z := 0.8
const COIN_Y := 1.0
const LOW_TOP := 0.80
const HIGH_BOTTOM := 1.52
const SLIDE_TOP := 0.72
const STAND_TOP := 1.78
const FULL_TOP := 2.55

const COMBO_CAP := 20
const COMBO_BONUS := 20
const NEAR_MISS_BONUS := 40
const COIN_VALUE := 10

const CAMERA_Y := 4.55
const CAMERA_Z := 9.2
const CAMERA_LOOK_Y := 1.0
const CAMERA_LOOK_Z := -8.0
const CAMERA_LANE_FOLLOW := 0.32
const CAMERA_LOOK_FOLLOW := 0.72
const CAMERA_FOV := 62.0

const DEFAULT_SEED := 20261205

## Easy rows: one obstacle, so two lanes are always free.
const EASY_PATTERNS: Array[int] = [1, 4, 16, 2, 8, 32, 3, 12, 48]
## Hard rows: two obstacles and one guaranteed free lane. Two bits per lane.
const HARD_PATTERNS: Array[int] = [49, 35, 6, 28, 9, 14, 52, 7, 56]

const FLOOR_COLOR := Color("c4a06a")
const SIDEWALK := Color("f3e6cf")
const RAIL := Color("8d5a3c")
const LANE_LINE := Color("f6e2a4")
const ARCH := Color("f4efe6")
const BUILDING_A := Color("e07a4c")
const BUILDING_B := Color("f2c14e")
const WINDOW := Color("ffe08a")
const PORTAL := Color("f7f1e6")

const SFX_JUMP := preload("res://game/presentation/hud/arcade/sounds/taco/jump.wav")
const SFX_SLIDE := preload("res://game/presentation/hud/arcade/sounds/taco/slide.wav")
const SFX_LANE := preload("res://game/presentation/hud/arcade/sounds/taco/lane.wav")
const SFX_COIN := preload("res://game/presentation/hud/arcade/sounds/taco/coin.wav")
const SFX_CRASH_SHIELD := preload("res://game/presentation/hud/arcade/sounds/taco/crash_shield.wav")
const SFX_CRASH := preload("res://game/presentation/hud/arcade/sounds/taco/crash.wav")
const SFX_GAME_OVER := preload("res://game/presentation/hud/arcade/sounds/taco/game_over.wav")

var distance: float = 0.0
var coins: int = 0
var result: String = ""

var _phase: int = Phase.IDLE
var _countdown: float = COUNTDOWN_SECONDS
var _go_timer: float = 0.0
var _speed: float = START_SPEED
var _elapsed: float = 0.0
var _step_accumulator: float = 0.0
var _row_timer: float = 1.1
var _row_interval: float = 1.3
var _row_index: int = 0
var _bonus_points: int = 0
var _combo: int = 0
var _near_misses: int = 0
var _best: int = 0
var _last_event: String = ""
var _event_timer: float = 0.0
var _last_action_age: float = 10.0

var _lane: int = START_LANE
var _player_x: float = 0.0
var _height: float = 0.0
var _jump_velocity: float = 0.0
var _grounded: bool = true
var _slide_timer: float = 0.0
var _slide_blend: float = 0.0
var _run_cycle: float = 0.0
var _direction_latch: int = 0

var _shield: bool = false
## Off in allocation tests: each play() instantiates a playback the dummy driver never frees.
var sound_enabled := true
var _sound := AudioStreamPlayer.new()
var _invulnerable: float = 0.0

var _camera: Camera3D
var _camera_owned: bool = false
var _camera_saved: bool = false
var _saved_camera: Camera3D
var _saved_camera_environment: Environment
var _saved_camera_fov: float = 0.0
var _saved_camera_near: float = 0.0
var _saved_camera_far: float = 0.0
var _saved_camera_transform := Transform3D.IDENTITY
var _camera_x: float = 0.0
var _look_x: float = 0.0

var _player: Node3D
var _taco_body: Node3D
var _leg_left: Node3D
var _leg_right: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
var _shield_bubble: Node3D
var _shield_ring: MeshInstance3D

var _obs_nodes: Array[Node3D] = []
var _obs_low: Array[Node3D] = []
var _obs_high: Array[Node3D] = []
var _obs_full: Array[Node3D] = []
var _obs_kind := PackedInt32Array()
var _obs_lane := PackedInt32Array()
var _obs_z := PackedFloat32Array()
var _obs_active := PackedByteArray()
var _obs_passed := PackedByteArray()

var _coin_multimesh: MultiMesh
var _coin_lane := PackedInt32Array()
var _coin_z := PackedFloat32Array()
var _coin_y := PackedFloat32Array()
var _coin_active := PackedByteArray()

var _pickup_nodes: Array[Node3D] = []
var _pickup_lane := PackedInt32Array()
var _pickup_z := PackedFloat32Array()
var _pickup_active := PackedByteArray()

var _dash_multimesh: MultiMesh
var _dash_z := PackedFloat32Array()

var _arches: Array[Node3D] = []
var _arch_z := PackedFloat32Array()

var _buildings: Array[Node3D] = []
var _building_z := PackedFloat32Array()

var _scenery: Array[Node3D] = []
var _scenery_z := PackedFloat32Array()
var _scenery_rate := PackedFloat32Array()
var _scenery_wrap := PackedFloat32Array()
var _scenery_span := PackedFloat32Array()

static var _session_nonce: int = 0

var _rng := RandomNumberGenerator.new()
var _seed_locked: bool = false
var _locked_seed: int = DEFAULT_SEED
var _environment := Environment.new()
var _materials: Dictionary = {}
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _player_glow: OmniLight3D


func _ready() -> void:
	_sound.volume_db = -11.0
	add_child(_sound)
	_rng.seed = DEFAULT_SEED
	_build_materials()
	_build_track()
	_build_player()
	_build_obstacle_pool()
	_build_coin_pool()
	_build_pickup_pool()
	_build_lighting()
	_build_sky()
	_reset_run()
	_phase = Phase.IDLE


# --- Public API -------------------------------------------------------------------


## Starts or restarts the run. The camera becomes the runner camera: behind and
## above the taco, following its lane without ever entering the track geometry.
func start(camera: Camera3D = null) -> void:
	if camera != null:
		if _camera_saved and _saved_camera != camera:
			_restore_camera()
		_camera = camera
	_find_camera()
	_snapshot_camera(_camera)
	_camera_owned = true
	if _seed_locked:
		_rng.seed = _locked_seed
	else:
		_session_nonce += 1
		_rng.seed = Time.get_ticks_usec() ^ (_session_nonce * 2654435761)
	_reset_run()
	_phase = Phase.COUNTDOWN
	_countdown = COUNTDOWN_SECONDS
	_go_timer = 0.0
	_update_camera(0.0, true)
	if _camera != null:
		_camera.environment = _environment
		_camera.fov = CAMERA_FOV
		_camera.near = 0.05
		_camera.far = 180.0


## Freezes the runner and returns to the idle/menu pose. The caller keeps the
## visibility of the module; no node is created or destroyed.
func stop() -> void:
	_phase = Phase.IDLE
	_step_accumulator = 0.0
	_clear_dynamic()
	_lane = START_LANE
	_player_x = 0.0
	_reset_player_pose()
	_shield = false
	_invulnerable = 0.0
	if _shield_bubble != null:
		_shield_bubble.visible = false
	result = ""
	_last_event = ""
	_event_timer = 0.0
	if _camera_owned:
		_restore_camera()
	_camera_owned = false


## One short Spanish line for the TV status strip or a debug overlay.
func status() -> String:
	match _phase:
		Phase.IDLE:
			return str(GAME_META["controls"])
		Phase.COUNTDOWN:
			return "Prepárate: %d" % ceili(_countdown)
		Phase.GAME_OVER:
			return "%s · %d m · R reintentar" % [result, int(distance)]
		_:
			var shield_text := " · escudo" if _shield else ""
			return "%d m · %d monedas · x%d%s" % [int(distance), coins, _combo, shield_text]


## Advances the game. direction is the same analog vector the TV passes to the
## other cartridges: a hold past the horizontal dead zone asks for one lane
## change and latches until the axis returns to the centre.
func step(delta: float, direction: Vector2 = Vector2.ZERO) -> void:
	if delta <= 0.0:
		return
	_step_accumulator += minf(delta, MAX_FRAME_DELTA)
	while _step_accumulator + STEP_EPSILON >= FIXED_STEP:
		_step_accumulator = maxf(_step_accumulator - FIXED_STEP, 0.0)
		_step_fixed(FIXED_STEP, direction)


func _step_fixed(dt: float, direction: Vector2) -> void:
	_elapsed += dt
	_event_timer = maxf(_event_timer - dt, 0.0)
	_last_action_age += dt
	_invulnerable = maxf(_invulnerable - dt, 0.0)
	match _phase:
		Phase.IDLE:
			_update_track(dt, 2.4)
			_animate_player(dt, 0.0)
			_update_camera(dt, false)
		Phase.COUNTDOWN:
			_countdown -= dt
			_animate_player(dt, 0.0)
			_update_camera(dt, false)
			if _countdown <= STEP_EPSILON:
				_countdown = 0.0
				_phase = Phase.RUNNING
				_go_timer = GO_SECONDS
				_row_timer = 0.95
		Phase.RUNNING:
			_read_direction(direction)
			_go_timer = maxf(_go_timer - dt, 0.0)
			_speed = minf(MAX_SPEED, START_SPEED + distance * SPEED_RAMP)
			distance += _speed * dt
			_tick_jump_slide(dt)
			_move_player(dt)
			_update_obstacles(dt)
			_update_coins(dt)
			_update_pickups(dt)
			_update_track(dt, _speed)
			_animate_player(dt, _speed / MAX_SPEED)
			_update_camera(dt, false)
			_spawn_rows(dt)
		Phase.GAME_OVER:
			_animate_game_over(dt)
			_update_camera(dt, false)


## Jump over a low barrier. Ignored while airborne or outside a run.
func jump() -> void:
	if _phase != Phase.RUNNING or not _grounded:
		return
	_jump_velocity = JUMP_SPEED
	_grounded = false
	_slide_timer = 0.0
	_last_action_age = 0.0
	_play(SFX_JUMP)


## Slide under a high barrier. Pressed in the air it fast-falls first.
func slide() -> void:
	if _phase != Phase.RUNNING:
		return
	if not _grounded:
		_jump_velocity = minf(_jump_velocity, -SLIDE_FAST_FALL)
	_slide_timer = SLIDE_SECONDS
	_last_action_age = 0.0
	_play(SFX_SLIDE)


## Moves one lane left (-1) or right (+1). Clamped to the three lanes.
func change_lane(direction: int) -> void:
	if _phase != Phase.RUNNING or direction == 0:
		return
	var next := clampi(_lane + (1 if direction > 0 else -1), 0, LANES - 1)
	if next == _lane:
		return
	_lane = next
	_last_action_age = 0.0
	_play(SFX_LANE)
	_direction_latch = 1 if direction > 0 else -1


func is_game_over() -> bool:
	return _phase == Phase.GAME_OVER


## Restarts from the countdown and resets distance, coins, combo and pools.
func restart() -> void:
	start(_camera)


func get_phase() -> int:
	return _phase


func get_countdown() -> float:
	return _countdown


func get_go_timer() -> float:
	return _go_timer


func get_distance() -> float:
	return distance


func get_distance_m() -> int:
	return int(distance)


func get_coins() -> int:
	return coins


func get_score() -> int:
	return int(distance) + _bonus_points


func get_best() -> int:
	return _best


func get_combo() -> int:
	return _combo


func get_near_misses() -> int:
	return _near_misses


func get_speed() -> float:
	return _speed


func get_lane() -> int:
	return _lane


func get_player_x() -> float:
	return _player_x


func get_height() -> float:
	return _height


func has_shield() -> bool:
	return _shield


func is_sliding() -> bool:
	return _slide_timer > 0.0


func get_last_event() -> String:
	return _last_event if _event_timer > 0.0 else ""


func get_menu_data() -> Dictionary:
	return GAME_META.duplicate(true)


## Test and demo hook: activates a pooled obstacle, never creates a node.
## Returns the slot index, or -1 when the pool is full.
func spawn_obstacle(kind: int, lane: int, z: float) -> int:
	if kind < KIND_LOW or kind > KIND_FULL or lane < 0 or lane >= LANES:
		return -1
	for index in OBSTACLE_CAP:
		if _obs_active[index] != 0:
			continue
		_obs_active[index] = 1
		_obs_passed[index] = 0
		_obs_kind[index] = kind
		_obs_lane[index] = lane
		_obs_z[index] = z
		_obs_low[index].visible = kind == KIND_LOW
		_obs_high[index].visible = kind == KIND_HIGH
		_obs_full[index].visible = kind == KIND_FULL
		_obs_nodes[index].visible = true
		_obs_nodes[index].position = Vector3(_lane_x(lane), 0.0, z)
		return index
	return -1


## Test and demo hook: activates a pooled coin, never creates a node.
func spawn_coin(lane: int, z: float, y: float = 0.95) -> int:
	if lane < 0 or lane >= LANES:
		return -1
	for index in COIN_CAP:
		if _coin_active[index] != 0:
			continue
		_coin_active[index] = 1
		_coin_lane[index] = lane
		_coin_z[index] = z
		_coin_y[index] = y
		_write_coin_transform(index)
		return index
	return -1


## Test and demo hook: activates a pooled shield, never creates a node.
func spawn_shield(lane: int, z: float) -> int:
	if lane < 0 or lane >= LANES:
		return -1
	for index in PICKUP_CAP:
		if _pickup_active[index] != 0:
			continue
		_pickup_active[index] = 1
		_pickup_lane[index] = lane
		_pickup_z[index] = z
		_pickup_nodes[index].visible = true
		_pickup_nodes[index].position = Vector3(_lane_x(lane), 1.05, z)
		return index
	return -1


## Test and demo hook: hides every dynamic object without touching pools' nodes.
func clear_world() -> void:
	_clear_dynamic()


## Deterministic tests may pick another seed before start().
func set_seed(seed_value: int) -> void:
	_seed_locked = true
	_locked_seed = seed_value
	_rng.seed = seed_value


func get_obstacle_count() -> int:
	return OBSTACLE_CAP


func is_obstacle_active(index: int) -> bool:
	return index >= 0 and index < OBSTACLE_CAP and _obs_active[index] != 0


func get_obstacle_kind(index: int) -> int:
	return _obs_kind[index] if index >= 0 and index < OBSTACLE_CAP else KIND_NONE


func get_obstacle_lane(index: int) -> int:
	return _obs_lane[index] if index >= 0 and index < OBSTACLE_CAP else -1


func get_obstacle_z(index: int) -> float:
	return _obs_z[index] if index >= 0 and index < OBSTACLE_CAP else SPAWN_Z


# --- Simulation -------------------------------------------------------------------


func _read_direction(direction: Vector2) -> void:
	if direction.x > 0.55:
		if _direction_latch <= 0:
			change_lane(1)
		_direction_latch = 1
	elif direction.x < -0.55:
		if _direction_latch >= 0:
			change_lane(-1)
		_direction_latch = -1
	elif absf(direction.x) < 0.2:
		_direction_latch = 0


func _tick_jump_slide(dt: float) -> void:
	if not _grounded:
		_jump_velocity -= GRAVITY * dt
		_height += _jump_velocity * dt
		if _height <= 0.0:
			_height = 0.0
			_jump_velocity = 0.0
			_grounded = true
	if _slide_timer > 0.0:
		_slide_timer = maxf(_slide_timer - dt, 0.0)
	_slide_blend = move_toward(_slide_blend, 1.0 if _slide_timer > 0.0 else 0.0, dt * 9.0)


func _move_player(dt: float) -> void:
	var target := _lane_x(_lane)
	if absf(_player_x - target) < 0.01:
		_player_x = target
	else:
		_player_x = move_toward(_player_x, target, LANE_SPEED * dt)


func _spawn_rows(dt: float) -> void:
	_row_timer += dt
	if _row_timer < _row_interval:
		return
	_row_timer = 0.0
	_row_interval = clampf(21.0 / _speed, 0.72, 1.6)
	_spawn_row()


func _spawn_row() -> void:
	var mask := _pick_pattern()
	for lane in LANES:
		var kind := (mask >> (lane * 2)) & 3
		if kind != KIND_NONE:
			spawn_obstacle(kind, lane, SPAWN_Z)
	var safe_lane := _free_lane(mask)
	_spawn_coin_stream(safe_lane, SPAWN_Z + 2.4)
	var low_lane := -1
	for lane in LANES:
		if ((mask >> (lane * 2)) & 3) == KIND_LOW:
			low_lane = lane
	if low_lane >= 0:
		for index in 3:
			spawn_coin(low_lane, SPAWN_Z + 1.2 + index * 2.0, 1.55)
	if _row_index % 7 == 4:
		spawn_shield(safe_lane, SPAWN_Z + 4.0)
	_row_index += 1


func _spawn_coin_stream(lane: int, start_z: float) -> void:
	for index in 4:
		spawn_coin(lane, start_z + index * 2.5, 0.95)


func _pick_pattern() -> int:
	if distance < 220.0 or _row_index < 3:
		return EASY_PATTERNS[_rng.randi_range(0, EASY_PATTERNS.size() - 1)]
	if _rng.randf() < 0.38:
		return EASY_PATTERNS[_rng.randi_range(0, EASY_PATTERNS.size() - 1)]
	return HARD_PATTERNS[_rng.randi_range(0, HARD_PATTERNS.size() - 1)]


func _free_lane(mask: int) -> int:
	for lane in LANES:
		if ((mask >> (lane * 2)) & 3) == KIND_NONE:
			return lane
	return START_LANE


func _update_obstacles(dt: float) -> void:
	var travel := _speed * dt
	for index in OBSTACLE_CAP:
		if _obs_active[index] == 0:
			continue
		_obs_z[index] += travel
		_obs_nodes[index].position.z = _obs_z[index]
		if _obs_z[index] > DESPAWN_Z:
			_deactivate_obstacle(index)
			continue
		_collide_obstacle(index)
		if _phase != Phase.RUNNING:
			return
		if _obs_active[index] == 0:
			continue
		if _obs_passed[index] == 0 and _obs_z[index] > COLLISION_Z:
			_complete_obstacle(index)


func _collide_obstacle(index: int) -> void:
	var z := _obs_z[index]
	if z < -COLLISION_Z or z > COLLISION_Z:
		return
	var lane_x := _lane_x(_obs_lane[index])
	if absf(_player_x - lane_x) > COLLISION_X:
		return
	var kind := _obs_kind[index]
	var hit := false
	match kind:
		KIND_LOW:
			hit = _height < LOW_TOP
		KIND_HIGH:
			var top := _height + (SLIDE_TOP if _slide_timer > 0.0 else STAND_TOP)
			hit = top > HIGH_BOTTOM
		KIND_FULL:
			hit = _height < FULL_TOP
	if hit:
		_hit_obstacle(index, kind)


func _hit_obstacle(index: int, kind: int) -> void:
	if _invulnerable > 0.0:
		return
	if _shield:
		_shield = false
		_shield_bubble.visible = false
		_invulnerable = 1.0
		_combo = 0
		_last_event = "ESCUDO ROTO"
		_event_timer = 1.0
		_deactivate_obstacle(index)
		_play(SFX_CRASH_SHIELD)
		return
	_phase = Phase.GAME_OVER
	_play(SFX_CRASH)
	result = _crash_line(kind)
	_best = maxi(_best, get_score())
	_height = 0.0
	_jump_velocity = 0.0
	_grounded = true
	_slide_timer = 0.0
	_slide_blend = 0.0
	_go_timer = 0.0
	_last_event = ""
	_event_timer = 0.0


func _complete_obstacle(index: int) -> void:
	_obs_passed[index] = 1
	var lane_x := _lane_x(_obs_lane[index])
	var dx := absf(_player_x - lane_x)
	var kind := _obs_kind[index]
	var counted := false
	var fresh_action := _last_action_age < 0.6
	if kind == KIND_FULL:
		if dx > COLLISION_X:
			counted = true
			if fresh_action and dx < 2.1:
				_award_near_miss()
	elif dx <= COLLISION_X:
		counted = true
		if fresh_action:
			if (kind == KIND_LOW and _height > 0.6) or (kind == KIND_HIGH and _slide_timer > 0.0):
				_award_near_miss()
	if not counted:
		return
	_combo = mini(_combo + 1, COMBO_CAP)
	_bonus_points += COMBO_BONUS * _combo


func _award_near_miss() -> void:
	_near_misses += 1
	_bonus_points += NEAR_MISS_BONUS
	_last_event = "¡ROZÓN! +%d" % NEAR_MISS_BONUS
	_event_timer = 0.9


func _update_coins(dt: float) -> void:
	var travel := _speed * dt
	var center_y := _height + 0.9
	for index in COIN_CAP:
		if _coin_active[index] == 0:
			continue
		_coin_z[index] += travel
		if _coin_z[index] > DESPAWN_Z:
			_coin_active[index] = 0
			_write_coin_transform(index)
			continue
		if absf(_coin_z[index]) < COIN_Z and absf(_player_x - _lane_x(_coin_lane[index])) < COIN_X:
			if absf(center_y - _coin_y[index]) < COIN_Y:
				_coin_active[index] = 0
				_write_coin_transform(index)
				coins += 1
				_play(SFX_COIN)
				_bonus_points += COIN_VALUE
				continue
		_write_coin_transform(index)


func _write_coin_transform(index: int) -> void:
	if _coin_active[index] == 0:
		_coin_multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
		return
	var spin := Basis(Vector3.UP, _elapsed * 4.0 + index * 0.55)
	var tilt := Basis(Vector3.RIGHT, PI * 0.5)
	var origin := Vector3(_lane_x(_coin_lane[index]),
		_coin_y[index] + sin(_elapsed * 5.0 + index * 0.7) * 0.07, _coin_z[index])
	_coin_multimesh.set_instance_transform(index, Transform3D(spin * tilt, origin))


func _update_pickups(dt: float) -> void:
	var travel := _speed * dt
	for index in PICKUP_CAP:
		if _pickup_active[index] == 0:
			continue
		_pickup_z[index] += travel
		var node := _pickup_nodes[index]
		node.position.z = _pickup_z[index]
		node.position.y = 1.05 + sin(_elapsed * 3.4 + index) * 0.12
		node.rotation.y = _elapsed * 2.2
		if _pickup_z[index] > DESPAWN_Z:
			_pickup_active[index] = 0
			node.visible = false
			continue
		if absf(_pickup_z[index]) < 0.9 and absf(_player_x - _lane_x(_pickup_lane[index])) < 0.9 and _height < 1.4:
			_pickup_active[index] = 0
			node.visible = false
			_shield = true
			_shield_bubble.visible = true
			_last_event = "ESCUDO SINDICAL"
			_event_timer = 1.1


func _crash_line(kind: int) -> String:
	match kind:
		KIND_LOW:
			return "Tropezaste con el trámite"
		KIND_HIGH:
			return "Te noqueó la reunión de las 8"
		_:
			return "RRHH bloqueó el carril"


func _update_track(dt: float, speed: float) -> void:
	var travel := speed * dt
	for index in DASH_PER_SIDE:
		_dash_z[index] += travel
		if _dash_z[index] > 12.0:
			_dash_z[index] -= 96.0
		_dash_multimesh.set_instance_transform(index,
			Transform3D(Basis.IDENTITY, Vector3(-LANE_SPACING * 0.5, 0.02, _dash_z[index])))
		_dash_multimesh.set_instance_transform(index + DASH_PER_SIDE,
			Transform3D(Basis.IDENTITY, Vector3(LANE_SPACING * 0.5, 0.02, _dash_z[index])))
	for index in _arch_z.size():
		_arch_z[index] += travel
		if _arch_z[index] > 12.0:
			_arch_z[index] -= 108.0
		_arches[index].position.z = _arch_z[index]
	for index in _building_z.size():
		_building_z[index] += travel * 0.92
		if _building_z[index] > 14.0:
			_building_z[index] -= 112.0
		_buildings[index].position.z = _building_z[index]
	for index in _scenery_z.size():
		_scenery_z[index] += travel * _scenery_rate[index]
		if _scenery_z[index] > _scenery_wrap[index]:
			_scenery_z[index] -= _scenery_span[index]
		_scenery[index].position.z = _scenery_z[index]


func _animate_player(dt: float, speed_ratio: float) -> void:
	_run_cycle += dt * (5.0 + speed_ratio * 11.0)
	var sliding := _slide_blend > 0.02
	var swing := sin(_run_cycle) * (0.62 if _grounded and not sliding else 0.25)
	if not _grounded:
		_leg_left.rotation.x = 0.62
		_leg_right.rotation.x = -0.42
		_arm_left.rotation.x = -0.7
		_arm_right.rotation.x = -0.7
	elif sliding:
		_leg_left.rotation.x = -0.15
		_leg_right.rotation.x = 0.25
		_arm_left.rotation.x = 0.35
		_arm_right.rotation.x = 0.35
	else:
		_leg_left.rotation.x = swing
		_leg_right.rotation.x = -swing
		_arm_left.rotation.x = -swing * 0.85
		_arm_right.rotation.x = swing * 0.85
	var bob := 0.0
	if _grounded and not sliding and _phase == Phase.RUNNING:
		bob = absf(sin(_run_cycle)) * 0.055
	_taco_body.position.y = bob - _slide_blend * 0.36
	_taco_body.rotation.x = -_slide_blend * 1.18
	var lane_lean := clampf((_player_x - _lane_x(_lane)) * -0.18, -0.16, 0.16)
	_taco_body.rotation.z = lerpf(_taco_body.rotation.z, lane_lean, minf(dt * 10.0, 1.0))
	if _phase == Phase.IDLE:
		_taco_body.rotation.y = sin(_elapsed * 0.8) * 0.32
	else:
		_taco_body.rotation.y = lerpf(_taco_body.rotation.y, 0.0, minf(dt * 6.0, 1.0))
	_player.position = Vector3(_player_x, _height, PLAYER_Z)
	if _shield_bubble.visible:
		_shield_bubble.position.y = 0.95 + sin(_elapsed * 4.0) * 0.04
		_shield_ring.rotation.z = _elapsed * 1.4


func _animate_game_over(dt: float) -> void:
	_taco_body.position.y = move_toward(_taco_body.position.y, 0.0, dt * 2.0)
	_taco_body.rotation.x = lerpf(_taco_body.rotation.x, -1.35, minf(dt * 6.0, 1.0))
	_taco_body.rotation.z = lerpf(_taco_body.rotation.z, 0.28, minf(dt * 5.0, 1.0))
	_taco_body.scale = _taco_body.scale.lerp(Vector3(1.06, 0.82, 1.06), minf(dt * 5.0, 1.0))
	_player.position = Vector3(_player_x, _height, PLAYER_Z)


func _update_camera(dt: float, snap: bool) -> void:
	if not _camera_owned:
		return
	if _camera == null or not is_instance_valid(_camera):
		_find_camera()
		if _camera == null:
			return
	var weight := 1.0 if snap else 1.0 - exp(-7.5 * dt)
	_camera_x = lerpf(_camera_x, _player_x * CAMERA_LANE_FOLLOW, weight)
	_look_x = lerpf(_look_x, _player_x * CAMERA_LOOK_FOLLOW, weight)
	_camera.global_position = Vector3(_camera_x, CAMERA_Y, CAMERA_Z)
	_camera.look_at(Vector3(_look_x, CAMERA_LOOK_Y, CAMERA_LOOK_Z), Vector3.UP)
	_player_glow.position = Vector3(_player_x * 0.3, 3.6, 2.5)


func _find_camera() -> void:
	if _camera != null and is_instance_valid(_camera):
		return
	if not is_inside_tree():
		return
	var viewport := get_viewport()
	if viewport != null:
		_camera = viewport.get_camera_3d()


func _snapshot_camera(cam: Camera3D) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	if _camera_saved and _saved_camera == cam:
		return
	if _camera_saved:
		_restore_camera()
	_saved_camera = cam
	_saved_camera_environment = cam.environment
	_saved_camera_fov = cam.fov
	_saved_camera_near = cam.near
	_saved_camera_far = cam.far
	_saved_camera_transform = cam.transform
	_camera_saved = true


func _restore_camera() -> void:
	if not _camera_saved:
		return
	if _saved_camera != null and is_instance_valid(_saved_camera):
		_saved_camera.environment = _saved_camera_environment
		_saved_camera.fov = _saved_camera_fov
		_saved_camera.near = _saved_camera_near
		_saved_camera.far = _saved_camera_far
		_saved_camera.transform = _saved_camera_transform
	_saved_camera = null
	_saved_camera_environment = null
	_camera_saved = false


func _lane_x(lane: int) -> float:
	return (float(lane) - 1.0) * LANE_SPACING


func _reset_run() -> void:
	distance = 0.0
	coins = 0
	result = ""
	_step_accumulator = 0.0
	_speed = START_SPEED
	_row_timer = 1.1
	_row_interval = 1.3
	_row_index = 0
	_bonus_points = 0
	_combo = 0
	_near_misses = 0
	_last_event = ""
	_event_timer = 0.0
	_last_action_age = 10.0
	_lane = START_LANE
	_player_x = 0.0
	_direction_latch = 0
	_shield = false
	_invulnerable = 0.0
	_clear_dynamic()
	_reset_player_pose()


func _reset_player_pose() -> void:
	_height = 0.0
	_jump_velocity = 0.0
	_grounded = true
	_slide_timer = 0.0
	_slide_blend = 0.0
	_player.position = Vector3(_player_x, 0.0, PLAYER_Z)
	_taco_body.position = Vector3.ZERO
	_taco_body.rotation = Vector3.ZERO
	_taco_body.scale = Vector3.ONE
	_leg_left.rotation.x = 0.0
	_leg_right.rotation.x = 0.0
	_arm_left.rotation.x = 0.0
	_arm_right.rotation.x = 0.0
	if _shield_bubble != null:
		_shield_bubble.visible = false


func _clear_dynamic() -> void:
	for index in OBSTACLE_CAP:
		_deactivate_obstacle(index)
	for index in COIN_CAP:
		_coin_active[index] = 0
		_write_coin_transform(index)
	for index in PICKUP_CAP:
		_pickup_active[index] = 0
		_pickup_nodes[index].visible = false


func _deactivate_obstacle(index: int) -> void:
	_obs_active[index] = 0
	_obs_passed[index] = 0
	_obs_nodes[index].visible = false


# --- Scene construction -----------------------------------------------------------


func _build_materials() -> void:
	_materials["floor"] = _material(FLOOR_COLOR, 0.95)
	_materials["sidewalk"] = _material(SIDEWALK, 1.0)
	_materials["rail"] = _material(RAIL, 0.8)
	_materials["line"] = _emissive(LANE_LINE, 0.28)
	_materials["arch"] = _material(ARCH, 0.85)
	_materials["window"] = _emissive(WINDOW, 0.32)
	_materials["building_a"] = _material(BUILDING_A, 1.0)
	_materials["building_b"] = _material(BUILDING_B, 1.0)
	_materials["portal"] = _material(PORTAL, 0.9)
	_materials["adobe"] = _material(Color("e07a4c"), 0.95)
	_materials["rosa"] = _material(Color("e4577a"), 0.92)
	_materials["amarillo"] = _material(Color("f2c14e"), 0.9)
	_materials["blanco"] = _material(Color("f7f1e6"), 0.85)
	_materials["turquesa"] = _material(Color("1aa6a6"), 0.88)
	_materials["earth"] = _material(Color("c4894a"), 1.0)
	_materials["field"] = _material(Color("7dae55"), 1.0)
	_materials["trunk"] = _material(Color("6b4423"), 0.95)
	_materials["foliage"] = _material(Color("2f8f4e"), 0.9)
	_materials["foliage_dark"] = _material(Color("1f6b38"), 0.92)
	_materials["cactus"] = _material(Color("3d9a45"), 0.85)
	_materials["volcano"] = _material(Color("6a5348"), 1.0)
	_materials["snow"] = _material(Color("f4f7fb"), 0.7)
	_materials["cloud"] = _material(Color("c9c3b6"), 0.8)
	_materials["door"] = _material(Color("5c3317"), 0.9)
	_materials["cornice"] = _material(Color("f4efe6"), 0.8)
	_materials["tortilla"] = _material(Color("f2ad53"), 0.92)
	_materials["tortilla_dark"] = _material(Color("c97a2b"), 0.95)
	_materials["lettuce"] = _material(Color("4cc35a"), 0.9)
	_materials["tomato"] = _material(Color("e0453f"), 0.9)
	_materials["cheese"] = _material(Color("ffd75e"), 0.85)
	_materials["face"] = _material(Color("241a20"), 0.9)
	_materials["eye"] = _material(Color("f7f2e8"), 0.7)
	_materials["pants"] = _material(Color("272240"), 0.95)
	_materials["shoe"] = _material(Color("15121d"), 0.8)
	_materials["badge"] = _material(Color("f7f2e8"), 0.7)
	_materials["badge_blue"] = _material(Color("2f80ed"), 0.8)
	_materials["low"] = _material(Color("c8951d"), 0.85)
	_materials["low_light"] = _emissive(Color("ffc629"), 1.5)
	_materials["low_dark"] = _material(Color("1c1822"), 0.9)
	_materials["high"] = _material(Color("16879c"), 0.8)
	_materials["high_light"] = _emissive(Color("22d3ee"), 1.2)
	_materials["high_dark"] = _material(Color("123844"), 0.9)
	_materials["full"] = _material(Color("9c2f45"), 0.8)
	_materials["full_light"] = _emissive(Color("f04e6a"), 1.3)
	_materials["full_panel"] = _emissive(Color("ff8fa3"), 0.9)
	_materials["coin"] = _emissive(Color("ffd34e"), 1.7)
	_materials["shield"] = _emissive(Color("6fffe0"), 1.6)
	_materials["shield_ring"] = _emissive(Color("a8fff2"), 1.1)
	var bubble := StandardMaterial3D.new()
	bubble.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble.cull_mode = BaseMaterial3D.CULL_DISABLED
	bubble.albedo_color = Color(0.44, 1.0, 0.88, 0.16)
	bubble.emission_enabled = true
	bubble.emission = Color("6fffe0")
	bubble.emission_energy_multiplier = 0.7
	_materials["bubble"] = bubble


func _build_track() -> void:
	_box(self, Vector3(8.4, 0.3, 110.0), Vector3(0.0, -0.15, -40.0), _materials["floor"], false)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(5.2, 0.16, 110.0), Vector3(side * 6.8, -0.08, -40.0), _materials["sidewalk"], false)
		_box(self, Vector3(0.24, 0.52, 110.0), Vector3(side * 4.02, 0.25, -40.0), _materials["rail"], false)
		_box(self, Vector3(0.1, 0.05, 110.0), Vector3(side * 3.88, 0.53, -40.0), _materials["line"], false)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.12, 0.03, 2.6)
	_dash_multimesh = MultiMesh.new()
	_dash_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_dash_multimesh.mesh = dash_mesh
	_dash_multimesh.instance_count = DASH_PER_SIDE * 2
	_dash_multimesh.custom_aabb = AABB(Vector3(-4.0, -1.0, -110.0), Vector3(8.0, 4.0, 130.0))
	var dash_instance := MultiMeshInstance3D.new()
	dash_instance.multimesh = _dash_multimesh
	dash_instance.material_override = _materials["line"]
	dash_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dash_instance)
	for index in DASH_PER_SIDE:
		var start_z := -48.0 + index * 8.0
		_dash_z.append(start_z)
		_dash_multimesh.set_instance_transform(index,
			Transform3D(Basis.IDENTITY, Vector3(-LANE_SPACING * 0.5, 0.02, start_z)))
		_dash_multimesh.set_instance_transform(index + DASH_PER_SIDE,
			Transform3D(Basis.IDENTITY, Vector3(LANE_SPACING * 0.5, 0.02, start_z)))
	for index in 4:
		var arch := Node3D.new()
		arch.position.z = -96.0 + index * 24.0
		add_child(arch)
		_box(arch, Vector3(0.24, 6.6, 0.28), Vector3(-4.55, 3.3, 0.0), _materials["arch"], false)
		_box(arch, Vector3(0.24, 6.6, 0.28), Vector3(4.55, 3.3, 0.0), _materials["arch"], false)
		_box(arch, Vector3(9.35, 0.36, 0.34), Vector3(0.0, 6.66, 0.0), _materials["arch"], false)
		_box(arch, Vector3(8.8, 0.07, 0.2), Vector3(0.0, 6.46, 0.02), _materials["amarillo"], false)
		for flag in 7:
			var flag_key := "rosa"
			match flag % 4:
				0:
					flag_key = "rosa"
				1:
					flag_key = "amarillo"
				2:
					flag_key = "turquesa"
				_:
					flag_key = "foliage"
			_box(arch, Vector3(0.55, 0.7, 0.04), Vector3(-3.3 + float(flag) * 1.1, 5.85, 0.2),
				_materials[flag_key], false)
		_arches.append(arch)
		_arch_z.append(-96.0 + index * 24.0)
	for side in [-1.0, 1.0]:
		for index in 4:
			var building := Node3D.new()
			add_child(building)
			var height := 7.0 + float((index * 7 + (0 if side < 0.0 else 3)) % 9)
			var depth := 9.0 + float((index * 3) % 5)
			var width := 4.6 + float((index * 5) % 3)
			var facade_key := "adobe"
			match (index + (0 if side < 0.0 else 2)) % 5:
				0:
					facade_key = "adobe"
				1:
					facade_key = "rosa"
				2:
					facade_key = "amarillo"
				3:
					facade_key = "blanco"
				_:
					facade_key = "turquesa"
			var mat := _materials[facade_key] as StandardMaterial3D
			var center_x: float = side * (7.6 + width * 0.5)
			_box(building, Vector3(width, height, depth), Vector3(center_x, height * 0.5, 0.0), mat, false)
			_box(building, Vector3(width + 0.12, 0.28, depth + 0.08), Vector3(center_x, height - 0.14, 0.0),
				_materials["cornice"], false)
			_box(building, Vector3(0.16, 1.35, 0.7), Vector3(side * 7.52, 0.68, 0.0), _materials["door"], false)
			for floor_index in 3:
				var window_y := 1.7 + float(floor_index) * (height * 0.22)
				_box(building, Vector3(0.12, 0.42, depth * 0.55), Vector3(side * 7.52, window_y, 0.0),
					_materials["window"], false)
			if index % 3 == 0:
				_sphere(building, width * 0.28, width * 0.5, Vector3(center_x, height + width * 0.12, 0.0),
					_materials["blanco"], false, 8, 5)
			var start_z := -100.0 + index * 24.0 + (0.0 if side < 0.0 else 12.0)
			building.position.z = start_z
			_buildings.append(building)
			_building_z.append(start_z)
	_build_portal()
	_build_horizon()


func _build_portal() -> void:
	var portal := Node3D.new()
	add_child(portal)
	portal.position = Vector3(0.0, 0.0, -78.0)
	_box(portal, Vector3(0.7, 6.2, 0.8), Vector3(-5.2, 3.1, 0.0), _materials["portal"], false)
	_box(portal, Vector3(0.7, 6.2, 0.8), Vector3(5.2, 3.1, 0.0), _materials["portal"], false)
	_box(portal, Vector3(11.1, 0.8, 0.9), Vector3(0.0, 5.9, 0.0), _materials["portal"], false)
	_box(portal, Vector3(4.2, 0.78, 0.16), Vector3(0.0, 5.05, 0.5), _materials["full_light"], false)
	var sign := Label3D.new()
	sign.text = "TACO EXPRESS"
	sign.font_size = 96
	sign.pixel_size = 0.0045
	sign.modulate = Color("e9e4ff")
	sign.outline_size = 18
	sign.outline_modulate = Color("1b1528")
	sign.position = Vector3(0.0, 5.05, 0.62)
	portal.add_child(sign)


func _build_horizon() -> void:
	_box(self, Vector3(120.0, 0.4, 200.0), Vector3(0.0, -0.55, -60.0), _materials["earth"], false)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(28.0, 0.25, 180.0), Vector3(side * 32.0, -0.28, -50.0), _materials["field"], false)
	for index in 8:
		var tree := Node3D.new()
		add_child(tree)
		var side := -1.0 if index % 2 == 0 else 1.0
		var x := side * (5.85 + float(index % 3) * 0.35)
		_cyl(tree, 0.14, 1.6, Vector3(x, 0.8, 0.0), _materials["trunk"], 6)
		_sphere(tree, 0.78, 1.5, Vector3(x, 2.05, 0.0), _materials["foliage"], false, 8, 5)
		_sphere(tree, 0.48, 0.9, Vector3(x + side * 0.42, 1.65, 0.15), _materials["foliage_dark"], false, 8, 4)
		var z := -104.0 + float(index) * 14.0
		_add_scenery(tree, z, 0.98, 16.0, 112.0)
	for index in 6:
		var cactus := Node3D.new()
		add_child(cactus)
		var side := -1.0 if index % 2 == 0 else 1.0
		var x := side * 14.6
		_box(cactus, Vector3(0.28, 1.8, 0.7), Vector3(x, 0.9, 0.0), _materials["cactus"], false)
		_box(cactus, Vector3(0.7, 0.22, 0.55), Vector3(x + side * 0.35, 1.15, 0.0), _materials["cactus"], false)
		_box(cactus, Vector3(0.22, 0.55, 0.5), Vector3(x + side * 0.62, 1.5, 0.0), _materials["cactus"], false)
		var z := -96.0 + float(index) * 18.0
		_add_scenery(cactus, z, 0.86, 18.0, 108.0)
	for index in 10:
		var block := Node3D.new()
		add_child(block)
		var height := 6.0 + float((index * 5) % 11)
		var width := 4.2 + float((index * 3) % 4)
		var side := -1.0 if index < 5 else 1.0
		var slot := index % 5
		var x := side * (20.0 + float(slot) * 6.5)
		var key := "adobe"
		match index % 5:
			0:
				key = "adobe"
			1:
				key = "rosa"
			2:
				key = "amarillo"
			3:
				key = "blanco"
			_:
				key = "turquesa"
		_box(block, Vector3(width, height, 5.5), Vector3(x, height * 0.5, 0.0), _materials[key], false)
		_box(block, Vector3(width * 0.7, 0.35, 0.12), Vector3(x, height * 0.45, 2.8), _materials["window"], false)
		_box(block, Vector3(width * 0.7, 0.35, 0.12), Vector3(x, height * 0.72, 2.8), _materials["window"], false)
		var z := -120.0 + float(slot) * 22.0 + (0.0 if side < 0.0 else 11.0)
		_add_scenery(block, z, 0.42, 20.0, 110.0)
	for index in 2:
		var volcano := Node3D.new()
		add_child(volcano)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.4
		cone.bottom_radius = 7.5
		cone.height = 16.0
		cone.radial_segments = 8
		var cone_node := MeshInstance3D.new()
		cone_node.mesh = cone
		cone_node.position = Vector3(0.0, 8.0, 0.0)
		cone_node.material_override = _materials["volcano"]
		cone_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		volcano.add_child(cone_node)
		_sphere(volcano, 1.3, 1.6, Vector3(0.0, 15.6, 0.0), _materials["snow"], false, 8, 4)
		volcano.position.x = -28.0 if index == 0 else 34.0
		var z := -150.0 - float(index) * 18.0
		_add_scenery(volcano, z, 0.16, 30.0, 160.0)
	var church := Node3D.new()
	add_child(church)
	_box(church, Vector3(5.2, 9.0, 4.4), Vector3(0.0, 4.5, 0.0), _materials["blanco"], false)
	_sphere(church, 2.1, 3.2, Vector3(0.0, 9.6, 0.0), _materials["amarillo"], false, 10, 6)
	_box(church, Vector3(0.22, 1.6, 0.22), Vector3(0.0, 12.2, 0.0), _materials["door"], false)
	_box(church, Vector3(1.1, 0.18, 0.18), Vector3(0.0, 12.7, 0.0), _materials["door"], false)
	church.position.x = 16.5
	_add_scenery(church, -132.0, 0.28, 24.0, 140.0)
	for index in 5:
		var cloud := Node3D.new()
		add_child(cloud)
		_sphere(cloud, 2.4, 1.3, Vector3(0.0, 0.0, 0.0), _materials["cloud"], false, 8, 4)
		_sphere(cloud, 1.7, 1.1, Vector3(2.2, 0.25, 0.2), _materials["cloud"], false, 8, 4)
		_sphere(cloud, 1.5, 1.0, Vector3(-1.8, 0.15, -0.3), _materials["cloud"], false, 8, 4)
		cloud.position.x = -24.0 + float(index) * 12.0
		cloud.position.y = 16.5 + float(index % 3) * 1.4
		var z := -70.0 - float(index) * 16.0
		_add_scenery(cloud, z, 0.08, 24.0, 80.0)


func _add_scenery(node: Node3D, z: float, rate: float, wrap_z: float, span: float) -> void:
	node.position.z = z
	_scenery.append(node)
	_scenery_z.append(z)
	_scenery_rate.append(rate)
	_scenery_wrap.append(wrap_z)
	_scenery_span.append(span)


func _build_sky() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3d6d90")
	sky_mat.sky_horizon_color = Color("c4b090")
	sky_mat.sky_curve = 0.16
	sky_mat.ground_bottom_color = Color("6a4e36")
	sky_mat.ground_horizon_color = Color("a08058")
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("8d8070")
	_environment.ambient_light_energy = 0.28
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("a89880")
	_environment.fog_density = 0.004
	_environment.fog_sky_affect = 0.2
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.tonemap_exposure = 0.72
	_environment.glow_enabled = true
	_environment.glow_intensity = 0.04
	_environment.glow_bloom = 0.0


func _build_player() -> void:
	_player = Node3D.new()
	_player.name = "Taco"
	add_child(_player)
	_taco_body = Node3D.new()
	_taco_body.name = "Body"
	_player.add_child(_taco_body)
	# Tortilla: a low-poly U shell. The outer face looks back at the camera.
	_box(_taco_body, Vector3(0.98, 0.2, 0.66), Vector3(0.0, 0.61, 0.0), _materials["tortilla"], true)
	for side in [-1.0, 1.0]:
		var wall := _box(_taco_body, Vector3(0.2, 0.8, 0.66), Vector3(side * 0.47, 0.94, 0.0),
			_materials["tortilla"], true)
		wall.rotation.z = side * -0.16
		var rim := _box(_taco_body, Vector3(0.19, 0.3, 0.7), Vector3(side * 0.52, 1.34, 0.0),
			_materials["tortilla_dark"], true)
		rim.rotation.z = side * -0.5
	_box(_taco_body, Vector3(0.92, 0.9, 0.1), Vector3(0.0, 0.99, 0.29), _materials["tortilla"], true)
	# Filling peeking over the rim.
	_box(_taco_body, Vector3(0.6, 0.18, 0.36), Vector3(-0.02, 1.44, 0.0), _materials["lettuce"], true)
	_box(_taco_body, Vector3(0.2, 0.2, 0.3), Vector3(-0.22, 1.5, 0.02), _materials["tomato"], true)
	_box(_taco_body, Vector3(0.16, 0.16, 0.28), Vector3(0.24, 1.49, 0.0), _materials["cheese"], true)
	# Face on the camera-facing panel.
	for side in [-1.0, 1.0]:
		_box(_taco_body, Vector3(0.23, 0.27, 0.04), Vector3(side * 0.2, 1.14, 0.355), _materials["eye"], true)
		_box(_taco_body, Vector3(0.09, 0.13, 0.03), Vector3(side * 0.2 + side * 0.025, 1.12, 0.38),
			_materials["face"], true)
		var brow := _box(_taco_body, Vector3(0.25, 0.055, 0.035), Vector3(side * 0.2, 1.35, 0.36),
			_materials["face"], true)
		brow.rotation.z = side * 0.22
	_box(_taco_body, Vector3(0.3, 0.06, 0.035), Vector3(0.0, 0.84, 0.36), _materials["face"], true)
	for side in [-1.0, 1.0]:
		var mouth := _box(_taco_body, Vector3(0.1, 0.05, 0.035), Vector3(side * 0.17, 0.87, 0.36),
			_materials["face"], true)
		mouth.rotation.z = side * 0.55
	# Corporate badge.
	_box(_taco_body, Vector3(0.23, 0.3, 0.035), Vector3(-0.3, 0.68, 0.36), _materials["badge"], true)
	_box(_taco_body, Vector3(0.23, 0.08, 0.04), Vector3(-0.3, 0.79, 0.37), _materials["badge_blue"], true)
	# Legs and arms: pivots animate in _animate_player().
	_leg_left = _build_limb(-0.27, 0.63, 0.16, 0.5, 0.22, 0.12, 0.36, _materials["pants"], _materials["shoe"])
	_leg_right = _build_limb(0.27, 0.63, 0.16, 0.5, 0.22, 0.12, 0.36, _materials["pants"], _materials["shoe"])
	_arm_left = _build_arm(-0.56, 1.16, -1.0)
	_arm_right = _build_arm(0.56, 1.16, 1.0)
	# Shield bubble, hidden until a shield pickup is collected.
	_shield_bubble = Node3D.new()
	_shield_bubble.name = "Shield"
	_player.add_child(_shield_bubble)
	var bubble := _sphere(_shield_bubble, 1.08, 2.16, Vector3(0.0, 0.95, 0.0), _materials["bubble"], false)
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := _torus(_shield_bubble, 0.92, 0.055, Vector3(0.0, 0.95, 0.0), _materials["shield_ring"])
	ring.rotation.x = PI * 0.5
	_shield_ring = ring
	_shield_bubble.visible = false


func _build_limb(x: float, y: float, width: float, thigh: float, depth: float, shoe_height: float,
		shoe_depth: float, pants: Material, shoe: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, y, 0.0)
	_taco_body.add_child(pivot)
	_box(pivot, Vector3(width, thigh, depth), Vector3(0.0, -thigh * 0.5, 0.0), pants, true)
	_box(pivot, Vector3(width + 0.07, shoe_height, shoe_depth), Vector3(0.0, -thigh - shoe_height * 0.5, 0.08),
		shoe, true)
	return pivot


func _build_arm(x: float, y: float, side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(x, y, 0.0)
	_taco_body.add_child(pivot)
	_box(pivot, Vector3(0.13, 0.42, 0.15), Vector3(0.0, -0.19, 0.0), _materials["tortilla"], true)
	_box(pivot, Vector3(0.16, 0.16, 0.17), Vector3(side * 0.015, -0.44, 0.0), _materials["tortilla_dark"], true)
	return pivot


func _build_obstacle_pool() -> void:
	_obs_kind.resize(OBSTACLE_CAP)
	_obs_lane.resize(OBSTACLE_CAP)
	_obs_z.resize(OBSTACLE_CAP)
	_obs_active.resize(OBSTACLE_CAP)
	_obs_passed.resize(OBSTACLE_CAP)
	for index in OBSTACLE_CAP:
		var root := Node3D.new()
		root.name = "Obstacle%d" % index
		root.visible = false
		add_child(root)
		var low := Node3D.new()
		root.add_child(low)
		_build_low_obstacle(low)
		var high := Node3D.new()
		root.add_child(high)
		_build_high_obstacle(high)
		var full := Node3D.new()
		root.add_child(full)
		_build_full_obstacle(full)
		low.visible = false
		high.visible = false
		full.visible = false
		_obs_nodes.append(root)
		_obs_low.append(low)
		_obs_high.append(high)
		_obs_full.append(full)


func _build_low_obstacle(parent: Node3D) -> void:
	_box(parent, Vector3(1.72, 0.12, 0.54), Vector3(0.0, 0.06, 0.0), _materials["low_dark"], true)
	_box(parent, Vector3(1.72, 0.62, 0.26), Vector3(0.0, 0.44, 0.0), _materials["low"], true)
	_box(parent, Vector3(1.58, 0.09, 0.28), Vector3(0.0, 0.52, 0.0), _materials["low_light"], false)
	for side in [-1.0, 1.0]:
		var chevron := _box(parent, Vector3(0.13, 0.58, 0.29), Vector3(side * 0.46, 0.43, 0.01),
			_materials["low_dark"], true)
		chevron.rotation.z = side * 0.55


func _build_high_obstacle(parent: Node3D) -> void:
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.16, 3.1, 0.24), Vector3(side * 1.02, 1.55, 0.0), _materials["high_dark"], true)
	_box(parent, Vector3(1.9, 0.7, 0.3), Vector3(0.0, 1.9, 0.0), _materials["high"], true)
	_box(parent, Vector3(1.72, 0.1, 0.32), Vector3(0.0, 1.62, 0.0), _materials["high_light"], false)
	var clock := _torus(parent, 0.24, 0.045, Vector3(0.0, 1.92, 0.18), _materials["high_light"])
	clock.rotation.x = PI * 0.5
	_box(parent, Vector3(0.03, 0.16, 0.03), Vector3(0.0, 1.95, 0.2), _materials["high_light"], false)
	_box(parent, Vector3(0.11, 0.03, 0.03), Vector3(0.05, 1.92, 0.2), _materials["high_light"], false)


func _build_full_obstacle(parent: Node3D) -> void:
	_box(parent, Vector3(1.74, 2.55, 0.74), Vector3(0.0, 1.275, 0.0), _materials["full"], true)
	_box(parent, Vector3(1.48, 1.62, 0.06), Vector3(0.0, 1.42, 0.4), _materials["full_panel"], false)
	for row in 3:
		_box(parent, Vector3(0.94, 0.12, 0.04), Vector3(0.0, 0.93 + row * 0.38, 0.44), _materials["face"], false)
	_box(parent, Vector3(0.42, 0.13, 0.3), Vector3(0.0, 2.62, 0.0), _materials["full_light"], false)
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.12, 2.55, 0.78), Vector3(side * 0.93, 1.275, 0.0), _materials["full_light"], false)


func _build_coin_pool() -> void:
	_coin_lane.resize(COIN_CAP)
	_coin_z.resize(COIN_CAP)
	_coin_y.resize(COIN_CAP)
	_coin_active.resize(COIN_CAP)
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.24
	coin_mesh.bottom_radius = 0.24
	coin_mesh.height = 0.07
	coin_mesh.radial_segments = 10
	_coin_multimesh = MultiMesh.new()
	_coin_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_coin_multimesh.mesh = coin_mesh
	_coin_multimesh.instance_count = COIN_CAP
	_coin_multimesh.custom_aabb = AABB(Vector3(-4.0, 0.0, -70.0), Vector3(8.0, 3.0, 80.0))
	var coin_instance := MultiMeshInstance3D.new()
	coin_instance.multimesh = _coin_multimesh
	coin_instance.material_override = _materials["coin"]
	coin_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(coin_instance)
	for index in COIN_CAP:
		_coin_multimesh.set_instance_transform(index, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


func _build_pickup_pool() -> void:
	_pickup_lane.resize(PICKUP_CAP)
	_pickup_z.resize(PICKUP_CAP)
	_pickup_active.resize(PICKUP_CAP)
	for index in PICKUP_CAP:
		var root := Node3D.new()
		root.name = "Shield%d" % index
		root.visible = false
		add_child(root)
		var gem := _sphere(root, 0.3, 0.62, Vector3.ZERO, _materials["shield"], false, 6, 3)
		gem.rotation.z = PI * 0.25
		var ring := _torus(root, 0.43, 0.035, Vector3.ZERO, _materials["shield_ring"])
		ring.rotation.x = PI * 0.5
		_pickup_nodes.append(root)


func _build_lighting() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "TacoSun"
	_sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	_sun.light_color = Color("ffe2b8")
	_sun.light_energy = 0.85
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 42.0
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 1.2
	add_child(_sun)
	_fill = DirectionalLight3D.new()
	_fill.name = "TacoFill"
	_fill.rotation_degrees = Vector3(28.0, 145.0, 0.0)
	_fill.light_color = Color("c4846a")
	_fill.light_energy = 0.1
	add_child(_fill)
	_player_glow = OmniLight3D.new()
	_player_glow.name = "TacoGlow"
	_player_glow.position = Vector3(0.0, 3.6, 2.5)
	_player_glow.light_color = Color("e0b070")
	_player_glow.light_energy = 0.22
	_player_glow.omni_range = 6.0
	add_child(_player_glow)


# --- Primitives -------------------------------------------------------------------


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	return material


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _box(parent: Node, size: Vector3, position: Vector3, material: Material, shadow: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = position
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _cyl(parent: Node, radius: float, height: float, position: Vector3, material: Material,
		segments: int = 8) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	node.mesh = mesh
	node.position = position
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _sphere(parent: Node, radius: float, height: float, position: Vector3, material: Material,
		shadow: bool, radial: int = 12, rings: int = 6) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = radial
	mesh.rings = rings
	node.mesh = mesh
	node.position = position
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _torus(parent: Node, inner: float, outer: float, position: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 16
	mesh.ring_segments = 6
	node.mesh = mesh
	node.position = position
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _play(stream: AudioStream) -> void:
	if not sound_enabled:
		return
	_sound.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	_sound.stream = stream
	_sound.play()
