extends Node3D
## Psychosis hallucinations (docs/design/requirements/19_state_modifiers.md, section 5).
##
## While active, the shadows of Paso de Niebla haunt the player as intangible ghosts:
## one to three stand on the floor a few metres away, at the left or right edge of the
## view or behind the player, waiting to be seen when the player turns around. A ghost
## fades when the player looks straight at it or walks up to it, and another turns up a
## few seconds later. Only the shadows appear, never the woman or the child (user
## decision, 8/12). Display only: R1 injects the player camera and drives
## [method set_active] from the WellbeingCycle psychosis signals. The ghosts are
## see-through meshes with no collision, so they never block the player.
## Contract: docs/contracts/presentation_hud.md ("Psychosis hallucinations").

const FogFigures := preload("res://game/presentation/hud/arcade/fog_figures.gd")

# PROVISIONAL (R5: psychosis hallucinations). Ranges are (min, max).
const MAX_FIGURES := 3
const REDUCED_MAX_FIGURES := 1
const FIRST_DELAY_SECONDS := Vector2(0.8, 1.8)
const SPAWN_INTERVAL_SECONDS := Vector2(2.5, 5.0)
const REDUCED_SPAWN_FACTOR := 1.8
const LIFETIME_SECONDS := Vector2(5.0, 9.0)
const DISTANCE_METRES := Vector2(3.0, 6.5)
## Where an edge ghost stands across the horizontal half view: 0 is the centre, 1 the edge.
const EDGE_FRACTION := Vector2(0.62, 0.9)
## Share of the ghosts that wait behind the player, within this angle of straight back.
const BEHIND_CHANCE := 0.4
const BEHIND_SPREAD_DEGREES := 50.0
const BEHIND_DISTANCE_METRES := Vector2(2.5, 5.0)
## A ghost the player walks up to (or that creeps this close) fades away.
const NEAR_VANISH_METRES := 1.8
const GAZE_ANGLE_DEGREES := 12.0
const FADE_IN_SECONDS := 1.6
const FADE_OUT_SECONDS := 1.2
const GAZE_FADE_SECONDS := 0.45
const MAX_OPACITY := 0.75
const DRIFT_SPEED := 0.1
## A ghost pulled in front of a wall keeps this gap, and is dropped if that leaves it
## closer than MIN_DISTANCE_METRES.
const WALL_GAP_METRES := 0.5
const MIN_DISTANCE_METRES := 2.3
## Two ghosts never overlap: a spot this close to another is skipped.
const MIN_SEPARATION_METRES := 1.2
const RETRY_SECONDS := 0.5
## Without a feet node the floor is this far below the camera (FpsController head).
const EYE_HEIGHT := 1.6
const FLOOR_SNAP_METRES := 0.6
const WORLD_MASK := 1 | (1 << 1)
## Height of the ghost's chest, where the gaze is measured.
const AIM_HEIGHT := 1.15


class Apparition:
	var root: Node3D        # placed and turned in the world
	var model: Node3D       # the fog shadow, bobbed inside the root
	var materials: Array[StandardMaterial3D] = []
	var base_alpha := PackedFloat32Array()
	var shown := false
	var leaving := false
	var opacity := 0.0      # 0-1 progress of the fade
	var fade_seconds := 1.0
	var life := 0.0
	var phase := 0.0


var _camera: Camera3D
var _feet: Node3D
var _rng := RandomNumberGenerator.new()
var _active := false
var _reduce_motion := false
var _figures: Array[Apparition] = []
var _spawn_timer := 0.0
var _time := 0.0


func _init() -> void:
	name = "PsychosisHallucinations"
	_rng.randomize()
	for i in MAX_FIGURES:
		_figures.append(_build(i))


func _process(delta: float) -> void:
	step(delta)


# --- Public API -------------------------------------------------------------------

## The player camera, and optionally the node at the player's feet (its y is the
## floor; without it the floor is EYE_HEIGHT below the camera). A CollisionObject3D
## feet node is left out of the wall checks.
func set_camera(camera: Camera3D, feet: Node3D = null) -> void:
	_camera = camera
	_feet = feet


## Tests inject a seeded generator so the spawns repeat.
func set_random(rng: RandomNumberGenerator) -> void:
	_rng = rng


## Idempotent: a repeated true keeps the figures where they are. False stops the
## spawns and fades the figures out.
func set_active(active: bool) -> void:
	if active == _active:
		return
	_active = active
	if active:
		_spawn_timer = _rng.randf_range(FIRST_DELAY_SECONDS.x, FIRST_DELAY_SECONDS.y)
		return
	for figure in _figures:
		if figure.shown and not figure.leaving:
			_leave(figure, FADE_OUT_SECONDS)


func is_active() -> bool:
	return _active


## One still figure at a time, spawning less often: no bobbing, drifting or turning.
## The fades stay, since popping in would be harsher than fading.
func set_reduce_motion(reduced: bool) -> void:
	_reduce_motion = reduced
	if not reduced:
		return
	var kept := 0
	for figure in _figures:
		if figure.shown and not figure.leaving:
			kept += 1
			if kept > REDUCED_MAX_FIGURES:
				_leave(figure, FADE_OUT_SECONDS)


## Advances the spawns, the fades and the motion. [method _process] calls it; tests
## call it directly to skip real seconds.
func step(delta: float) -> void:
	_time += delta
	var can_see := is_inside_tree() and is_instance_valid(_camera) and _camera.is_inside_tree()
	if _active and can_see:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = _try_spawn()
	for figure in _figures:
		if figure.shown:
			_update(figure, delta, can_see)


## The ghosts in the world now (tests): global position, chest point, the direction
## its eyes look, opacity (0-1 of the fade) and whether it is already fading out.
func get_apparitions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for figure in _figures:
		if figure.shown:
			result.append({
				"position": figure.root.global_position,
				"aim": figure.root.global_position + Vector3.UP * AIM_HEIGHT,
				"front": figure.root.global_basis.z.normalized(),
				"opacity": figure.opacity,
				"leaving": figure.leaving,
			})
	return result


# --- Spawning ---------------------------------------------------------------------

func _try_spawn() -> float:
	var interval := _rng.randf_range(SPAWN_INTERVAL_SECONDS.x, SPAWN_INTERVAL_SECONDS.y)
	if _reduce_motion:
		interval *= REDUCED_SPAWN_FACTOR
	var limit := REDUCED_MAX_FIGURES if _reduce_motion else MAX_FIGURES
	var idle: Array[Apparition] = []
	var shown := 0
	for figure in _figures:
		if figure.shown:
			shown += 1
		else:
			idle.append(figure)
	if shown >= limit or idle.is_empty():
		return interval
	var figure := idle[_rng.randi_range(0, idle.size() - 1)]
	var spot: Variant = _pick_spot()
	if spot == null:
		return RETRY_SECONDS
	figure.root.global_position = spot
	figure.life = _rng.randf_range(LIFETIME_SECONDS.x, LIFETIME_SECONDS.y)
	figure.phase = _rng.randf() * TAU
	figure.opacity = 0.0
	figure.leaving = false
	figure.shown = true
	figure.model.position = Vector3.ZERO
	figure.root.visible = true
	_face_camera(figure)
	_apply_opacity(figure)
	return interval


## A floor point at the left or right edge of the view or behind the player, pulled in
## front of any wall between it and the camera. Null when the wall is too close or
## another ghost already stands there.
func _pick_spot() -> Variant:
	var eye := _camera.global_position
	var yaw: float
	var distance: float
	if _rng.randf() < BEHIND_CHANCE:
		yaw = PI + _rng.randf_range(-1.0, 1.0) * deg_to_rad(BEHIND_SPREAD_DEGREES)
		distance = _rng.randf_range(BEHIND_DISTANCE_METRES.x, BEHIND_DISTANCE_METRES.y)
	else:
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		yaw = side * _rng.randf_range(EDGE_FRACTION.x, EDGE_FRACTION.y) * _half_view_width()
		distance = _rng.randf_range(DISTANCE_METRES.x, DISTANCE_METRES.y)
	var direction := _flat_forward().rotated(Vector3.UP, yaw)
	var floor_y := _floor_height()
	var feet := Vector3(eye.x, floor_y, eye.z)
	var space := get_world_3d().direct_space_state
	var wall := _ray(space, eye, feet + Vector3.UP + direction * distance)
	if not wall.is_empty():
		var hit: Vector3 = wall.position
		distance = Vector2(hit.x - eye.x, hit.z - eye.z).length() - WALL_GAP_METRES
		if distance < MIN_DISTANCE_METRES:
			return null
	var spot := feet + direction * distance
	for other in _figures:
		if other.shown and Vector2(other.root.global_position.x - spot.x, other.root.global_position.z - spot.z).length() < MIN_SEPARATION_METRES:
			return null
	var ground := _ray(space, spot + Vector3.UP * FLOOR_SNAP_METRES, spot + Vector3.DOWN * FLOOR_SNAP_METRES)
	if not ground.is_empty():
		spot.y = (ground.position as Vector3).y
	return spot


## Camera forward on the floor plane. Looking straight down or up, the camera's up
## axis gives the heading instead.
func _flat_forward() -> Vector3:
	var basis := _camera.global_basis
	var forward := -basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = basis.y * signf(basis.z.y)
		forward.y = 0.0
	return forward.normalized()


## Half the horizontal field of view in radians. Camera3D.fov is vertical unless
## keep_aspect is KEEP_WIDTH.
func _half_view_width() -> float:
	var half := deg_to_rad(_camera.fov) * 0.5
	if _camera.keep_aspect == Camera3D.KEEP_WIDTH:
		return half
	var size := _camera.get_viewport().get_visible_rect().size
	var aspect := size.aspect() if size.y > 0.0 else 16.0 / 9.0
	return atan(tan(half) * aspect)


func _floor_height() -> float:
	if is_instance_valid(_feet):
		return _feet.global_position.y
	return _camera.global_position.y - EYE_HEIGHT


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	query.collide_with_areas = false
	if _feet is CollisionObject3D:
		query.exclude = [(_feet as CollisionObject3D).get_rid()]
	return space.intersect_ray(query)


# --- Per frame --------------------------------------------------------------------

func _update(figure: Apparition, delta: float, can_see: bool) -> void:
	if not can_see and not figure.leaving:
		_leave(figure, FADE_OUT_SECONDS)
	if not figure.leaving:
		figure.life -= delta
		if _is_looked_at(figure) or _is_too_close(figure):
			_leave(figure, GAZE_FADE_SECONDS)
		elif figure.life <= 0.0:
			_leave(figure, FADE_OUT_SECONDS)
	if figure.leaving:
		figure.opacity = move_toward(figure.opacity, 0.0, delta / figure.fade_seconds)
		if figure.opacity <= 0.0:
			figure.shown = false
			figure.root.visible = false
			return
	else:
		figure.opacity = move_toward(figure.opacity, 1.0, delta / FADE_IN_SECONDS)
	if can_see:
		_animate(figure, delta)
	_apply_opacity(figure)


func _is_looked_at(figure: Apparition) -> bool:
	var aim := figure.root.global_position + Vector3.UP * AIM_HEIGHT
	var to_aim := aim - _camera.global_position
	if to_aim.is_zero_approx():
		return true
	return rad_to_deg((-_camera.global_basis.z).angle_to(to_aim)) < GAZE_ANGLE_DEGREES


func _is_too_close(figure: Apparition) -> bool:
	var offset := figure.root.global_position - _camera.global_position
	return Vector2(offset.x, offset.z).length() < NEAR_VANISH_METRES


func _leave(figure: Apparition, seconds: float) -> void:
	figure.leaving = true
	figure.fade_seconds = seconds


## The ghosts hover like in the fog, creep slowly toward the player (until they come
## too close and vanish) and keep staring.
func _animate(figure: Apparition, delta: float) -> void:
	if _reduce_motion:
		figure.model.position = Vector3.ZERO
		return
	figure.model.position = Vector3(0.0, sin((_time + figure.phase) * 1.4) * 0.06, 0.0)
	var eye := _camera.global_position
	var at := figure.root.global_position
	var to_eye := Vector3(eye.x - at.x, 0.0, eye.z - at.z)
	if not to_eye.is_zero_approx():
		figure.root.global_position = at + to_eye.normalized() * DRIFT_SPEED * delta
	_face_camera(figure)


## Turns the ghost's eyes (its +Z side) to the camera.
func _face_camera(figure: Apparition) -> void:
	var eye := _camera.global_position
	var at := figure.root.global_position
	var target := Vector3(eye.x, at.y, eye.z)
	if target.distance_squared_to(at) > 0.0001:
		figure.root.look_at(target, Vector3.UP, true)


func _apply_opacity(figure: Apparition) -> void:
	var alpha := smoothstep(0.0, 1.0, figure.opacity) * MAX_OPACITY
	for i in figure.materials.size():
		figure.materials[i].albedo_color.a = figure.base_alpha[i] * alpha


# --- Build ------------------------------------------------------------------------

func _build(index: int) -> Apparition:
	var figure := Apparition.new()
	figure.model = FogFigures.shadow()
	figure.root = Node3D.new()
	figure.root.name = "Ghost%d" % index
	figure.root.visible = false
	figure.root.add_child(figure.model)
	add_child(figure.root)
	# Every mesh fades through its own material; a hallucination casts no shadow.
	for mesh: MeshInstance3D in figure.model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := mesh.material_override as StandardMaterial3D
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		figure.materials.append(material)
		figure.base_alpha.append(material.albedo_color.a)
	return figure
