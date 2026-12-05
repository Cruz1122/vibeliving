class_name FpsController
extends CharacterBody3D
## Minimal first-person controller (ADR-0003, docs/contracts/world_interaction.md).
##
## Reads the R1-02 InputMap actions, resolves WorldInteractable targets with its ray, and
## reports focus changes and interaction intents through signals. R1 wires those signals
## to R4/R2 in the composition root. Regular scene node, never an autoload.

signal interactable_focused(interactable_id: StringName, interaction_kind: StringName, prompt_text: String)
signal interactable_unfocused(interactable_id: StringName)
signal interaction_triggered(interactable_id: StringName, interaction_kind: StringName, target: Node)
signal walked(distance: float)

const DEFAULT_MOVE_SPEED: float = 4.5
const DEFAULT_MOUSE_SENSITIVITY: float = 0.001
const DEFAULT_KEYBOARD_LOOK_SPEED: float = 2.0
const DEFAULT_MAX_PITCH_DEGREES: float = 85.0
const MIN_PITCH_LIMIT_DEGREES: float = 0.0
const MAX_PITCH_LIMIT_DEGREES: float = 89.0
const DEFAULT_INTERACTION_DISTANCE: float = 2.5
const DEFAULT_INPUT_ENABLED: bool = true
## Sprint widens the configured FOV by this factor while the run key is held.
const RUN_FOV_MULTIPLIER: float = 1.10
const RUN_FOV_RESPONSE: float = 9.0
const FOV_SNAP_EPSILON: float = 0.0005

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
@export var jump_speed: float = 4.5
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
var _has_focus: bool = false
## Configured FOV coming from the options; the run multiplier is applied on top.
var _base_fov: float = 0.0
var _run_fov_active := false
var _fov_initialized := false

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay


func _ready() -> void:
	_interaction_ray.add_exception(self)
	_interaction_ray.collide_with_areas = true
	_interaction_ray.collide_with_bodies = true
	_interaction_ray.target_position = FORWARD_RAY_DIRECTION * interaction_distance
	if _base_fov <= 0.0:
		_base_fov = _camera.fov
	_camera.fov = _target_field_of_view()
	_fov_initialized = true
	_apply_input_enabled()


func _exit_tree() -> void:
	# Do not leak mouse capture once the 3D branch is unloaded.
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Called by R1 when R4 modal UI opens (false) or closes (true).
func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled


func is_running() -> bool:
	if not input_enabled or not is_on_floor() or not Input.is_action_pressed(&"run"):
		return false
	var motion := get_real_velocity()
	return Vector2(motion.x, motion.z).length() > move_speed * 0.5


func set_field_of_view(degrees: float) -> void:
	_base_fov = clampf(degrees, 1.0, 179.0)
	# Options changes happen while the world is paused, so the new base applies
	# at once; a change mid-run keeps the smooth multiplier approach.
	if not _run_fov_active and is_instance_valid(_camera):
		_camera.fov = _target_field_of_view()
		_fov_initialized = true


## Configured FOV without the run multiplier (options value).
func get_configured_field_of_view() -> float:
	return _base_fov


## Effective camera FOV; after the lerp settles while running it equals
## `RUN_FOV_MULTIPLIER * get_configured_field_of_view()`.
func get_field_of_view() -> float:
	return _camera.fov if is_instance_valid(_camera) else _base_fov


## Session-driven run state. Kept separate from `is_running()` so the FOV and
## the viewmodel share the exact same decision, and so tests can drive it.
func set_run_fov_active(active: bool) -> void:
	_run_fov_active = active


func is_run_fov_active() -> bool:
	return _run_fov_active


func _target_field_of_view() -> float:
	return _base_fov * (RUN_FOV_MULTIPLIER if _run_fov_active else 1.0)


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
	_update_fov(delta)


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


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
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
	if event.is_action_pressed(ACTION_INTERACT):
		try_interact()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	var move_input := Vector2.ZERO
	if input_enabled:
		move_input = Input.get_vector(
			ACTION_MOVE_LEFT,
			ACTION_MOVE_RIGHT,
			ACTION_MOVE_FORWARD,
			ACTION_MOVE_BACKWARD
		)
		if is_on_floor() and Input.is_action_just_pressed(&"jump"):
			velocity.y = jump_speed
		var look_input := Input.get_vector(
			ACTION_LOOK_LEFT,
			ACTION_LOOK_RIGHT,
			ACTION_LOOK_UP,
			ACTION_LOOK_DOWN
		)
		_rotate_view(look_input * key_look_speed * delta)
	var direction := transform.basis * Vector3(move_input.x, ZERO_AXIS_SPEED, move_input.y)
	var speed := run_speed if input_enabled and Input.is_action_pressed(&"run") else move_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()
	if not move_input.is_zero_approx() and is_on_floor():
		var travel := get_position_delta()
		walked.emit(Vector2(travel.x, travel.z).length())
	_update_focus()


## Yaw on the body, clamped pitch on the head. `amount` is in radians (x = yaw, y = pitch).
func _rotate_view(amount: Vector2) -> void:
	if amount.is_zero_approx():
		return
	rotate_y(-amount.x)
	var limit := deg_to_rad(max_pitch_degrees)
	var pitch := amount.y if invert_look_y else -amount.y
	_head.rotation.x = clampf(_head.rotation.x + pitch, -limit, limit)


func _update_focus() -> void:
	var target: WorldInteractable = null
	if input_enabled:
		_interaction_ray.force_raycast_update()
		if _interaction_ray.is_colliding():
			var candidate := WorldInteractable.find_for_collider(_interaction_ray.get_collider())
			if candidate != null and candidate.can_interact():
				target = candidate
	if _has_focus and is_instance_valid(_focused) and target == _focused:
		return
	_clear_focus()
	if target != null:
		_focused = target
		_focused_id = target.interactable_id
		_has_focus = true
		interactable_focused.emit(_focused_id, target.interaction_kind, target.get_prompt_text())


func _clear_focus() -> void:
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
		_clear_focus()
		velocity.x = ZERO_AXIS_SPEED
		velocity.z = ZERO_AXIS_SPEED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
