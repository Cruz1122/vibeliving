class_name FpsController
extends CharacterBody3D
## Minimal first-person controller (ADR-0003, docs/contracts/world_interaction.md).
##
## Reads the R1-02 InputMap actions, resolves WorldInteractable targets with its ray, and
## reports focus changes and interaction intents through signals. R1 wires those signals
## to R4/R2 in the composition root. Regular scene node, never an autoload.

const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")

signal interactable_focused(interactable_id: StringName, interaction_kind: StringName, prompt_text: String)
signal interactable_unfocused(interactable_id: StringName)
signal interaction_triggered(interactable_id: StringName, interaction_kind: StringName, target: Node)
signal hold_started(interactable_id: StringName)
signal hold_progress(interactable_id: StringName, progress: float)
signal hold_completed(interactable_id: StringName, interaction_kind: StringName, target: Node)
signal hold_cancelled(interactable_id: StringName)
signal walked(distance: float)
## The view rotated by [param amount] (radians, yaw + pitch). Used by the mission chain.
signal looked(amount: Vector2)
## The player started a jump from the ground.
signal jumped

const DEFAULT_MOVE_SPEED: float = 4.5
const DEFAULT_MOUSE_SENSITIVITY: float = 0.001
const DEFAULT_KEYBOARD_LOOK_SPEED: float = 2.0
## Pad look scale ("Sensibilidad del mando"). The stick curve is strength^2, so a full
## tilt keeps its speed and a partial tilt gives fine aim.
const DEFAULT_PAD_SENSITIVITY: float = 1.0
const MIN_PAD_SENSITIVITY: float = 0.25
const MAX_PAD_SENSITIVITY: float = 3.0
const PAD_LOOK_CURVE_EXPONENT: float = 2.0
const DEFAULT_MAX_PITCH_DEGREES: float = 85.0
const MIN_PITCH_LIMIT_DEGREES: float = 0.0
const MAX_PITCH_LIMIT_DEGREES: float = 89.0
const DEFAULT_INTERACTION_DISTANCE: float = 2.5
## Extended reach for targets that opt in via [constant INTERACTION_MAX_DISTANCE_META] (e.g. meeting tables).
const MEETING_INTERACTION_DISTANCE: float = 8.0
## Optional metadata float on a WorldInteractable that extends ray reach beyond interaction_distance.
const INTERACTION_MAX_DISTANCE_META: StringName = &"interaction_max_distance"
## Maximum number of temporary-exception re-casts per focus update.
const MAX_INTERACTION_RECASTS: int = 3
## Colliders remembered by [method _interactable_for] before the cache starts over.
const MAX_COLLIDER_CACHE: int = 16
const DEFAULT_INPUT_ENABLED: bool = true
## Horizontal degrees: the player camera keeps the width (see the options slider).
const DEFAULT_FOV: float = 90.0
const MIN_FOV: float = 1.0
const MAX_FOV: float = 179.0
## Sprint widens the configured FOV by this factor while the run key is held.
const RUN_FOV_MULTIPLIER: float = 1.10
const RUN_FOV_RESPONSE: float = 9.0
const FOV_SNAP_EPSILON: float = 0.0005
## A jump pressed this long after leaving the floor, or before landing, still counts.
const COYOTE_SECONDS: float = 0.1
const JUMP_BUFFER_SECONDS: float = 0.1
## Horizontal speed change per second in the air (m/s^2): a jump bends, it does not turn.
const AIR_ACCELERATION: float = 12.0
const STEP_HEIGHT := 0.30
const STEP_EDGE_INSET := 0.02
const STEP_CAMERA_MIN_DROP := 0.06
const STEP_CAMERA_RESPONSE := 18.0
const STAND_FRONT_OFFSET: float = 0.65
const STAND_PROBE_LIFT: float = 0.05
const STAND_WALL_RAY_HEIGHT: float = 1.4

const ACTION_MOVE_LEFT: StringName = &"move_left"
const ACTION_MOVE_RIGHT: StringName = &"move_right"
const ACTION_MOVE_FORWARD: StringName = &"move_forward"
const ACTION_MOVE_BACKWARD: StringName = &"move_backward"
const ACTION_LOOK_LEFT: StringName = &"look_left"
const ACTION_LOOK_RIGHT: StringName = &"look_right"
const ACTION_LOOK_UP: StringName = &"look_up"
const ACTION_LOOK_DOWN: StringName = &"look_down"
const ACTION_INTERACT: StringName = &"interact"
const ACTION_PAUSE: StringName = &"pause"

const EMPTY_INTERACTABLE_ID: StringName = &""
const ZERO_AXIS_SPEED: float = 0.0
const FORWARD_RAY_DIRECTION: Vector3 = Vector3.FORWARD

# PROVISIONAL feel values (contract defaults where defined); pending R5 approval in docs/design/.
## PROVISIONAL horizontal walking speed (m/s).
@export var move_speed: float = DEFAULT_MOVE_SPEED
@export var run_speed: float = 7.0
## PROVISIONAL vertical jump impulse (m/s): with 9.8 m/s^2 gravity the apex is about 0.7 m.
@export var jump_speed: float = 3.7
## PROVISIONAL mouse look sensitivity (rad/px).
@export var mouse_sensitivity: float = DEFAULT_MOUSE_SENSITIVITY
## PROVISIONAL look speed for the secondary look_* key actions (rad/s).
@export var key_look_speed: float = DEFAULT_KEYBOARD_LOOK_SPEED
## PROVISIONAL pitch limit above/below the horizon (degrees).
@export_range(MIN_PITCH_LIMIT_DEGREES, MAX_PITCH_LIMIT_DEGREES) var max_pitch_degrees: float = DEFAULT_MAX_PITCH_DEGREES
## Inverts vertical mouse look (options: Controles > Invertir eje Y).
@export var invert_look_y: bool = false
## PROVISIONAL interaction reach along the camera forward axis (m).
@export var interaction_distance: float = DEFAULT_INTERACTION_DISTANCE:
	set(value):
		if is_equal_approx(interaction_distance, value):
			return
		interaction_distance = value
		if _interaction_ray:
			_interaction_ray.target_position = FORWARD_RAY_DIRECTION * value
## Movement, look, and interaction processing. At runtime prefer set_input_enabled().
@export var input_enabled: bool = DEFAULT_INPUT_ENABLED:
	set(value):
		input_enabled = value
		if is_node_ready():
			_apply_input_enabled()

var _focused: WorldInteractable = null
var _focused_id: StringName = EMPTY_INTERACTABLE_ID
var _focused_prompt: String = ""
var _focused_price: int = 0
var _has_focus: bool = false
## Configured FOV coming from the options; the run multiplier is applied on top.
var _base_fov: float = 0.0
var _run_fov_active := false
var _fov_initialized := false
var _step_supported := false
var _seated := false
var _seat_swivel: Node3D
var _seat_furniture: Node3D
var _ignored_interaction_rids: Dictionary[int, RID] = {}
var _sleeping := false
var _seated_eye := 1.15
var _stand_pose := Transform3D.IDENTITY
var _exit_anchor := Transform3D.IDENTITY
var _lie_tween: Tween
var _look_turn: Tween
var _pad_sensitivity: float = DEFAULT_PAD_SENSITIVITY
## "Alternar en vez de mantener": run and the interact hold start on one press and end on the next.
var _hold_toggle := false
var _run_latched := false
## Start and end of the last physics tick. The view is drawn between them so a 144 Hz
## display does not step at the 60 Hz physics rate (T-321). The player chain opts out of
## the engine interpolation: it would delay the mouse yaw by a tick.
var _tick_from := Vector3.ZERO
var _tick_to := Vector3.ZERO
## Offset currently added to the head's local position by the smoothing.
var _view_offset := Vector3.ZERO
## Reused every step probe instead of allocating a KinematicCollision3D per tick.
var _step_contact := KinematicCollision3D.new()
var _step_up_probes := 0
## collider instance id -> [child count, WorldInteractable or null, found]; see _interactable_for().
var _collider_cache: Dictionary[int, Array] = {}
var _collider_scans := 0
var _coyote_left := 0.0
var _jump_buffer_left := 0.0
## Horizontal speed chosen on the last supported tick; the air keeps it (walk or run).
var _air_speed: float = DEFAULT_MOVE_SPEED
var _holding := false
var _hold_target: WorldInteractable = null
var _hold_elapsed := 0.0
var _hold_duration := 0.0

@onready var _head: Node3D = $Head
@onready var _head_height: float = _head.position.y
@onready var _body_shape: CollisionShape3D = $CollisionShape3D
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay


func _ready() -> void:
	collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.CHARACTERS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tick_from = global_position
	_tick_to = global_position
	add_to_group(WorldInteractable.PLAYER_GROUP)
	_interaction_ray.add_exception(self)
	_interaction_ray.collide_with_areas = true
	_interaction_ray.collide_with_bodies = true
	_interaction_ray.target_position = FORWARD_RAY_DIRECTION * interaction_distance
	if _base_fov <= 0.0:
		_base_fov = _camera.fov
	_camera.fov = _target_field_of_view()
	_fov_initialized = true
	floor_snap_length = STEP_HEIGHT
	_apply_input_enabled()


func ignore_interaction(body: CollisionObject3D, ignored: bool) -> void:
	if not is_instance_valid(body) or _interaction_ray == null:
		return
	var id := body.get_instance_id()
	if ignored:
		_ignored_interaction_rids[id] = body.get_rid()
		_interaction_ray.add_exception(body)
	else:
		_ignored_interaction_rids.erase(id)
		_interaction_ray.remove_exception(body)


func clear_interaction_exceptions() -> void:
	if _interaction_ray != null:
		for id: int in _ignored_interaction_rids.keys():
			var obj := instance_from_id(id)
			if is_instance_valid(obj) and obj is CollisionObject3D:
				_interaction_ray.remove_exception(obj as CollisionObject3D)
			else:
				var rid: RID = _ignored_interaction_rids[id]
				if rid.is_valid():
					_interaction_ray.remove_exception_rid(rid)
	_ignored_interaction_rids.clear()


func get_interaction_exception_count() -> int:
	return _ignored_interaction_rids.size()


func _exit_tree() -> void:
	# Do not leak mouse capture once the 3D branch is unloaded.
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Called by R1 when R4 modal UI opens (false) or closes (true).
func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled


## Points the view at [param world_point], Fallout-style, ignoring look input.
## Yaw stays on the body and pitch on the head, same split as mouse look.
func look_at_world(world_point: Vector3) -> void:
	_release_look_turn()
	var to := world_point - _camera.global_position
	if to.length_squared() < 0.0004:
		return
	_apply_look(_angles_for(to))


## Same aim as [method look_at_world], eased over [param seconds] so the view
## turns to the NPC instead of snapping there.
func turn_to_world(world_point: Vector3, seconds := 0.55) -> void:
	_release_look_turn()
	var to := world_point - _camera.global_position
	if to.length_squared() < 0.0004:
		return
	var target := _angles_for(to)
	if seconds <= 0.0 or not is_inside_tree():
		_apply_look(target)
		return
	# Aim at the nearest equivalent yaw so the head never spins the long way round.
	var delta_yaw := angle_difference(rotation.y, target.x)
	var yaw := rotation.y + delta_yaw
	_look_turn = create_tween().set_parallel(true) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_look_turn.tween_property(self, ^"rotation:y", yaw, seconds)
	_look_turn.tween_property(_head, ^"rotation:x", target.y, seconds)
	if _seated and not _sleeping and is_instance_valid(_seat_swivel):
		_look_turn.tween_property(_seat_swivel, ^"rotation:y", _seat_swivel.rotation.y + delta_yaw, seconds)


## Yaw (x) and clamped pitch (y) that face the point at [param to].
func _angles_for(to: Vector3) -> Vector2:
	var euler := Basis.looking_at(to, Vector3.UP).get_euler(EULER_ORDER_YXZ)
	var limit := deg_to_rad(max_pitch_degrees)
	return Vector2(euler.y, clampf(euler.x, -limit, limit))


func _apply_look(angles: Vector2) -> void:
	var delta_yaw := angle_difference(rotation.y, angles.x)
	rotation.y = angles.x
	if _seated and not _sleeping and is_instance_valid(_seat_swivel):
		_seat_swivel.rotate_y(delta_yaw)
	_head.rotation.x = angles.y


func _release_look_turn() -> void:
	if _look_turn != null and _look_turn.is_valid():
		_look_turn.kill()
	_look_turn = null


func is_running() -> bool:
	if not _is_supported() or not _wants_to_run():
		return false
	var motion := get_real_velocity()
	return Vector2(motion.x, motion.z).length() > move_speed * 0.5


func _wants_to_run() -> bool:
	if not input_enabled:
		return false
	var asked := _run_latched if _hold_toggle else Input.is_action_pressed(&"run")
	return asked and Input.get_axis(ACTION_MOVE_FORWARD, ACTION_MOVE_BACKWARD) <= 0.0


## Scales the right-stick look speed (multiplier, clamped to the options range).
func set_pad_sensitivity(value: float) -> void:
	_pad_sensitivity = clampf(value, MIN_PAD_SENSITIVITY, MAX_PAD_SENSITIVITY)


func get_pad_sensitivity() -> float:
	return _pad_sensitivity


## Switches run and the interact hold between "keep pressed" and "press to start, press to end".
func set_hold_toggle(enabled: bool) -> void:
	_hold_toggle = enabled
	_run_latched = false


func is_hold_toggle() -> bool:
	return _hold_toggle


func reset_pose(spawn: Transform3D) -> void:
	_seated = false
	_seat_furniture = null
	_seat_swivel = null
	_sleeping = false
	if _lie_tween != null and _lie_tween.is_valid():
		_lie_tween.kill()
	_lie_tween = null
	_release_look_turn()
	_body_shape.disabled = false
	_stand_pose = spawn
	_exit_anchor = spawn
	global_transform = spawn
	reset_physics_interpolation()
	snap_view_smoothing()
	velocity = Vector3.ZERO
	_step_supported = false
	_head.position.y = _head_height
	_head.rotation.x = 0.0
	_clear_focus()


## Places the body on a seat pose made by the world (floor point plus facing)
## and lowers the eye to [param eye_height]. Movement is frozen until
## [method stand_up]; mouse look keeps working.
func sit_at(seat_pose: Transform3D, eye_height := 1.15, swivel: Node3D = null, furniture: Node3D = null) -> void:
	if _seated:
		return
	_stand_pose = global_transform
	_exit_anchor = seat_pose
	_seated = true
	_seat_swivel = swivel
	_seat_furniture = furniture
	_seated_eye = clampf(eye_height, 0.8, 1.6)
	velocity = Vector3.ZERO
	var yaw := seat_pose.basis.get_euler().y
	if is_instance_valid(_seat_swivel):
		yaw += _seat_swivel.rotation.y
	global_transform = Transform3D(Basis(Vector3.UP, yaw), seat_pose.origin)
	reset_physics_interpolation()
	snap_view_smoothing()
	_head.rotation.x = 0.0
	_clear_focus()


func stand_up() -> void:
	if _sleeping:
		wake_up()
		return
	if not _seated:
		return
	var seat_target: Node = _seat_furniture if is_instance_valid(_seat_furniture) else self
	_seated = false
	_seat_swivel = null
	_seat_furniture = null
	_body_shape.disabled = false
	global_transform = _resolve_stand_pose()
	reset_physics_interpolation()
	snap_view_smoothing()
	velocity = Vector3.ZERO
	_head.position.y = _head_height
	_head.rotation.x = 0.0
	_clear_focus()
	interaction_triggered.emit(&"stand", &"stand", seat_target)


## Puts the eye at the seated (or standing) height at once, without the usual ease: for
## a view that must start already in place, like the game's first frame after the intro.
func settle_view() -> void:
	_head.position.y = _seated_eye if _seated else _head_height
	snap_view_smoothing()


func is_seated() -> bool:
	return _seated


func is_sitting_on(furniture: Node3D) -> bool:
	return _seated and not _sleeping and _seat_furniture == furniture


func get_seated_furniture() -> Node3D:
	return _seat_furniture if _seated and not _sleeping else null


## Lays the body on the bed pose and lowers the eye to [param eye_height].
## Movement is frozen until [method wake_up]; mouse look stops too.
func lie_on_bed(pose: Transform3D, eye_height := 0.16) -> void:
	if _sleeping:
		return
	if not _seated:
		_stand_pose = global_transform
	_exit_anchor = Transform3D(pose.basis, Vector3(pose.origin.x, _stand_pose.origin.y, pose.origin.z))
	_seat_swivel = null
	_seat_furniture = null
	_seated = true
	_sleeping = true
	velocity = Vector3.ZERO
	snap_view_smoothing()
	_clear_focus()
	_body_shape.disabled = true
	if _lie_tween != null and _lie_tween.is_valid():
		_lie_tween.kill()
	var yaw := global_rotation.y + angle_difference(global_rotation.y, pose.basis.get_euler().y)
	_lie_tween = create_tween().set_parallel(true)
	_lie_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_lie_tween.tween_property(self, ^"global_position", pose.origin, 0.55)
	_lie_tween.tween_property(self, ^"global_rotation:y", yaw, 0.55)
	# Lying on the back: the view turns up to the ceiling instead of face-planting
	# into the quilt, so the transition reads as getting into bed.
	_lie_tween.tween_property(_head, ^"position:y", eye_height, 0.55)
	_lie_tween.tween_property(_head, ^"rotation:x", deg_to_rad(75), 0.55).set_ease(Tween.EASE_OUT)


func wake_up() -> void:
	if not _sleeping and not _seated:
		return
	if _lie_tween != null and _lie_tween.is_valid():
		_lie_tween.kill()
	_lie_tween = null
	_sleeping = false
	_seated = false
	_seat_swivel = null
	_seat_furniture = null
	_body_shape.disabled = false
	global_transform = _resolve_stand_pose()
	reset_physics_interpolation()
	snap_view_smoothing()
	velocity = Vector3.ZERO
	_head.position.y = _head_height
	_head.rotation.x = 0.0
	_clear_focus()


func _resolve_stand_pose() -> Transform3D:
	var facing := Basis(Vector3.UP, _exit_anchor.basis.get_euler().y)
	var forward := -facing.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var right := facing.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
	var anchor_origin := Vector3(_exit_anchor.origin.x, _stand_pose.origin.y, _exit_anchor.origin.z)
	var candidates: Array[Transform3D] = [
		Transform3D(facing, anchor_origin + forward * STAND_FRONT_OFFSET),
		Transform3D(facing, anchor_origin + forward * 0.95),
		Transform3D(facing, anchor_origin + forward * 1.25),
		Transform3D(facing, anchor_origin + right * 0.85),
		Transform3D(facing, anchor_origin - right * 0.85),
		Transform3D(facing, anchor_origin + right * 1.15),
		Transform3D(facing, anchor_origin - right * 1.15),
		Transform3D(facing, anchor_origin - forward * 0.85),
		Transform3D(facing, anchor_origin + (forward + right).normalized() * 0.95),
		Transform3D(facing, anchor_origin + (forward - right).normalized() * 0.95),
		Transform3D(facing, anchor_origin + (-forward + right).normalized() * 0.95),
		Transform3D(facing, anchor_origin + (-forward - right).normalized() * 0.95),
		_stand_pose,
		Transform3D(facing, anchor_origin + forward * 1.65),
		Transform3D(facing, anchor_origin + right * 1.55),
		Transform3D(facing, anchor_origin - right * 1.55),
		Transform3D(facing, anchor_origin - forward * 1.35),
	]
	if not is_inside_tree():
		return candidates[0]
	for candidate in candidates:
		if _is_stand_pose_clear(candidate, anchor_origin):
			return candidate
	var collision := KinematicCollision3D.new()
	var probe := _stand_pose.translated(Vector3.UP * STAND_PROBE_LIFT)
	if test_move(probe, Vector3.ZERO, collision, safe_margin, true):
		var push := collision.get_normal()
		push.y = 0.0
		if push.length_squared() > 0.0001:
			return Transform3D(_stand_pose.basis, _stand_pose.origin + push.normalized() * (collision.get_depth() + 0.1))
	return _stand_pose


func _is_stand_pose_clear(pose: Transform3D, anchor_origin: Vector3) -> bool:
	var probe := pose.translated(Vector3.UP * STAND_PROBE_LIFT)
	if test_move(probe, Vector3.ZERO, null, safe_margin, true):
		return false
	var world := get_world_3d()
	if world != null and anchor_origin.distance_squared_to(pose.origin) > 0.0004:
		var from := anchor_origin + Vector3.UP * STAND_WALL_RAY_HEIGHT
		var to := pose.origin + Vector3.UP * STAND_WALL_RAY_HEIGHT
		var query := PhysicsRayQueryParameters3D.create(from, to, collision_mask, [get_rid()])
		if not world.direct_space_state.intersect_ray(query).is_empty():
			return false
	return true


func is_lying() -> bool:
	return _sleeping and _seated


## Current head pitch in radians; negative looks down.
func get_head_pitch() -> float:
	return _head.rotation.x


## Legacy sleep toggle. Waking from a lie delegates to [method wake_up].
func set_sleeping(active: bool) -> void:
	if not active:
		if _sleeping:
			wake_up()
		return
	if _sleeping:
		return
	_stand_pose = global_transform
	_exit_anchor = global_transform
	_sleeping = true
	velocity = Vector3.ZERO
	_clear_focus()


func is_sleeping() -> bool:
	return _sleeping


func set_field_of_view(degrees: float) -> void:
	_base_fov = clampf(degrees, MIN_FOV, MAX_FOV)
	# Options changes happen while the world is paused, so the new base applies
	# at once; a change mid-run keeps the smooth multiplier approach.
	if not _run_fov_active and is_instance_valid(_camera):
		_camera.fov = _target_field_of_view()
		_fov_initialized = true


## Configured FOV without the run multiplier (options value).
func get_configured_field_of_view() -> float:
	return _base_fov


## Effective camera FOV, including the run multiplier and the camera limits.
func get_field_of_view() -> float:
	return _camera.fov if is_instance_valid(_camera) else _base_fov


## Session-driven run state. Kept separate from `is_running()` so the FOV and
## the viewmodel share the exact same decision, and so tests can drive it.
func set_run_fov_active(active: bool) -> void:
	_run_fov_active = active


func is_run_fov_active() -> bool:
	return _run_fov_active


func _target_field_of_view() -> float:
	var base_fov := _base_fov if _base_fov > 0.0 else DEFAULT_FOV
	var multiplier := RUN_FOV_MULTIPLIER if _run_fov_active else 1.0
	return clampf(base_fov * multiplier, MIN_FOV, MAX_FOV)


func _update_fov(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	if not _fov_initialized:
		_camera.fov = _target_field_of_view()
		_fov_initialized = true
		return
	var target := _target_field_of_view()
	var next := lerpf(_camera.fov, target, 1.0 - exp(-RUN_FOV_RESPONSE * maxf(delta, 0.0)))
	if absf(next - target) <= FOV_SNAP_EPSILON:
		next = target
	_camera.fov = next


func _process(delta: float) -> void:
	_clear_view_offset()
	_update_fov(delta)
	_apply_pad_look(delta)
	if not is_lying():
		var target_height := _seated_eye if _seated else _head_height
		_head.position.y = lerpf(_head.position.y, target_height, 1.0 - exp(-STEP_CAMERA_RESPONSE * delta))
	if _holding:
		_advance_hold(delta)
	_apply_view_smoothing(Engine.get_physics_interpolation_fraction())


## Draws the head where the body is between the last two physics ticks. Only the
## position is delayed: yaw and pitch stay on the live nodes, so look has no extra latency.
func _apply_view_smoothing(fraction: float) -> void:
	_clear_view_offset()
	if _seated or _sleeping:
		snap_view_smoothing()
		return
	if global_position.distance_squared_to(_tick_to) > 0.00000001:
		# The body moved outside a physics tick (session teleport, tween): nothing to blend.
		_tick_from = global_position
		_tick_to = global_position
	var smooth := _tick_from.lerp(_tick_to, clampf(fraction, 0.0, 1.0))
	_view_offset = global_transform.basis.inverse() * (smooth - global_position)
	_head.position += _view_offset


func _clear_view_offset() -> void:
	if _view_offset != Vector3.ZERO:
		_head.position -= _view_offset
		_view_offset = Vector3.ZERO


## Forgets the previous tick and the offset it added to the head, so the next frame starts
## at the body. Call it before placing the camera by hand (a teleport, a screen close-up).
func snap_view_smoothing() -> void:
	_clear_view_offset()
	_tick_from = global_position
	_tick_to = global_position


## Ends the tick record. A stair step is already eased by the step camera, so its height
## change is not interpolated a second time.
func _note_step_tick(stepped: bool) -> void:
	if stepped:
		_tick_from.y = _tick_to.y


## Inverts (or restores) the vertical look direction without changing the limits.
func set_invert_look_y(enabled: bool) -> void:
	invert_look_y = enabled


## Activates the focused WorldInteractable, as pressing `interact` does.
## Returns true when the target accepted the request and interaction_triggered was emitted.
func try_interact() -> bool:
	if not input_enabled or not _has_focus or not is_instance_valid(_focused):
		return false
	var target := _focused
	var id := target.interactable_id
	var kind := target.interaction_kind
	if not target.request_interaction(self):
		return false
	interaction_triggered.emit(id, kind, target)
	return true


func has_interaction_focus() -> bool:
	return is_instance_valid(_focused) and _focused.can_interact()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if _sleeping:
		# Lying on a bed: no look and no interaction until the session wakes up.
		return
	if event.is_action_pressed(ACTION_PAUSE):
		# No pause menu yet (R4); only release the cursor. Left unhandled for future consumers.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if captured:
			_rotate_view((event as InputEventMouseMotion).screen_relative * mouse_sensitivity)
		return
	if not captured and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		# Click to re-capture; consumed so the same click does not also trigger `interact`.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if _hold_toggle and event.is_action_pressed(&"run") and not _seated:
		_run_latched = not _run_latched
		return
	if event.is_action_pressed(ACTION_INTERACT):
		var seconds := _focused_hold_seconds()
		if _hold_toggle and _holding:
			# Second press of the toggle: same as letting go of the key.
			_release_hold()
		elif seconds > 0.0:
			_begin_hold(seconds)
		else:
			try_interact()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released(ACTION_INTERACT) and _holding and not _hold_toggle:
		_release_hold()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_clear_view_offset()
	_tick_from = global_position
	if _seated:
		velocity = Vector3.ZERO
		_tick_to = global_position
		_coyote_left = 0.0
		_jump_buffer_left = 0.0
		_update_focus()
		return
	var was_supported := _is_supported()
	if not was_supported:
		velocity += get_gravity() * delta
	var move_input := Vector2.ZERO
	var jump_pressed := false
	if input_enabled:
		move_input = Input.get_vector(
			ACTION_MOVE_LEFT,
			ACTION_MOVE_RIGHT,
			ACTION_MOVE_FORWARD,
			ACTION_MOVE_BACKWARD
		)
		jump_pressed = Input.is_action_just_pressed(&"jump")
	var jumping := _consume_jump(delta, was_supported, jump_pressed)
	if jumping:
		velocity.y = jump_speed
		jumped.emit()
	var direction := transform.basis * Vector3(move_input.x, ZERO_AXIS_SPEED, move_input.y)
	var speed := run_speed if _wants_to_run() else move_speed
	if _run_latched and move_input.is_zero_approx():
		# A toggled run ends when the player stops, as letting go of the key would.
		_run_latched = false
	if was_supported:
		_air_speed = speed
	if was_supported and not jumping:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		var air := Vector2(velocity.x, velocity.z).move_toward(
			Vector2(direction.x, direction.z) * _air_speed, AIR_ACCELERATION * delta)
		velocity.x = air.x
		velocity.z = air.y
	var start := global_position
	var grounded := was_supported and velocity.y <= 0.0
	var pre_velocity := velocity
	move_and_slide()
	var stepped_up := false
	if grounded and not move_input.is_zero_approx() and is_on_wall():
		# Only a wall in the way can be a step: undo the slide, lift onto the tread and slide again.
		var slid_position := global_position
		var slid_velocity := velocity
		global_position = start
		velocity = pre_velocity
		stepped_up = _try_step_up(Vector3(pre_velocity.x, 0.0, pre_velocity.z) * delta)
		if stepped_up:
			move_and_slide()
		else:
			global_position = slid_position
			velocity = slid_velocity
	_step_supported = false
	if grounded and not is_on_floor():
		_step_supported = stepped_up or _try_step_down()
		if _step_supported:
			velocity.y = 0.0
	var travel := global_position - start
	var stepped_down := _step_supported and travel.y < -STEP_CAMERA_MIN_DROP
	if grounded and is_on_floor() and travel.y < -STEP_CAMERA_MIN_DROP:
		var floor_normal := get_floor_normal()
		var slope_travel := -(floor_normal.x * travel.x + floor_normal.z * travel.z) / floor_normal.y
		stepped_down = travel.y < slope_travel - STEP_CAMERA_MIN_DROP
	if stepped_up or stepped_down:
		_head.position.y = clampf(_head.position.y - travel.y, _head_height - STEP_HEIGHT, _head_height + STEP_HEIGHT)
	_tick_to = global_position
	_note_step_tick(stepped_up or stepped_down)
	if not move_input.is_zero_approx() and _is_supported():
		walked.emit(Vector2(travel.x, travel.z).length())
	_update_focus()


## Coyote time and jump buffer. [param supported] is whether the player stands on something
## this tick; returns true on the tick a jump starts. A jump spends both timers, so it cannot
## be repeated in the air.
func _consume_jump(delta: float, supported: bool, pressed: bool) -> bool:
	_jump_buffer_left = JUMP_BUFFER_SECONDS if pressed else maxf(_jump_buffer_left - delta, 0.0)
	_coyote_left = COYOTE_SECONDS if supported else maxf(_coyote_left - delta, 0.0)
	if _jump_buffer_left <= 0.0 or _coyote_left <= 0.0:
		return false
	_jump_buffer_left = 0.0
	_coyote_left = 0.0
	return true


func _is_supported() -> bool:
	return is_on_floor() or _step_supported


func _try_step_down() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * safe_margin,
		global_position - Vector3.UP * STEP_HEIGHT,
		collision_mask,
		[get_rid()])
	var surface := get_world_3d().direct_space_state.intersect_ray(query)
	if surface.is_empty() or Vector3(surface.normal).dot(Vector3.UP) < cos(floor_max_angle):
		return false
	# The foot ray finds the next tread. The full body sweep stops at the edge
	# while the rounded capsule still overlaps the previous tread.
	var contact := move_and_collide(Vector3.DOWN * STEP_HEIGHT)
	return contact != null and contact.get_normal().y > 0.0


## Lifts the body onto the tread in front of it. Returns true when it moved.
func _try_step_up(motion: Vector3) -> bool:
	_step_up_probes += 1
	var contact := _step_contact
	if not test_move(global_transform, motion, contact, safe_margin):
		return false
	var floor_dot := cos(floor_max_angle)
	var normal := contact.get_normal()
	if normal.dot(Vector3.UP) >= floor_dot:
		return false
	var edge := contact.get_position() - Vector3(normal.x, 0.0, normal.z).normalized() * STEP_EDGE_INSET
	var probe := Vector3(edge.x, global_position.y + STEP_HEIGHT, edge.z)
	var query := PhysicsRayQueryParameters3D.create(
		probe, probe - Vector3.UP * STEP_HEIGHT, collision_mask, [get_rid()])
	var surface := get_world_3d().direct_space_state.intersect_ray(query)
	if surface.is_empty() or Vector3(surface.normal).dot(Vector3.UP) < floor_dot:
		return false
	var rise := Vector3(surface.position).y - global_position.y
	if rise <= safe_margin:
		return false
	var lift := Vector3.UP * (rise + 2.0 * safe_margin)
	if not test_move(global_transform, lift, null, safe_margin) \
			and not test_move(global_transform.translated(lift), motion, null, safe_margin):
		global_position += lift
		return true
	return false


## Yaw on the body, clamped pitch on the head. `amount` is in radians (x = yaw, y = pitch).
func _rotate_view(amount: Vector2) -> void:
	if amount.is_zero_approx():
		return
	if _look_turn != null and _look_turn.is_valid():
		_release_look_turn()
	rotate_y(-amount.x)
	if _seated and not _sleeping and is_instance_valid(_seat_swivel):
		_seat_swivel.rotate_y(-amount.x)
	var limit := deg_to_rad(max_pitch_degrees)
	var pitch := amount.y if invert_look_y else -amount.y
	_head.rotation.x = clampf(_head.rotation.x + pitch, -limit, limit)
	looked.emit(amount)


## Stick (and look-key) turn, run every rendered frame so it stays smooth above the physics
## rate. Speed is key_look_speed * pad sensitivity * strength^2 * frame delta.
func _apply_pad_look(delta: float) -> void:
	if not input_enabled or _sleeping:
		return
	var look_input := Input.get_vector(
		ACTION_LOOK_LEFT,
		ACTION_LOOK_RIGHT,
		ACTION_LOOK_UP,
		ACTION_LOOK_DOWN
	)
	var strength := look_input.length()
	if strength <= 0.0:
		return
	var shaped := look_input * pow(strength, PAD_LOOK_CURVE_EXPONENT - 1.0)
	_rotate_view(shaped * key_look_speed * _pad_sensitivity * delta)


## Interactable currently under the reticle, or null. Read-only for prompts and
## the mission chain; it does not change focus.
func get_focused_interactable() -> WorldInteractable:
	return _focused if is_instance_valid(_focused) else null


func _update_focus() -> void:
	if _sleeping:
		_clear_focus()
		return
	var target: WorldInteractable = null
	if input_enabled:
		target = _resolve_interaction_target()
		# Seated, the seats around are not targets: Shift stands up, and E stays for
		# what the player looks at from the chair (the PC on the desk).
		if _seated and target != null and target.interactable_id == &"sit":
			target = null
	if _has_focus and is_instance_valid(_focused) and target == _focused:
		# The target can change its prompt while it stays focused (e.g. a door that was
		# just bought), so a changed prompt is announced again without a refocus.
		var current := _focus_prompt(target)
		if current != _focused_prompt or target.prompt_price != _focused_price:
			_focused_prompt = current
			_focused_price = target.prompt_price
			interactable_focused.emit(_focused_id, target.interaction_kind, current)
		return
	_clear_focus()
	if target != null:
		_focused = target
		_focused_id = target.interactable_id
		_has_focus = true
		_focused_prompt = _focus_prompt(target)
		_focused_price = target.prompt_price
		interactable_focused.emit(_focused_id, target.interaction_kind, _focused_prompt)


func _focus_prompt(target: WorldInteractable) -> String:
	if _seated and target.interactable_id == &"sit":
		return "Levantarse"
	return target.get_prompt_text()


func _resolve_interaction_target() -> WorldInteractable:
	if _interaction_ray == null:
		return null
	var probe_distance := maxf(interaction_distance, MEETING_INTERACTION_DISTANCE)
	var extended_probe := probe_distance > interaction_distance
	if extended_probe:
		_interaction_ray.target_position = FORWARD_RAY_DIRECTION * probe_distance
	var temp_exceptions: Array[CollisionObject3D] = []
	var resolved: WorldInteractable = null
	for attempt in MAX_INTERACTION_RECASTS + 1:
		_interaction_ray.force_raycast_update()
		if not _interaction_ray.is_colliding():
			break
		var collider := _interaction_ray.get_collider()
		var candidate := _interactable_for(collider)
		# Seated, the seat itself never hides what is behind it (the PC on the desk).
		if candidate != null and _seated and candidate.interactable_id == &"sit":
			candidate = null
		if candidate != null and candidate.can_interact():
			var hit_distance := _interaction_ray.global_position.distance_to(_interaction_ray.get_collision_point())
			if hit_distance <= _target_interaction_distance(candidate) + 0.001:
				resolved = candidate
				break
		if attempt == MAX_INTERACTION_RECASTS or not (collider is CollisionObject3D):
			break
		var body := collider as CollisionObject3D
		temp_exceptions.append(body)
		_interaction_ray.add_exception(body)
	for body in temp_exceptions:
		if is_instance_valid(body) and not _ignored_interaction_rids.has(body.get_instance_id()):
			_interaction_ray.remove_exception(body)
	if extended_probe:
		_interaction_ray.target_position = FORWARD_RAY_DIRECTION * interaction_distance
	return resolved


## The WorldInteractable of [param collider], scanning its children only the first time the
## collider (or its child count) is seen, so a long look at a big body costs one scan.
func _interactable_for(collider: Object) -> WorldInteractable:
	var node := collider as Node
	if node == null or node is WorldInteractable:
		return WorldInteractable.find_for_collider(collider)
	var id := node.get_instance_id()
	var count := node.get_child_count()
	var cached: Array = _collider_cache.get(id, [])
	# A child removed without being freed and replaced keeps the child count, so a found
	# target must also still hang under this collider.
	if not cached.is_empty() and cached[0] == count \
			and (not cached[2] or (is_instance_valid(cached[1]) and (cached[1] as Node).get_parent() == node)):
		return cached[1]
	_collider_scans += 1
	var found := WorldInteractable.find_for_collider(node)
	if _collider_cache.size() >= MAX_COLLIDER_CACHE:
		_collider_cache.clear()
	_collider_cache[id] = [count, found, found != null]
	return found


func _target_interaction_distance(target: WorldInteractable) -> float:
	var override_reach := float(target.get_meta(INTERACTION_MAX_DISTANCE_META, 0.0))
	return maxf(interaction_distance, override_reach) if override_reach > 0.0 else interaction_distance


## Price of the focused interactable's prompt (0 when none or nothing is focused).
func get_focused_prompt_price() -> int:
	return _focused_price if _has_focus and is_instance_valid(_focused) else 0


func is_holding() -> bool:
	return _holding


func get_hold_progress() -> float:
	if not _holding or _hold_duration <= 0.0:
		return 0.0
	return clampf(_hold_elapsed / _hold_duration, 0.0, 1.0)


func _focused_hold_seconds() -> float:
	if not _has_focus or not is_instance_valid(_focused) or not _focused.can_interact():
		return 0.0
	return float(_focused.get_meta(&"hold_seconds", 0.0))


func _begin_hold(seconds: float) -> void:
	_holding = true
	_hold_target = _focused
	_hold_elapsed = 0.0
	_hold_duration = seconds
	hold_started.emit(_hold_target.interactable_id)


func _release_hold() -> void:
	var target := _hold_target
	_cancel_hold()
	if is_instance_valid(target) and target == _focused and target.can_interact():
		try_interact()


func _advance_hold(delta: float) -> void:
	if not is_instance_valid(_hold_target) or _focused != _hold_target or not _hold_target.can_interact():
		_cancel_hold()
		return
	_hold_elapsed += delta
	var progress := get_hold_progress()
	hold_progress.emit(_hold_target.interactable_id, progress)
	if progress >= 1.0:
		var id := _hold_target.interactable_id
		var kind := _hold_target.interaction_kind
		var target := _hold_target
		_clear_hold()
		hold_completed.emit(id, kind, target)


func _cancel_hold() -> void:
	if not _holding:
		return
	var id := _hold_target.interactable_id if is_instance_valid(_hold_target) else EMPTY_INTERACTABLE_ID
	_clear_hold()
	hold_cancelled.emit(id)


func _clear_hold() -> void:
	_holding = false
	_hold_target = null
	_hold_elapsed = 0.0
	_hold_duration = 0.0


func _clear_focus() -> void:
	if _holding:
		_cancel_hold()
	if not _has_focus:
		return
	var previous_id := _focused_id
	_focused = null
	_focused_id = EMPTY_INTERACTABLE_ID
	_has_focus = false
	interactable_unfocused.emit(previous_id)


func _apply_input_enabled() -> void:
	if input_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_run_latched = false
		_jump_buffer_left = 0.0
		_clear_focus()
		velocity.x = ZERO_AXIS_SPEED
		velocity.z = ZERO_AXIS_SPEED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
